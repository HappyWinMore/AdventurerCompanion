-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
return function(T)
    local loadModule = dofile("tests/LoadModule.lua")
    local function record(name, realm, normalized)
        return { details = { character = name, realm = realm, realmNormalized = normalized } }
    end
    local function match(records, name, second, realm, normalized)
        local env = {
            SYNDICATOR_DATA = { Characters = records },
            UnitName = function() return name, second end,
            GetRealmName = function() return realm end,
            GetNormalizedRealmName = function() return normalized end,
        }
        local AC = loadModule("Data/Syndicator.lua", env)
        loadModule("Data/Characters.lua", env, AC)
        return AC.Characters.GetCurrentKey()
    end
    T.test("Characters: unique exact name", function()
        T.equal(match({ A = record("Sample", "Realm") }, "Sample"), "A")
    end)
    T.test("Characters: resolve duplicate names by realm", function()
        T.equal(match({ A = record("Sample", "One"), B = record("Sample", "Two") },
            "Sample", nil, "Two"), "B")
    end)
    T.test("Characters: resolve normalized realm", function()
        T.equal(match({ A = record("Sample", "One", "One"),
            B = record("Sample", "Realm Two", "RealmTwo") },
            "Sample", nil, nil, "RealmTwo"), "B")
    end)
    T.test("Characters: resolve UnitName realm", function()
        T.equal(match({ A = record("Sample", "One"), B = record("Sample", "Two") },
            "Sample", "Two"), "B")
    end)
    T.test("Characters: ambiguous name returns nil", function()
        T.equal(match({ A = record("Sample", "One"), B = record("Sample", "Two") },
            "Sample"), nil)
    end)
    T.test("Characters: ambiguous preferred realm returns nil", function()
        T.equal(match({ A = record("Sample", "One"), B = record("Sample", "One") },
            "Sample", "One"), nil)
    end)
    T.test("Characters: Forever split name", function()
        T.equal(match({ A = record("First Last", "Realm") }, "First", "Last", "Realm"), "A")
    end)
    T.test("Characters: exact name takes precedence over split", function()
        T.equal(match({ A = record("First", "Realm"), B = record("First Last", "Realm") },
            "First", "Last", "Realm"), "A")
    end)
    T.test("Characters: unknown name", function()
        T.equal(match({ A = record("Sample", "Realm") }, "Other"), nil)
    end)
    T.test("Characters: unavailable player identity", function()
        T.equal(match({}, nil), nil)
        T.equal(match({}, ""), nil)
        T.equal(match({}, 42), nil)
    end)
    T.test("Characters: missing database", function()
        T.equal(match(nil, "Sample"), nil)
    end)
    T.test("Characters: ignore malformed records and details", function()
        T.equal(match({ Broken = false, Bad = { details = 42 }, Empty = {},
            Good = record("Sample", "Realm") }, "Sample"), "Good")
    end)
end
