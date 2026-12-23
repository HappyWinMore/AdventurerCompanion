-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Unauthorised copying, modification, redistribution,
-- or republication of this software is prohibited
-- without prior written permission from the copyright owner.

local addonName, AC = ...

-- Main character viewer window
local f, title = AC.CharacterViewer.Create()

-- Settings window
local settingsWindow = AC.SettingsWindow.Create(f)

local settings = settingsWindow.Frame
local openSettings = settingsWindow.Open
local toggleSettings = settingsWindow.Toggle

local settingsTitle = settingsWindow.Title
local generalHeading = settingsWindow.GeneralHeading
local keybindHeading = settingsWindow.KeybindHeading
local minimapCheckbox = settingsWindow.MinimapCheckbox

-- Main window settings button
local settingsButton = CreateFrame("Button", nil, f)

settingsButton:SetSize(20, 20)
settingsButton:SetPoint("RIGHT", f.CloseButton, "LEFT", -5, 0)

settingsButton:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")

settingsButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

settingsButton:SetScript("OnClick", openSettings)

settingsButton:SetScript("OnEnter", function (self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText("Settings")
    GameTooltip:Show()
end)

settingsButton:SetScript("OnLeave", function ()
    GameTooltip:Hide()
end)

-- Character dropdown
local dd, enlargeDropdown = AC.CharacterViewer.CreateDropdown(f)
local status = f:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
status:SetPoint('TOP', 0, -85)

-- Equipment slots
local slots, buttons = AC.CharacterViewer.CreateEquipment(f)

-- Syndicator data access and supplementary character metadata
local function chars()
    return AC.Syndicator.GetCharacters()
end
-- Supplementary metadata only; equipment remains owned by Syndicator.
local function metadata(key)
    return type(AC_DATA) == 'table' and type(AC_DATA[key]) == 'table' and AC_DATA[key] or nil
end

-- Character information panel
local updateDetails, fields, sizeFields = AC.CharacterViewer.CreateDetails(f)

-- Character identity matching
local function currentKey()
    return AC.Characters.GetCurrentKey()
end

-- Talent collection
local function readTalents()
    return AC.Talents.Read()
end

-- Profession collection
local function readProfessions()
    return AC.Professions.Read()
end

-- Update the logged-in character only
local function collect()
    local key = currentKey()
    local level = UnitLevel('player')
    if not key or not level or level<1 then return end
    if type(AC_DATA) ~= 'table' then
        AC_DATA = {}
    end
    local m = metadata(key) or {}
    AC_DATA[key] = m
    m.level = level
    local ok, spec, points = pcall(readTalents)
    if ok and spec then
        m.spec = spec
        m.talents = points
    end
    local success, professions = pcall(readProfessions)
    if success and professions and (#professions>0 or not m.professions) then m.professions=professions end
    m.updated = time()
end

-- Character selection and window lifecycle
local refresh, getSelected =
    AC.CharacterViewer.BindSelection(
        f, dd, status, slots, buttons,
        enlargeDropdown, updateDetails,
        chars, metadata, currentKey, collect
    )

-- Event-driven metadata collection
local collector = CreateFrame('Frame')
for _, event in ipairs({
    'PLAYER_LOGIN',
    'PLAYER_ENTERING_WORLD',
    'PLAYER_LEVEL_UP',
    'PLAYER_TALENT_UPDATE',
    'TRAIT_CONFIG_UPDATED',
    'CHARACTER_POINTS_CHANGED',
    'ACTIVE_TALENT_GROUP_CHANGED',
    'PLAYER_SPECIALIZATION_CHANGED',
    'SKILL_LINES_CHANGED',
    'TRADE_SKILL_LIST_UPDATE',
    'PLAYER_LOGOUT'
}) do
    pcall(collector.RegisterEvent, collector, event)
end
collector:SetScript('OnEvent', function (_, event)
    collect()
    if event == 'PLAYER_ENTERING_WORLD' and C_Timer and C_Timer.After then
        C_Timer.After(2, function ()
            collect()
            if f:IsShown() then refresh() end
        end)
    end
    if event~='PLAYER_LOGOUT' and f:IsShown() then refresh() end
end)

-- Support diagnostics and slash commands
SLASH_ACDEBUG1 = '/acdebug'
SlashCmdList.ACDEBUG = function ()
    collect()
    local selected = getSelected()
    local key = currentKey()
    local m = key and metadata(key)
    local playerName, playerRealm = UnitName('player')
    print('AC player: [' .. tostring(playerName) .. '] realm: [' .. tostring(playerRealm) .. ']')
    print('AC matched key:', tostring(key), 'selected:', tostring(selected))
    local count = 0
    for k, v in pairs(type(AC_DATA) == 'table' and AC_DATA or {}) do
        if type(v) == 'table' then
            count = count + 1
            print(
                'AC record:', k, 'level:', tostring(v.level), 'professions:', tostring(v.professions and #v.professions)
            )
        end
    end
    print('AC total records:', count)
    local sm = metadata(selected)
    print('AC selected professions:', tostring(sm and sm.professions and #sm.professions))
    print('AC trait APIs:', type(C_Traits), type(C_ClassTalents))
    print('AC talent APIs:', type(GetNumTalentTabs), type(GetTalentTabInfo), type(GetTalentInfo))
    print(
        'AC saved level:', tostring(m and m.level), 'spec:', tostring(m and m.spec), 'professions:',
        tostring(m and m.professions and #m.professions)
    )
end

-- Native keybinding labels
BINDING_HEADER_AC = "Adventurer Companion"
BINDING_NAME_AC_TOGGLE = "Toggle Adventurer Companion"

SLASH_AC1 = "/ac"

SlashCmdList.AC = function (msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")

    if msg == "settings" then
        toggleSettings()
        return
    end

    settings:Hide()

    if f:IsShown() then
        f:Hide()
    else
        f:Show()
    end
end

-- Optional Ellesmere skin: preserve our own rarity overlays.
if EllesmereUI and EllesmereUI.RegisterSkin then
    EllesmereUI.RegisterSkin("AdventurerCompanion", function (S)
        S.Shell(f)

        S.Shell(settings)

        if settings.Inset and S.Inset then
            S.Inset(settings.Inset)
        end

        if settings.CloseButton and S.CloseButton then
            S.CloseButton(settings.CloseButton)
        end

        if S.Font then
            S.Font(settingsTitle)
            S.Font(generalHeading)
            S.Font(keybindHeading)
            S.Font(minimapCheckbox.Text)
        end

        if f.Inset and S.Inset then S.Inset(f.Inset) end
        if f.CloseButton and S.CloseButton then S.CloseButton(f.CloseButton) end
        -- Keep the native dropdown to avoid duplicate arrows with Ellesmere.
        if S.Font then
            S.Font(title)
            S.Font(status)
            for _, t in ipairs(fields) do
                S.Font(t)
            end
            sizeFields()
        end
        if S.SquareIcon then
            for _, b in pairs(buttons) do
                S.SquareIcon(b.icon)
            end
        end
    end)
end

-- Publish a standard broker launcher, not a private DataBars modification.
local brokerRegistered = false
local function registerBroker()
    if brokerRegistered then return end
    local ldb = LibStub and LibStub:GetLibrary("LibDataBroker-1.1", true)
    if not ldb then return end
    ldb:NewDataObject("Adventurer Companion", {
        type = "launcher",
        label = "Adventurer Companion",
        text = "Gear",
        icon = "Interface\\AddOns\\AdventurerCompanion\\assets\\minimap-icon.tga",
        OnClick = function (_, button)
            if button == "RightButton" then
                toggleSettings()
            elseif not button or button == "LeftButton" then
                SlashCmdList.AC()
            end
        end,
        OnTooltipShow = function (tip)
            tip:AddLine("Adventurer Companion")
            tip:AddLine("Left-click: Toggle Adventurer Companion", 1, 1, 1)
            tip:AddLine("Right-click: Settings", 1, 1, 1)
        end
    })
    brokerRegistered = true
end
registerBroker()
if not brokerRegistered then
    local loader = CreateFrame("Frame")
    loader:RegisterEvent("ADDON_LOADED")
    loader:RegisterEvent("PLAYER_LOGIN")
    loader:SetScript("OnEvent", function (self)
        registerBroker()
        if brokerRegistered then self:UnregisterAllEvents() end
    end)
end

-- Minimap button registration
local function registerMinimap()
    local ldb = LibStub and LibStub:GetLibrary("LibDataBroker-1.1", true)

    local dbIcon = LibStub and LibStub:GetLibrary("LibDBIcon-1.0", true)

    if not ldb or not dbIcon then
        return false
    end

    local broker = ldb:GetDataObjectByName("Adventurer Companion")

    if not broker or not AC_SETTINGS then
        return false
    end

    if not dbIcon:IsRegistered("Adventurer Companion") then
        dbIcon:Register("Adventurer Companion", broker, AC_SETTINGS.minimap)
    end

    return true
end

-- Wait for saved variables and libraries
local minimapLoader = CreateFrame("Frame")

minimapLoader:RegisterEvent("PLAYER_LOGIN")
minimapLoader:RegisterEvent("ADDON_LOADED")

minimapLoader:SetScript("OnEvent", function (self, event)
    if event == "PLAYER_LOGIN" or IsLoggedIn() then
        if registerMinimap() then
            self:UnregisterAllEvents()
        end
    end
end)
