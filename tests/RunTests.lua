-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Offline automated test suite.

local T = dofile("tests/TestRunner.lua")

print("")
print("Adventurer Companion - Automated Tests")
print("=====================================")
print("")

T.test("Numeric equality", function()
    T.equal(10, 10)
end)

T.test("String equality", function()
    T.equal("Adventurer Companion", "Adventurer Companion")
end)

T.test("Boolean equality", function()
    T.equal(true, true)
end)

T.test("Nil equality", function()
    T.equal(nil, nil)
end)

T.test("Incorrect values are rejected", function()
    local success = pcall(function()
        T.equal(10, 20)
    end)

    T.equal(success, false)
end)

-- Execute persistent settings tests
dofile("tests/SettingsTest.lua")(T)
-- Execute Syndicator data access tests
dofile("tests/SyndicatorTest.lua")(T)

-- Execute data collectors and simulated addon integration tests.
dofile("tests/CharactersTest.lua")(T)
dofile("tests/TalentsTest.lua")(T)
dofile("tests/ProfessionsTest.lua")(T)
dofile("tests/MetadataTest.lua")(T)
dofile("tests/CollectionTest.lua")(T)
dofile("tests/IntegrationTest.lua")(T)
dofile("tests/ExchangeTest.lua")(T)
dofile("tests/ExchangeUITest.lua")(T)

dofile("tests/UpgradeTest.lua")(T)

dofile("tests/MailDispatchTest.lua")(T)

dofile("tests/AdventureTest.lua")(T)

dofile("tests/NoteWorkspaceTest.lua")(T)

os.exit(T.summary() and 0 or 1)
