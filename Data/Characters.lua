-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Unauthorised copying, modification, redistribution,
-- or republication of this software is prohibited
-- without prior written permission from the copyright owner.

local addonName, AC = ...

AC.Characters = {}

-- Character identity matching (including Forever split names)
function AC.Characters.GetCurrentKey()
    local name, unitRealm = UnitName("player")

    if type(name) ~= "string" or name == "" then
        return
    end

    local realm = GetRealmName and GetRealmName()
    local normalized = GetNormalizedRealmName
        and GetNormalizedRealmName()

    local function valid(r)
        return type(r) == "string" and r ~= ""
    end

    local function matches(candidate, allowUnitRealm)
        local match, preferred = nil, nil
        local count, preferredCount = 0, 0

        for k, c in pairs(AC.Syndicator.GetCharacters()) do
            local d = type(c) == "table" and c.details

            if type(d) == "table" and d.character == candidate then
                count = count + 1
                match = k

                if (allowUnitRealm and valid(unitRealm)
                    and (d.realm == unitRealm
                    or d.realmNormalized == unitRealm))
                    or (valid(realm) and d.realm == realm)
                    or (valid(normalized)
                    and d.realmNormalized == normalized) then

                    preferredCount = preferredCount + 1
                    preferred = k
                end
            end
        end

        if preferredCount == 1 then
            return preferred, count
        end

        if count == 1 then
            return match, count
        end

        return nil, count
    end

    local key, count = matches(name, true)

    if count > 0 then
        return key
    end

    -- Forever may return the two parts of a
    -- character name separately.
    if valid(unitRealm) then
        return (matches(name .. " " .. unitRealm, false))
    end
end
