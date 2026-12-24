-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Unauthorised copying, modification, redistribution,
-- or republication of this software is prohibited
-- without prior written permission from the copyright owner.

local addonName, AC = ...

AC.Professions = {}

-- Profession snapshot collection
function AC.Professions.Read()
    if GetProfessions and GetProfessionInfo then
        local result = {}
        local ids = {GetProfessions()}

        for i = 1, 6 do
            if ids[i] then
                local name, _, rank, maxRank, _, _, skillLine =
                    GetProfessionInfo(ids[i])

                if name and type(rank) == "number"
                    and type(maxRank) == "number" then

                    result[#result + 1] = {
                        name = name,
                        rank = rank,
                        maxRank = maxRank,
                        skillLine = type(skillLine) == "number" and skillLine > 0 and skillLine or nil
                    }
                end
            end
        end

        return result
    end
end