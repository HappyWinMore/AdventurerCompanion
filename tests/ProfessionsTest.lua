-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
return function(T)
    local loadModule = dofile("tests/LoadModule.lua")
    local function read(ids, records)
        local AC = loadModule("Data/Professions.lua", {
            GetProfessions = function() return unpack(ids, 1, 6) end,
            GetProfessionInfo = function(id)
                local r = records[id]
                if r then return r[1], nil, r[2], r[3] end
            end,
        })
        return AC.Professions.Read()
    end
    T.test("Professions: unavailable APIs return nil", function()
        local AC = loadModule("Data/Professions.lua")
        T.equal(AC.Professions.Read(), nil)
    end)
    T.test("Professions: no known professions", function()
        T.equal(#read({}, {}), 0)
    end)
    T.test("Professions: preserve sparse API positions and ranks", function()
        local result = read({ [1] = 7, [4] = 9, [6] = 12 }, {
            [7] = { "Blacksmithing", 80, 150 },
            [9] = { "Cooking", 1, 75 },
            [12] = { "Fishing", 0, 75 },
        })
        T.equal(#result, 3)
        T.equal(result[1].name, "Blacksmithing")
        T.equal(result[1].rank, 80)
        T.equal(result[1].maxRank, 150)
        T.equal(result[2].name, "Cooking")
        T.equal(result[3].rank, 0)
    end)
    T.test("Professions: skip incomplete and invalid entries", function()
        local result = read({ 1, 2, 3, 4 }, {
            [1] = { "Mining", "15", 75 },
            [2] = { "Fishing", 10 },
            [4] = { "Cooking", 12, 75 },
        })
        T.equal(#result, 1)
        T.equal(result[1].name, "Cooking")
    end)
    T.test("Professions: produce independent snapshots", function()
        local ids, records = { 1 }, { { "Cooking", 10, 75 } }
        local first = read(ids, records)
        records[1][2] = 20
        T.equal(read(ids, records)[1].rank, 20)
        T.equal(first[1].rank, 10)
    end)
end
