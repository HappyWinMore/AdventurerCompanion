-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Unauthorised copying, modification, redistribution,
-- or republication of this software is prohibited
-- without prior written permission from the copyright owner.

local addonName, AC = ...

AC.Syndicator = {}

-- Access Syndicator's existing character database.
function AC.Syndicator.GetCharacters()
    return type(SYNDICATOR_DATA) == "table"
        and type(SYNDICATOR_DATA.Characters) == "table"
        and SYNDICATOR_DATA.Characters or {}
end
