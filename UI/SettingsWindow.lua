-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Unauthorised copying, modification, redistribution,
-- or republication of this software is prohibited
-- without prior written permission from the copyright owner.

local addonName, AC = ...

AC.SettingsWindow = {}

function AC.SettingsWindow.Create(f)
    -- Settings window
    local settings = CreateFrame("Frame", "ACSettingsFrame", UIParent, "BasicFrameTemplateWithInset")

    settings:SetSize(380, 260)
    settings:SetPoint("CENTER")
    settings:SetMovable(true)
    settings:SetClampedToScreen(true)
    settings:EnableMouse(true)
    settings:RegisterForDrag("LeftButton")
    settings:SetScript("OnDragStart", settings.StartMoving)
    settings:SetScript("OnDragStop", settings.StopMovingOrSizing)
    settings:Hide()

    tinsert(UISpecialFrames, "ACSettingsFrame")

    local settingsTitle = settings:CreateFontString(nil, "OVERLAY", "GameFontHighlight")

    settingsTitle:SetPoint("TOP", 0, -7)
    settingsTitle:SetText("Adventurer Companion - Settings")

    -- General settings heading
    local generalHeading = settings:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")

    generalHeading:SetPoint("TOPLEFT", 20, -40)
    generalHeading:SetText("General")

    -- Minimap visibility
    local minimapCheckbox = CreateFrame("CheckButton", "ACMinimapCheckbox", settings, "UICheckButtonTemplate")

    minimapCheckbox:SetPoint("TOPLEFT", 20, -65)
    minimapCheckbox.Text:SetText("Show minimap button")

    minimapCheckbox:SetScript("OnClick", function (self)
        AC_SETTINGS.minimap.hide = not self:GetChecked()

        local dbIcon = LibStub and LibStub:GetLibrary("LibDBIcon-1.0", true)

        if dbIcon and dbIcon:IsRegistered("Adventurer Companion") then
            if AC_SETTINGS.minimap.hide then
                dbIcon:Hide("Adventurer Companion")
            else
                dbIcon:Show("Adventurer Companion")
            end
        end
    end)

    settings:SetScript("OnShow", function ()
        minimapCheckbox:SetChecked(not AC_SETTINGS.minimap.hide)
    end)

    -- Keybindings heading
    local keybindHeading = settings:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")

    keybindHeading:SetPoint("TOPLEFT", 20, -115)
    keybindHeading:SetText("Keybindings")

    -- Keybinding controls
    local bindingLabel = settings:CreateFontString(nil, "OVERLAY", "GameFontHighlight")

    bindingLabel:SetPoint("TOPLEFT", 20, -150)
    bindingLabel:SetText("Toggle Window")

    local bindingButton = CreateFrame("Button", nil, settings, "UIPanelButtonTemplate")

    bindingButton:SetSize(125, 26)
    bindingButton:SetPoint("TOPRIGHT", -75, -143)

    local clearBindingButton = CreateFrame("Button", nil, settings, "UIPanelButtonTemplate")

    clearBindingButton:SetSize(55, 26)
    clearBindingButton:SetPoint("LEFT", bindingButton, "RIGHT", 5, 0)
    clearBindingButton:SetText("Clear")

    local bindingStatus = settings:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")

    bindingStatus:SetPoint("TOPLEFT", 20, -185)
    bindingStatus:SetWidth(340)
    bindingStatus:SetJustifyH("LEFT")

    local capturingBinding = false
    local waitingForKeyRelease = false

    local function refreshBinding()
        local key = GetBindingKey("AC_TOGGLE")

        bindingButton:SetText(key or "Not assigned")
    end

    local function stopBindingCapture()
        capturingBinding = false
        waitingForKeyRelease = false
        bindingButton:EnableKeyboard(false)
        bindingButton:SetPropagateKeyboardInput(true)
        refreshBinding()
    end

    local function clearExistingBindings()
        local keys = { GetBindingKey("AC_TOGGLE") }

        for _, key in ipairs(keys) do
            SetBinding(key)
        end
    end

    bindingButton:SetScript("OnClick", function ()
        if InCombatLockdown() then
            bindingStatus:SetText("Cannot change bindings during combat.")
            return
        end

        capturingBinding = true
        bindingButton:SetText("Press a key...")
        bindingStatus:SetText("Press Escape to cancel.")
        bindingButton:EnableKeyboard(true)
        bindingButton:SetPropagateKeyboardInput(false)
    end)

    bindingButton:SetScript("OnKeyDown", function (_, key)
        if not capturingBinding then
            return
        end

        if key == "ESCAPE" then
            stopBindingCapture()
            bindingStatus:SetText("Binding cancelled.")
            return
        end

        if key == "LSHIFT" or key == "RSHIFT" or key == "LCTRL" or key == "RCTRL" or key == "LALT" or key == "RALT" then
            return
        end

        if InCombatLockdown() then
            stopBindingCapture()
            bindingStatus:SetText("Cannot change bindings during combat.")
            return
        end

        if IsShiftKeyDown() then
            key = "SHIFT-" .. key
        end

        if IsControlKeyDown() then
            key = "CTRL-" .. key
        end

        if IsAltKeyDown() then
            key = "ALT-" .. key
        end

        local existing = GetBindingAction(key)

        if existing and existing ~= "" and existing ~= "AC_TOGGLE" then
            stopBindingCapture()
            bindingStatus:SetText(key .. " is already assigned.")
            return
        end

        if SetBinding(key, "AC_TOGGLE") then
            local first, second = GetBindingKey("AC_TOGGLE")

            if first and first ~= key then
                SetBinding(first)
            end

            if second and second ~= key then
                SetBinding(second)
            end

            SaveBindings(GetCurrentBindingSet())
            bindingStatus:SetText("Keybinding saved.")
        else
            bindingStatus:SetText("Unable to assign key.")
        end

        capturingBinding = false
        waitingForKeyRelease = true
        refreshBinding()
    end)

    bindingButton:SetScript("OnKeyUp", function ()
        if waitingForKeyRelease then
            stopBindingCapture()
        end
    end)

    clearBindingButton:SetScript("OnClick", function ()
        if InCombatLockdown() then
            bindingStatus:SetText("Cannot change bindings during combat.")
            return
        end

        stopBindingCapture()
        clearExistingBindings()
        SaveBindings(GetCurrentBindingSet())
        refreshBinding()
        bindingStatus:SetText("Keybinding cleared.")
    end)

    settings:HookScript("OnShow", function ()
        refreshBinding()
        bindingStatus:SetText("")
    end)

    settings:HookScript("OnHide", function ()
        stopBindingCapture()
    end)

    -- Return to main viewer
    local backButton = CreateFrame("Button", nil, settings, "UIPanelButtonTemplate")

    backButton:SetSize(130, 26)
    backButton:SetPoint("BOTTOMLEFT", 15, 15)
    backButton:SetText("Back to Viewer")

    backButton:SetScript("OnClick", function ()
        settings:Hide()
        f:Show()
    end)

    -- Settings window navigation
    local function openSettings()
        f:Hide()
        settings:Show()
    end

    local function toggleSettings()
        if settings:IsShown() then
            settings:Hide()
        else
            openSettings()
        end
    end

    return {
        Frame = settings,
        Open = openSettings,
        Toggle = toggleSettings,
        Title = settingsTitle,
        GeneralHeading = generalHeading,
        KeybindHeading = keybindHeading,
        MinimapCheckbox = minimapCheckbox
    }
end
