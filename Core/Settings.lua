-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Unauthorised copying, modification, redistribution,
-- or republication of this software is prohibited
-- without prior written permission from the copyright owner.

local addonName, AC = ...

AC.Settings = {}

-- Return LibDBIcon's original minimap settings table, never a copy.
-- SavedVariables may not be available yet during addon file loading.
function AC.Settings.GetMinimap()
    return type(AC_SETTINGS) == "table"
        and type(AC_SETTINGS.minimap) == "table"
        and AC_SETTINGS.minimap or nil
end

-- Persistent addon settings
local function initialiseSettings()
    if type(AC_SETTINGS) ~= "table" then
        AC_SETTINGS = {}
    end

    if type(AC_SETTINGS.minimap) ~= "table" then
        AC_SETTINGS.minimap = {}
    end

    if AC_SETTINGS.minimap.hide == nil then
        AC_SETTINGS.minimap.hide = false
    end
end

local settingsLoader = CreateFrame("Frame")
settingsLoader:RegisterEvent("ADDON_LOADED")

settingsLoader:SetScript("OnEvent", function(self, event, loadedAddonName)
    if loadedAddonName == addonName then
        initialiseSettings()
        self:UnregisterEvent("ADDON_LOADED")
    end
end)
