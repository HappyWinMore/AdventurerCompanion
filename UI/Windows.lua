-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Unauthorised copying, modification, redistribution,
-- or republication of this software is prohibited
-- without prior written permission from the copyright owner.

local addonName, AC = ...

AC.Windows = {}

-- Construct the two existing windows once. The returned controller is the
-- UI entry point for commands, brokers and future attached panels.
function AC.Windows.Create()
    local frame, title = AC.CharacterViewer.Create()
    local settings = AC.SettingsWindow.Create(frame)

    local settingsButton = CreateFrame("Button", nil, frame)
    settingsButton:SetSize(20, 20)
    settingsButton:SetPoint("RIGHT", frame.CloseButton, "LEFT", -5, 0)
    settingsButton:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    settingsButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    settingsButton:SetScript("OnClick", settings.Open)
    settingsButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Settings")
        GameTooltip:Show()
    end)
    settingsButton:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local dropdown, enlargeDropdown = AC.CharacterViewer.CreateDropdown(frame)
    local status = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    status:SetPoint("TOP", 0, -85)
    local slots, buttons = AC.CharacterViewer.CreateEquipment(frame)
    local updateDetails, fields, sizeFields = AC.CharacterViewer.CreateDetails(frame)

    -- Selection listeners belong to this viewer instance, not SavedVariables.
    -- Notify after the viewer is refreshed, and only when the key changes.
    local listeners = {}
    local function notifySelection(key, previous)
        local snapshot = {}
        for _, listener in ipairs(listeners) do
            snapshot[#snapshot + 1] = listener
        end
        for _, listener in ipairs(snapshot) do
            if listener.active then listener.callback(key, previous) end
        end
    end

    local refresh, getSelected = AC.CharacterViewer.BindSelection(
        frame, dropdown, status, slots, buttons,
        enlargeDropdown, updateDetails,
        AC.Syndicator.GetCharacters, AC.Metadata.Get,
        AC.Characters.GetCurrentKey, AC.Metadata.Collect,
        notifySelection
    )

    local app = {
        Frame = frame,
        Settings = settings,
        GetSelectedKey = getSelected,
        Refresh = refresh,
        OpenSettings = settings.Open,
        ToggleSettings = settings.Toggle,
        Skin = {
            Title = title,
            Status = status,
            Fields = fields,
            SizeFields = sizeFields,
            EquipmentButtons = buttons
        }
    }

    function app.ToggleViewer()
        settings.Frame:Hide()
        if frame:IsShown() then
            frame:Hide()
        else
            frame:Show()
        end
    end

    function app.RefreshVisible()
        if frame:IsShown() then
            refresh()
            if app.Upgrades then app.Upgrades.Refresh() end
            if app.Training then app.Training.Refresh() end
        end
    end

    -- Internal extension point. The returned function removes this
    -- subscription; registering does not notify until a selection changes.
    function app.SubscribeSelectionChanged(callback)
        assert(type(callback) == "function", "Selection callback must be a function")
        local entry = { callback = callback, active = true }
        listeners[#listeners + 1] = entry

        return function()
            if not entry.active then return end
            entry.active = false
            for i, listener in ipairs(listeners) do
                if listener == entry then
                    table.remove(listeners, i)
                    break
                end
            end
        end
    end

    return app
end

-- Focus only AC-owned windows. Keep attached drawers in their viewer's strata
-- and raise that entire group on show or mouse interaction. DIALOG is above
-- most unit frames but still below fullscreen dialogs and tooltips.
function AC.Windows.EnableFocus(app)
    local focused
    local hooked = {}
    local drawers = { app.Exchange.Frame, app.Training.Frame }

    -- WoW Forever rejects the XML-only "PARENT" value at runtime. Assign
    -- both drawers the same concrete strata whenever the viewer changes.
    local function setGroupStrata(root, strata)
        root:SetFrameStrata(strata)
        if root == app.Frame then
            for _, drawer in ipairs(drawers) do
                drawer:SetFrameStrata(strata)
            end
        end
    end

    local function focus(root)
        if not root:IsShown() then return end
        if focused and focused ~= root then setGroupStrata(focused, "HIGH") end
        focused = root
        setGroupStrata(root, "DIALOG")
        root:Raise()
    end

    local function watch(frame, root)
        if not hooked[frame] then
            hooked[frame] = true
            if frame:HasScript("OnMouseDown") then
                frame:HookScript("OnMouseDown", function() focus(root) end)
            end
        end
        -- GetChildren returns frames, not texture/font regions. Do not alter
        -- any child mouse enablement, bindings, or existing scripts.
        for _, child in ipairs({ frame:GetChildren() }) do
            watch(child, root)
        end
    end

    local roots = { app.Frame, app.Settings.Frame, app.Mail.Frame, app.Notes.Frame }
    for _, root in ipairs(roots) do
        setGroupStrata(root, "HIGH")
        root:SetToplevel(true)
        watch(root, root)
        root:HookScript("OnShow", function(self)
            watch(self, self)
            focus(self)
        end)
        root:HookScript("OnHide", function(self)
            if focused == self then focused = nil end
            setGroupStrata(self, "HIGH")
        end)
    end

    for _, drawer in ipairs(drawers) do
        drawer:HookScript("OnShow", function(self)
            watch(self, app.Frame)
            focus(app.Frame)
        end)
    end

    -- Exchange cells and note rows may be created after the drawer is opened.
    function app.WatchViewerFocus(control)
        watch(control, app.Frame)
    end
end
