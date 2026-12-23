-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Unauthorised copying, modification, redistribution,
-- or republication of this software is prohibited
-- without prior written permission from the copyright owner.

local addonName, AC = ...

AC.CharacterViewer = {}

function AC.CharacterViewer.Create()
    local f = CreateFrame("Frame", "ACFrame", UIParent, "BasicFrameTemplateWithInset")

    f:SetSize(490, 490)
    f:SetPoint("CENTER")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")

    title:SetPoint("TOP", 0, -7)
    title:SetText("Adventurer Companion")

    tinsert(UISpecialFrames, "ACFrame")

    return f, title
end

-- Native character dropdown
function AC.CharacterViewer.CreateDropdown(f)
    local dd = CreateFrame("Frame", "ACCharacterDropdown", f, "UIDropDownMenuTemplate")

    dd:SetPoint("TOP", 0, -35)
    UIDropDownMenu_SetWidth(dd, 300)

    local function enlargeDropdown()
        local text = dd.Text or _G["ACCharacterDropdownText"]

        if text then
            local font, _, flags = text:GetFont()

            if font then
                text:SetFont(font, 16, flags)
            end
        end
    end

    enlargeDropdown()

    -- Extend the existing arrow button's hit area
    -- over the entire dropdown field.
    -- Preserve Ellesmere compatibility.
    local dropdownButton = dd.Button or _G["ACCharacterDropdownButton"]

    if dropdownButton then
        dropdownButton:SetHitRectInsets(-300, 0, -2, -2)
    end

    return dd, enlargeDropdown
end

-- Equipment slot creation
function AC.CharacterViewer.CreateEquipment(f)
    -- Equipment slot definitions and icon rendering
    local slots = {
        'HeadSlot', 'NeckSlot', 'ShoulderSlot', 'ShirtSlot', 'ChestSlot', 'WaistSlot', 'LegsSlot', 'FeetSlot',
        'WristSlot', 'HandsSlot', 'Finger0Slot', 'Finger1Slot', 'Trinket0Slot', 'Trinket1Slot', 'BackSlot',
        'MainHandSlot', 'SecondaryHandSlot', 'RangedSlot', 'TabardSlot'
    }
    local labels = {
        'Head', 'Neck', 'Shoulders', 'Shirt', 'Chest', 'Waist', 'Legs', 'Feet', 'Wrists', 'Hands', 'Ring 1', 'Ring 2',
        'Trinket 1', 'Trinket 2', 'Back', 'Main Hand', 'Off Hand', 'Ranged', 'Tabard'
    }
    local left = { 1, 2, 3, 15, 5, 4, 19, 9 }
    local right = { 10, 6, 7, 8, 11, 12, 13, 14 }
    local bottom = { 16, 17, 18 }
    local buttons = {}
    local function make(id, x, y)
        local b = CreateFrame('Button', nil, f)
        b:SetSize(38, 38)
        b:SetPoint('TOPLEFT', x, y)
        local icon = b:CreateTexture(nil, 'ARTWORK')
        icon:SetAllPoints()
        b.icon = icon
        local border = b:CreateTexture(nil, 'OVERLAY')
        border:SetTexture('Interface\\Buttons\\UI-ActionButton-Border')
        border:SetBlendMode('ADD')
        border:SetPoint('CENTER')
        border:SetSize(65, 65)
        border:Hide()
        b.border = border
        b:SetScript('OnEnter', function (self)
            GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
            if self.link then
                GameTooltip:SetHyperlink(self.link)
            else
                GameTooltip:SetText(labels[id])
            end
            GameTooltip:Show()
        end)
        b:SetScript('OnLeave', function () GameTooltip:Hide() end)
        b:RegisterForClicks('LeftButtonUp')
        b:SetScript('OnClick', function (self)
            if self.link and IsShiftKeyDown() and ChatEdit_InsertLink then ChatEdit_InsertLink(self.link) end
        end)
        buttons[id] = b
    end
    for i, id in ipairs(left) do
        make(id, 10, -105 - (i - 1) * 40)
    end
    for i, id in ipairs(right) do
        make(id, 442, -105 - (i - 1) * 40)
    end
    for i, id in ipairs(bottom) do
        make(id, 226 + (i - 2) * 125, -440)
    end
    return slots, buttons
end

