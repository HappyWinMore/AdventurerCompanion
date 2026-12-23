-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
return function(T)
    local loadModule = dofile("tests/LoadModule.lua")
    local function check(env, expected, a, b, c)
        local AC = loadModule("Data/Talents.lua", env)
        local spec, points = AC.Talents.Read()
        T.equal(spec, expected)
        if a ~= nil then
            T.equal(#points, 3)
            T.equal(points[1], a)
            T.equal(points[2], b)
            T.equal(points[3], c)
        else
            T.equal(points, nil)
        end
    end
    -- IDs are existing Rogue definitions in the bundled Forever mapping.
    local function forever(ranks, definitions, options)
        options = options or {}
        return {
            UnitClass = function() return "Rogue", options.class or "ROGUE" end,
            C_ClassTalents = { GetActiveConfigID = function() return 1 end },
            C_Traits = {
                GetConfigInfo = function() return { treeIDs = { 1, 2 } } end,
                GetTreeNodes = function(tree)
                    if tree == 1 then return { 1, 2 } end
                    return { 2, 3 }
                end,
                GetNodeInfo = function(_, id)
                    if ranks[id] == nil then return nil end
                    if options.singleEntry then
                        return { activeRank = ranks[id], entryIDs = { id } }
                    end
                    return { activeRank = ranks[id], activeEntry = { entryID = id } }
                end,
                GetEntryInfo = function(_, id)
                    return { definitionID = definitions[id] }
                end,
            },
        }
    end
    local ids = { 135272, 135238, 135281 }
    T.test("Talents: Forever rank totals, duplicate node counted once", function()
        check(forever({ 1, 5, 2 }, ids), "Combat", 1, 5, 2)
    end)
    T.test("Talents: Forever mixed talents", function()
        check(forever({ 3, 3, 1 }, ids), "Mixed talents", 3, 3, 1)
    end)
    T.test("Talents: Forever zero points", function()
        check(forever({ 0, 0, 0 }, {}), "No talents allocated", 0, 0, 0)
    end)
    T.test("Talents: Forever single-entry fallback", function()
        check(forever({ 1, 0, 4 }, ids, { singleEntry = true }), "Subtlety", 1, 0, 4)
    end)
    T.test("Talents: do not publish partial Forever totals", function()
        check(forever({ 1, 5, 0 }, { 135272, 999999 }), nil)
        check(forever({ 1, 5 }, ids), nil)
    end)
    T.test("Talents: unknown class does not publish totals", function()
        check(forever({ 1, 5, 0 }, ids, { class = "UNKNOWN" }), nil)
    end)
    local function legacy(points, modern)
        local names = { "Arms", "Fury", "Protection" }
        return {
            GetNumTalentTabs = function() return 3 end,
            GetTalentTabInfo = function(i)
                if modern then return i, names[i], nil, nil, points[i] end
                return names[i], nil, points[i]
            end,
        }
    end
    T.test("Talents: classic tab API", function()
        check(legacy({ 5, 2, 0 }), "Arms", 5, 2, 0)
    end)
    T.test("Talents: alternate tab API", function()
        check(legacy({ 1, 2, 6 }, true), "Protection", 1, 2, 6)
    end)
    T.test("Talents: tab ties and no talents", function()
        check(legacy({ 4, 4, 2 }), "Mixed talents", 4, 4, 2)
        check(legacy({ 0, 0, 0 }), "No talents allocated", 0, 0, 0)
    end)
    T.test("Talents: sum individual talent ranks when tab total missing", function()
        local env = legacy({})
        env.GetNumTalents = function() return 2 end
        env.GetTalentInfo = function(i) return nil, nil, nil, nil, i end
        check(env, "Protection", 2, 4, 6)
    end)
    T.test("Talents: reject incomplete legacy data", function()
        check(legacy({ 1, 2 }), nil)
    end)
    T.test("Talents: specialization API fallback", function()
        check({
            GetSpecialization = function() return 2 end,
            GetSpecializationInfo = function() return 123, "Combat" end,
        }, "Combat")
    end)
    T.test("Talents: legacy fallback after incomplete Forever data", function()
        local env = forever({ 5, 1, 0 }, {})
        for k, v in pairs(legacy({ 1, 3, 2 })) do env[k] = v end
        check(env, "Fury", 1, 3, 2)
    end)
    T.test("Talents: unavailable APIs", function() check({}, nil) end)
end
