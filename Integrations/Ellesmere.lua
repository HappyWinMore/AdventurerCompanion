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
        S.Shell(viewer)
        S.Shell(settings.Frame)

        if settings.Frame.Inset and S.Inset then
            S.Inset(settings.Frame.Inset)
        end
        if settings.Frame.CloseButton and S.CloseButton then
            S.CloseButton(settings.Frame.CloseButton)
        end
        if S.Font then
            S.Font(settings.Title)
            S.Font(settings.GeneralHeading)
            S.Font(settings.KeybindHeading)
            S.Font(settings.MinimapCheckbox.Text)
        end

        if viewer.Inset and S.Inset then S.Inset(viewer.Inset) end
        if viewer.CloseButton and S.CloseButton then S.CloseButton(viewer.CloseButton) end

        if S.Font then
            S.Font(skin.Title)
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
    end)

    registered = true
    return true
end
