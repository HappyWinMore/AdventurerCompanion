-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
return function(T)
    local loadModule = dofile("tests/LoadModule.lua")

    local function setup(saved)
        local state = {
            key = "Player-Realm",
            level = 20,
            spec = "Combat",
            points = { 0, 5, 1 },
            professions = { { name = "Cooking", rank = 50, maxRank = 75 } },
        }
        local AC = {
            Characters = { GetCurrentKey = function() return state.key end },
            Talents = { Read = function() return state.spec, state.points end },
            Professions = { Read = function() return state.professions end },
        }
        local env = {
            AC_DATA = saved,
            UnitLevel = function(unit)
                T.equal(unit, "player")
                return state.level
            end,
            time = function() return 123456 end,
        }
        loadModule("Data/Metadata.lua", env, AC)
        return AC, env, state
    end

    T.test("Metadata: accessors do not initialize or mutate missing data", function()
        local AC, env = setup(nil)
        T.equal(AC.Metadata.Get(nil), nil)
        T.equal(AC.Metadata.Get("Player-Realm"), nil)
        T.equal(next(AC.Metadata.GetAll()), nil)
        T.equal(env.AC_DATA, nil)
    end)

    T.test("Metadata: keep original table and existing record identity", function()
        local record = { custom = "keep", level = 19 }
        local saved = { ["Player-Realm"] = record }
        local AC, env = setup(saved)
        T.equal(AC.Metadata.GetAll(), saved)
        T.equal(AC.Metadata.Get("Player-Realm"), record)
        local key, collected = AC.Metadata.Collect()
        T.equal(key, "Player-Realm")
        T.equal(collected, record)
        T.equal(env.AC_DATA, saved)
        T.equal(record.custom, "keep")
        T.equal(record.level, 20)
    end)

    T.test("Metadata: collect only current character without inventory duplication", function()
        local alt = { level = 10, spec = "Frost" }
        local AC, env = setup({ Alt = alt })
        local key, record = AC.Metadata.Collect()
        T.equal(key, "Player-Realm")
        T.equal(record.level, 20)
        T.equal(record.spec, "Combat")
        T.equal(record.talents[2], 5)
        T.equal(record.professions[1].rank, 50)
        T.equal(record.updated, 123456)
        T.equal(record.equipped, nil)
        T.equal(record.bags, nil)
        T.equal(env.AC_DATA.Alt, alt)
        T.equal(alt.level, 10)
        T.equal(alt.updated, nil)
    end)

    T.test("Metadata: unmatched identity does not create SavedVariables", function()
        local AC, env, state = setup(nil)
        state.key = nil
        T.equal(AC.Metadata.Collect(), nil)
        T.equal(env.AC_DATA, nil)
    end)

    T.test("Metadata: invalid player level leaves snapshot untouched", function()
        local old = { level = 19, updated = 5 }
        local AC, _, state = setup({ ["Player-Realm"] = old })
        for _, level in ipairs({ 0, -1, "20", false }) do
            state.level = level
            T.equal(AC.Metadata.Collect(), nil)
        end
        state.level = nil
        T.equal(AC.Metadata.Collect(), nil)
        T.equal(old.level, 19)
        T.equal(old.updated, 5)
    end)

    T.test("Metadata: replace malformed saved container on valid collection", function()
        local AC, env = setup("invalid")
        T.equal(AC.Metadata.Get("Player-Realm"), nil)
        AC.Metadata.Collect()
        T.equal(type(env.AC_DATA), "table")
        T.equal(env.AC_DATA["Player-Realm"].level, 20)
    end)

    T.test("Metadata: replace malformed current record but preserve unrelated data", function()
        local AC, env = setup({ ["Player-Realm"] = true, Alt = { level = 5 } })
        AC.Metadata.Collect()
        T.equal(env.AC_DATA["Player-Realm"].spec, "Combat")
        T.equal(env.AC_DATA.Alt.level, 5)
    end)

    T.test("Metadata: failed collectors preserve previously collected details", function()
        local old = { spec = "Combat", talents = { 0, 4, 1 }, professions = { { name = "Cooking" } } }
        local AC = setup({ ["Player-Realm"] = old })
        AC.Talents.Read = function() error("not ready") end
        AC.Professions.Read = function() error("not ready") end
        AC.Metadata.Collect()
        T.equal(old.spec, "Combat")
        T.equal(old.talents[2], 4)
        T.equal(old.professions[1].name, "Cooking")
        T.equal(old.level, 20)
    end)

    T.test("Metadata: incomplete and invalid collector results retain prior data", function()
        local old = { spec = "Combat", talents = { 0, 5, 1 }, professions = { { name = "Cooking" } } }
        local AC, _, state = setup({ ["Player-Realm"] = old })
        state.spec, state.professions = false, {}
        AC.Metadata.Collect()
        T.equal(old.spec, "Combat")
        T.equal(old.professions[1].name, "Cooking")
        state.spec, state.professions = true, "invalid"
        AC.Metadata.Collect()
        T.equal(old.spec, "Combat")
        T.equal(old.professions[1].name, "Cooking")
    end)

    T.test("Metadata: fresh characters can have an empty profession list", function()
        local AC, _, state = setup(nil)
        state.professions = {}
        state.spec = nil
        local _, record = AC.Metadata.Collect()
        T.equal(#record.professions, 0)
        T.equal(record.spec, nil)
    end)

    T.test("Metadata: accessors follow replacement of SavedVariables", function()
        local AC, env = setup({ ["Player-Realm"] = { level = 1 } })
        env.AC_DATA = { ["Player-Realm"] = { level = 40 } }
        T.equal(AC.Metadata.Get("Player-Realm").level, 40)
        T.equal(AC.Metadata.GetAll(), env.AC_DATA)
    end)
end
