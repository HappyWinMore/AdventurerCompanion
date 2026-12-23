-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Unauthorised copying, modification, redistribution,
-- or republication of this software is prohibited
-- without prior written permission from the copyright owner.

local addonName, AC = ...

AC.Commands = {}

AC.Commands = {}

_G.SLASH_ACDEBUG1 = "/acdebug"
_G.SLASH_AC1 = "/ac"
_G.BINDING_HEADER_AC = "Adventurer Companion"
_G.BINDING_NAME_AC_TOGGLE = "Toggle Adventurer Companion"

local function professionCount(record)
    return record and type(record.professions) == "table" and #record.professions or nil
end

function AC.Commands.Register(app)
    -- Support diagnostics retain the original output and use the same
    -- selected-character and metadata accessors as the viewer.
    SLASH_ACDEBUG1 = "/acdebug"
    SlashCmdList.ACDEBUG = function()
        AC.Metadata.Collect()
        local selected = app.GetSelectedKey()
        local key = AC.Characters.GetCurrentKey()
        local record = AC.Metadata.Get(key)
        local playerName, playerRealm = UnitName("player")

        print("AC player: [" .. tostring(playerName) .. "] realm: [" .. tostring(playerRealm) .. "]")
        print("AC matched key:", tostring(key), "selected:", tostring(selected))

        local count = 0
        for k, v in pairs(AC.Metadata.GetAll()) do
            if type(v) == "table" then
                count = count + 1
                print("AC record:", k, "level:", tostring(v.level),
                    "professions:", tostring(professionCount(v)))
            end
        end

        print("AC total records:", count)
        print("AC selected professions:", tostring(professionCount(AC.Metadata.Get(selected))))
        print("AC trait APIs:", type(C_Traits), type(C_ClassTalents))
        print("AC talent APIs:", type(GetNumTalentTabs), type(GetTalentTabInfo), type(GetTalentInfo))
        print("AC saved level:", tostring(record and record.level),
            "spec:", tostring(record and record.spec),
            "professions:", tostring(professionCount(record)))
        local exchangeData, exchangeProblem = AC.ExchangeStore.Get()
        print("AC exchange:", exchangeData and "ready" or exchangeProblem)
        local summary = AC.Exchange.Summary()
        print("AC exchange records:", "requests", summary.requests, "outgoing", summary.outgoing,
            "notes", summary.notes, "protected", summary.protected)
        print("AC current bag API:", AC.Inventory.ScanCurrentBags() and "readable" or "unavailable")
        local skills = record and record.skills
        local skillCount = 0
        if type(skills) == "table" then
            for _, learned in pairs(skills) do if learned == true then skillCount = skillCount + 1 end end
        end
        print("AC weapon/armor skills:", type(skills) == "table" and skillCount or "not recorded")
        local recipes, scanned = AC.Recipes.List()
        print("AC known recipe scans:", scanned, "simple recipes:", #recipes)
    end

    -- Preserve native binding action and slash command identifiers.
    BINDING_HEADER_AC = "Adventurer Companion"
    BINDING_NAME_AC_TOGGLE = "Toggle Adventurer Companion"
    SLASH_AC1 = "/ac"

    SlashCmdList.AC = function(msg)
        msg = (msg or ""):lower():match("^%s*(.-)%s*$")
        if msg == "settings" then
            app.ToggleSettings()
            return
        end
        if msg == "exchange" then
            app.Exchange.Toggle()
            return
        end
        app.ToggleViewer()
    end
end
