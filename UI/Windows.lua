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

-- Keep the linked viewer and its drawers below standalone windows.
-- Raising a shell within the same strata alone did not reliably keep its
-- background and controls above the linked group in the Forever client.
-- FULLSCREEN is the next layer above DIALOG; leave FULLSCREEN_DIALOG and
-- TOOLTIP available to game dialogs and tooltips. Never install mouse
-- scripts on children or use SetToplevel to implement window focus.
local VIEWER_STRATA = "DIALOG"
local STANDALONE_STRATA = "FULLSCREEN"

local function setViewerStrata(app)
    app.Frame:SetFrameStrata(VIEWER_STRATA)
    app.Exchange.Frame:SetFrameStrata(VIEWER_STRATA)
    app.Training.Frame:SetFrameStrata(VIEWER_STRATA)
end

local function standaloneFrames(app)
    return { app.Settings.Frame, app.Mail.Frame, app.Notes.Frame }
end

function AC.Windows.ApplyStrata(app)
    setViewerStrata(app)
    for _, frame in ipairs(standaloneFrames(app)) do
        frame:SetFrameStrata(STANDALONE_STRATA)
    end
end

-- An explicit open action must also work when the standalone window is
-- already visible. Show() alone does not trigger OnShow in that case.
function AC.Windows.ShowStandalone(frame)
    if frame:IsShown() then
        frame:SetFrameStrata(STANDALONE_STRATA)
        frame:Raise()
    else
        frame:Show()
    end
end

function AC.Windows.EnableFocus(app)
    local viewer = app.Frame
    AC.Windows.ApplyStrata(app)

    viewer:HookScript("OnShow", function(self)
        setViewerStrata(app)
        self:Raise()
    end)

    for _, frame in ipairs(standaloneFrames(app)) do
        frame:HookScript("OnShow", function(self)
            self:SetFrameStrata(STANDALONE_STRATA)
            self:Raise()
        end)
    end

    -- The linked group can be raised without overtaking standalone windows.
    for _, drawer in ipairs({ app.Exchange.Frame, app.Training.Frame }) do
        drawer:HookScript("OnShow", function()
            setViewerStrata(app)
            if viewer:IsShown() then viewer:Raise() end
        end)
    end
end

-- AC-001: the character viewer is the only moving frame in its group.
-- The two drawers are already anchored to it. Register drag events only
-- on the three window shells, not on interactive or decorative children.
function AC.Windows.EnableGroupDragging(app)
    local viewer = app.Frame
    local drawers = { app.Exchange, app.Training }
    local origin

    -- Starting movement on a different frame can lose the initiating
    -- frame's OnDragStop. Watch the actual left button while dragging.
    -- This non-interactive frame is hidden the rest of the time.
    local watcher = CreateFrame("Frame", nil, viewer)
    watcher:Hide()

    local function finish()
        if not origin then return end
        origin = nil
        watcher:Hide()
        viewer:StopMovingOrSizing()
        if viewer:IsShown() then
            for _, drawer in ipairs(drawers) do
                if drawer.Frame:IsShown() then drawer.Reanchor() end
            end
        end
    end

    local function start(self)
        if origin or not viewer:IsShown() or not self:IsShown() then return end
        origin = self
        viewer:StartMoving()
        if origin then watcher:Show() end
    end

    watcher:SetScript("OnUpdate", function()
        if not IsMouseButtonDown("LeftButton") then finish() end
    end)

    for _, frame in ipairs({ viewer, app.Exchange.Frame, app.Training.Frame }) do
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", start)
        frame:SetScript("OnDragStop", function(self)
            if origin ~= self then return end
            if self == viewer or not IsMouseButtonDown("LeftButton") then finish() end
        end)
        -- Closing either the source drawer or the viewer must stop moving.
        frame:HookScript("OnHide", function(self)
            if self == origin or self == viewer then finish() end
        end)
    end
end