-- Character information panel
function AC.CharacterViewer.CreateDetails(f)
    -- Character information panel
    local panel = CreateFrame('Frame', nil, f)
    panel:SetSize(300, 300)
    panel:SetPoint('CENTER', f, 'CENTER', 0, -5)
    local fields = {}
    local function field(x, y, w, align)
        local t = panel:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
        t:SetPoint('TOPLEFT', x, y)
        t:SetWidth(w)
        t:SetJustifyH(align or 'LEFT')
        fields[#fields + 1] = t
        return t
    end
    local function sizeFields()
        for _, t in ipairs(fields) do
            local font, _, flags = t:GetFont()
            if font then t:SetFont(font,14,flags) end
        end
    end
    local heading = field(0, 0, 300, 'CENTER')
    local specLabel = field(0, -48, 300)
    specLabel:SetText('|cffffd100Specialisation|r')
    local specValue = field(0, -74, 300)
    local profLabel = field(0, -102, 300)
    profLabel:SetText('|cffffd100Professions|r')
    local rows = {}
    for i = 1, 6 do
        rows[i] = { field(0, -102 - i * 27, 165), field(170, -102 - i * 27, 130) }
    end
    sizeFields()
    local function updateDetails(c, m)
        sizeFields()
        for _, t in ipairs(fields) do
            t:Hide()
        end
        if not c then return end
        local d = type(c.details) == "table" and c.details or {}
        local class = tostring(d.className or ''):lower():gsub('^%l', string.upper)
        heading:SetText(tostring(d.race or '') .. ' ' .. class)
        local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[d.className]
        heading:SetTextColor(color and color.r or 1, color and color.g or 1, color and color.b or 1)
        heading:Show()
        specLabel:Show()
        specValue:Show()
        if not m then
            specValue:SetText('Log into this character to collect details.')
            return
        end
        specValue:SetText(
            (m.spec or 'Not available') .. (m.talents and (' (' .. table.concat(m.talents, ' / ') .. ')') or '')
        )
        profLabel:Show()
        if not m.professions or #m.professions == 0 then
            rows[1][1]:SetText(m.professions and 'None recorded' or 'Not available')
            rows[1][1]:Show()
            return
        end
        for i, p in ipairs(m.professions) do
            if rows[i] then
                rows[i][1]:SetText(p.name)
                rows[i][2]:SetText(p.rank .. '/' .. p.maxRank)
                rows[i][1]:Show()
                rows[i][2]:Show()
            end
        end
    end
    return updateDetails, fields, sizeFields
end

-- Refresh equipment display
function AC.CharacterViewer.RefreshEquipment(gear, slots, buttons)
    for id, b in pairs(buttons) do
        local entry = type(gear) == 'table' and gear[id + 1]
        local link = type(entry) == 'table'
            and (entry.itemLink or entry.hyperlink or entry.link or entry.itemID or entry.itemId)
            or entry
        if type(link)=='number' then link='item:'..link end
        if type(link)~='string' or not link:find('item:',1,true) then link=nil end
        b.link = link
        b.border:Hide()
        local empty
        if GetInventorySlotInfo then
            local ok, _, tex = pcall(GetInventorySlotInfo, slots[id])
            if ok then empty=tex end
        end
        local texture = link and type(entry) == 'table' and entry.iconTexture
        b.icon:SetTexture(texture or empty or 'Interface\\Icons\\INV_Misc_QuestionMark')
        b.icon:SetDesaturated(not link)
        if link then
            local q = type(entry) == 'table' and entry.quality
            if type(q) == 'number' and q > 1 then
                local colors = ITEM_QUALITY_COLORS
                local color = colors and colors[q]
                if color then
                    b.border:SetVertexColor(color.r, color.g, color.b)
                    b.border:Show()
                end
            end
        end
    end
end
-- Character selection and window lifecycle
function AC.CharacterViewer.BindSelection(
    f, dd, status, slots, buttons,
    enlargeDropdown, updateDetails,
    chars, metadata, currentKey, collect, onSelectionChanged
)
    local selected, lastNotified

    local function characterText(key)
        if not key then return 'No characters' end

        local c = chars()[key]
        local d = type(c) == "table" and type(c.details) == "table" and c.details or {}
        local m = metadata(key)

        local name = tostring(key)
            .. (m and m.level and (' - Lv ' .. m.level) or '')

        local color = RAID_CLASS_COLORS
            and RAID_CLASS_COLORS[d.className]

        if color then
            return string.format(
                '|cff%02x%02x%02x%s|r',
                math.floor(color.r * 255 + 0.5),
                math.floor(color.g * 255 + 0.5),
                math.floor(color.b * 255 + 0.5),
                name
            )
        end

        return name
    end

    local function refresh()
        local c = chars()[selected]
        -- The Syndicator record can disappear or change while logged in.
        -- Never keep a stale selection for an attached transaction panel.
        if type(c) ~= "table" then
            selected, c = nil, nil
        end
        local gear = c and c.equipped

        updateDetails(c, metadata(selected))
        UIDropDownMenu_SetText(dd, characterText(selected))
        enlargeDropdown()

        status:SetText(
            not c and 'No character selected'
            or type(gear) ~= 'table'
                and 'No saved equipment snapshot'
            or ''
        )

        AC.CharacterViewer.RefreshEquipment(
            gear, slots, buttons
        )
        if selected ~= lastNotified then
            local previous = lastNotified
            lastNotified = selected
            if onSelectionChanged then onSelectionChanged(selected, previous) end
        end
    end

    local function keys()
        local t = {}

        for k, v in pairs(chars()) do
            if type(v) == 'table' then
                t[#t + 1] = k
            end
        end

        table.sort(t, function (a, b)
            return tostring(a) < tostring(b)
        end)

        return t
    end

    UIDropDownMenu_Initialize(dd, function ()
        for _, k in ipairs(keys()) do
            local key = k
            local info = UIDropDownMenu_CreateInfo()

            info.text = characterText(key)
            info.checked = selected == key

            info.func = function ()
                selected = key
                refresh()
            end

            UIDropDownMenu_AddButton(info)
        end
    end)

    f:SetScript('OnShow', function ()
        collect()

        selected = currentKey()
            or (type(chars()[selected]) == "table" and selected)
            or keys()[1]

        refresh()
    end)

    f:RegisterEvent('GET_ITEM_INFO_RECEIVED')

    f:SetScript('OnEvent', function ()
        if f:IsShown() then
            refresh()
        end
    end)

    return refresh, function ()
        return selected
    end
end
