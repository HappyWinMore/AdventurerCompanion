-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Lightweight offline unit testing framework.

local TestRunner = {}

local passed = 0
local failed = 0

function TestRunner.test(name, callback)
    local success, err = pcall(callback)

    if success then
        passed = passed + 1
        print("PASS: " .. name)
    else
        failed = failed + 1
        print("FAIL: " .. name)
        print("      " .. tostring(err))
    end
end

function TestRunner.equal(actual, expected)
    assert(
        actual == expected,
        "Expected: " .. tostring(expected)
            .. " | Actual: " .. tostring(actual)
    )
end

function TestRunner.summary()
    print("")
    print("=====================================")
    print("Total tests : " .. (passed + failed))
    print("Passed      : " .. passed)
    print("Failed      : " .. failed)
    print("=====================================")

    return failed == 0 and passed > 0
end

return TestRunner