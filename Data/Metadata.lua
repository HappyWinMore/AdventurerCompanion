-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Unauthorised copying, modification, redistribution,
-- or republication of this software is prohibited
-- without prior written permission from the copyright owner.

local addonName, AC = ...

AC.Metadata = {}

-- Supplementary character metadata only; inventory/equipment stays in Syndicator.
-- AC_DATA retains the same per-character layout used in v0.5.0.
function AC.Metadata.GetAll()
    return type(AC_DATA) == "table" and AC_DATA or {}
end

function AC.Metadata.Get(key)
    local records = AC.Metadata.GetAll()
    local record = records[key]
    return type(record) == "table" and record or nil
end

-- Collect only the character actually logged in, never the selected alt.
function AC.Metadata.Collect()
    local key = AC.Characters.GetCurrentKey()
    local level = UnitLevel("player")
    if not key or type(level) ~= "number" or level < 1 then return end

    if type(AC_DATA) ~= "table" then
        AC_DATA = {}
    end

    local record = AC.Metadata.Get(key) or {}
    AC_DATA[key] = record
    record.level = level
    -- Fresh observations only; nil means unknown, never assume eligibility.
    record.faction, record.selfFound = nil, nil
    if UnitFactionGroup then
        local ok, faction = pcall(UnitFactionGroup, "player")
        if ok and (faction == "Horde" or faction == "Alliance") then record.faction = faction end
    end
    if _G.C_PlayerInfo and _G.C_PlayerInfo.IsSelfFoundActive then
        local ok, selfFound = pcall(_G.C_PlayerInfo.IsSelfFoundActive)
        if ok and type(selfFound) == "boolean" then record.selfFound = selfFound end
    end

    local ok, spec, points = pcall(AC.Talents.Read)
    if ok and type(spec) == "string" then
        record.spec = spec
        record.talents = points
    end

    local success, professions = pcall(AC.Professions.Read)
    -- Empty results can occur while the client is still loading.
    -- Preserve an existing snapshot until useful data arrives.
    if success and type(professions) == "table"
        and (#professions > 0 or not record.professions) then
        record.professions = professions
    end

    if AC.Training then
        local success, skills, observations = pcall(AC.Training.Read)
        if success and type(skills) == "table" then
            record.skills = skills
            record.skillObservations = observations
        end
    end

    record.updated = time()
    return key, record
end
