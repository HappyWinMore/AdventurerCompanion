-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Unauthorised copying, modification, redistribution,
-- or republication of this software is prohibited
-- without prior written permission from the copyright owner.

local addonName, AC = ...

AC.Collection = {}

local collector

-- Client events can differ between supported game versions. Register those
-- available without requiring every event to exist on every client.
function AC.Collection.Start(onUpdated)
    if collector then return collector end

    collector = CreateFrame("Frame")
    for _, event in ipairs({
        "PLAYER_LOGIN",
        "PLAYER_ENTERING_WORLD",
        "PLAYER_LEVEL_UP",
        "PLAYER_TALENT_UPDATE",
        "TRAIT_CONFIG_UPDATED",
        "CHARACTER_POINTS_CHANGED",
        "ACTIVE_TALENT_GROUP_CHANGED",
        "PLAYER_SPECIALIZATION_CHANGED",
        "SKILL_LINES_CHANGED",
        "TRADE_SKILL_LIST_UPDATE",
        "PLAYER_LOGOUT"
    }) do
        pcall(collector.RegisterEvent, collector, event)
    end

    collector:SetScript("OnEvent", function(_, event)
        AC.Metadata.Collect()
        if event == "PLAYER_ENTERING_WORLD" and C_Timer and C_Timer.After then
            C_Timer.After(2, function()
                AC.Metadata.Collect()
                if onUpdated then onUpdated() end
            end)
        end
        -- Collect on logout, but do not redraw the viewer.
        if event ~= "PLAYER_LOGOUT" and onUpdated then onUpdated() end
    end)

    return collector
end
