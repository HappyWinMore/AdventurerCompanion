-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Unauthorised copying, modification, redistribution,
-- or republication of this software is prohibited
-- without prior written permission from the copyright owner.

local addonName, AC = ...

AC.Ellesmere = {}

-- Optional skin only; never replace the native dropdown or rarity borders.
-- The existing optional dependencies load Ellesmere ahead of this addon.
local registered = false

function AC.Ellesmere.Register(app)
    if registered then return true end
    if not EllesmereUI or not EllesmereUI.RegisterSkin then return false end

    local viewer = app.Frame
    local settings = app.Settings
    local skin = app.Skin

    EllesmereUI.RegisterSkin("AdventurerCompanion", function(S)
        local function shell(frame, title)
            S.Shell(frame)
            if frame.Inset and S.Inset then S.Inset(frame.Inset) end
            if frame.CloseButton and S.CloseButton then S.CloseButton(frame.CloseButton) end
            if title and S.Font then S.Font(title) end
        end

        shell(viewer, skin.Title)
        shell(settings.Frame, settings.Title)

        -- All panels are constructed before registration. Keep the same skin
        -- entry and optional helpers as the original viewer/settings windows.
        for _, panel in ipairs({ app.Exchange, app.Training, app.Mail, app.Notes }) do
            shell(panel.Frame, panel.Title)
        end
        if S.Font then
            S.Font(settings.GeneralHeading)
            S.Font(settings.KeybindHeading)
            S.Font(settings.MinimapCheckbox.Text)
        end

        if S.Font then
            S.Font(skin.Status)
            for _, field in ipairs(skin.Fields) do
                S.Font(field)
            end
            skin.SizeFields()
        end

        if S.SquareIcon then
            for _, button in pairs(skin.EquipmentButtons) do
                S.SquareIcon(button.icon)
            end
        end

        -- Apply role-specific layers after any skin/shell customization,
        -- including a skin refresh while AC windows are already visible.
        AC.Windows.ApplyStrata(app)
    end)

    registered = true
    return true
end
