-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Unauthorised copying, modification, redistribution,
-- or republication of this software is prohibited
-- without prior written permission from the copyright owner.

local addonName, AC = ...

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