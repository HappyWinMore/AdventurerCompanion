-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local _, AC = ...

AC.NoteEditor = {}

-- Only registered, visible and focused AC fields accept native item links.
-- Secure post-hooks preserve the original chat/merchant/bag behaviour and
-- never replace a Blizzard function. Repeated link events are idempotent.
local targets = {}
local installed = {}
local function receive(link, alternate)
    if type(link)=="table" then link=alternate end
    if type(link) ~= "string" or not IsShiftKeyDown or not IsShiftKeyDown() then return end
    local item = AC.Items.Identity(link)
    if not item then return end
    for box, field in pairs(targets) do
        if box:IsVisible() and box:HasFocus() then
            local value = #link <= 500 and link or item.itemKey
            if field == "identity" and box:GetText() ~= value then box:SetText(value) end
            return
        end
    end
end
local function installHooks()
    if type(_G.hooksecurefunc) ~= "function" then return end
    for _, name in ipairs({"ChatEdit_InsertLink", "HandleModifiedItemClick"}) do
        if not installed[name] and type(_G[name]) == "function" then
            installed[name] = pcall(_G.hooksecurefunc, name, receive)
        end
    end
    if not installed.modern and type(_G.ChatFrameUtil) == "table" and type(_G.ChatFrameUtil.InsertLink) == "function" then
        installed.modern = pcall(_G.hooksecurefunc, _G.ChatFrameUtil, "InsertLink", receive)
    end
end
function AC.NoteEditor.RegisterItemField(box)
    targets[box] = "identity"
    installHooks()
    -- Other UI modules may load after AC.
    box:HookScript("OnEditFocusGained", installHooks)
end

-- Both shared-note views use the same editable, scrollable field. Only the
-- actual input rectangle receives mouse/focus handlers, never window insets.
function AC.NoteEditor.Create(parent, name, width, height)
    local scroll = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
    scroll:SetSize(width, height)

    local border = scroll:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    local background = scroll:CreateTexture(nil, "BORDER")
    background:SetPoint("TOPLEFT", 1, -1)
    background:SetPoint("BOTTOMRIGHT", -1, 1)
    background:SetColorTexture(0.045, 0.045, 0.045, 0.9)

    local hint = scroll:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 6, -6)
    hint:SetTextColor(0.65, 0.65, 0.65)
    hint:SetText("Click here to type a note")

    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetFontObject("GameFontHighlight")
    edit:SetMultiLine(true)
    edit:SetSize(width, height)
    edit:SetTextInsets(6, 6, 5, 5)
    edit:SetAutoFocus(false)
    edit:SetMaxLetters(500)
    scroll:SetScrollChild(edit)
    if edit.SetAltArrowKeyMode then edit:SetAltArrowKeyMode(false) end
    if edit.SetBlinkSpeed then edit:SetBlinkSpeed(0.4) end
    -- A contrasting caret remains visible even when a skin masks the native
    -- caret. OnCursorChanged supplies actual insertion-point coordinates.
    local caret = edit:CreateTexture(nil, "OVERLAY", nil, 7)
    caret:SetColorTexture(1, .85, .42, 1)
    caret:SetSize(2, 15)
    caret:SetPoint("TOPLEFT", edit, "TOPLEFT", 6, -5)
    caret:Hide()
    edit.ACCaret = caret

    local baseline = ""
    local function value()
        return edit:GetText() or ""
    end
    local function appearance()
        if edit:HasFocus() then
            border:SetColorTexture(0.8, 0.66, 0.32, 1)
            caret:Show()
        else
            border:SetColorTexture(0.37, 0.37, 0.37, 1)
            caret:Hide()
        end
        if value() == "" and not edit:HasFocus() then hint:Show() else hint:Hide() end
    end
    local function focus(_, button)
        if button == "LeftButton" and not edit:HasFocus() then edit:SetFocus() end
    end

    edit:EnableMouse(true)
    edit:SetScript("OnMouseDown", focus)
    -- A multiline EditBox can shrink to its text. Clicking the rest of the
    -- input rectangle must focus it too, even when the note is empty.
    scroll:EnableMouse(true)
    scroll:SetScript("OnMouseDown", focus)
    edit:SetScript("OnEditFocusGained", appearance)
    edit:SetScript("OnEditFocusLost", appearance)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    scroll:HookScript("OnHide", function() edit:ClearFocus() end)

    local approxColumns = math.max(1, math.floor((width - 12) / 8))
    edit:SetScript("OnTextChanged", function(self)
        -- Count explicit newlines and allow room for wrapped text. The
        -- native multiline widget also computes its actual content height.
        local lines = 0
        for line in (value() .. "\n"):gmatch("(.-)\n") do
            lines = lines + math.max(1, math.ceil(#line / approxColumns))
        end
        self:SetHeight(math.max(height, lines * 16 + 10))
        appearance()
    end)
    edit:SetScript("OnCursorChanged", function(self, x, y, _cursorWidth, cursorHeight)
        if type(x) ~= "number" or type(y) ~= "number" or type(cursorHeight) ~= "number" then return end
        caret:ClearAllPoints()
        caret:SetPoint("TOPLEFT", self, "TOPLEFT", 6 + math.max(0, x), -5 + math.min(0, y))
        caret:SetHeight(math.max(12, cursorHeight))
        if not self:HasFocus() then return end
        caret:Show()
        local top = math.max(0, -y)
        local bottom = top + cursorHeight
        local offset = scroll:GetVerticalScroll()
        local target = offset
        if top < offset then target = top
        elseif bottom > offset + height then target = bottom - height end
        if target ~= offset then
            scroll:SetVerticalScroll(math.min(scroll:GetVerticalScrollRange(), math.max(0, target)))
        end
    end)

    local controller = {}
    function controller.Reset(text)
        baseline = text or ""
        edit:SetText(baseline)
        if edit.SetCursorPosition then edit:SetCursorPosition(0) end
        caret:ClearAllPoints()
        caret:SetPoint("TOPLEFT", edit, "TOPLEFT", 6, -5)
        scroll:SetVerticalScroll(0)
        appearance()
    end
    function controller.IsDirty()
        return value() ~= baseline
    end
    function controller.Sync(text)
        -- A save in the other note view can update a clean field, but never
        -- silently replace a draft that the player is editing.
        if not controller.IsDirty() and baseline ~= (text or "") then controller.Reset(text) end
    end
    function controller.CanSave(current)
        return baseline == (current or "") or value() == (current or "")
    end
    controller.Reset("")
    return scroll, edit, controller
end
