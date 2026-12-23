-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Automated tests for Syndicator data access.

return function(T)

    local function loadSyndicator(savedData)
        local AC = {}

        local environment = setmetatable({
            SYNDICATOR_DATA = savedData
        }, {
            __index = _G
        })

        local chunk = assert(loadfile("Data/Syndicator.lua"))
        setfenv(chunk, environment)

        chunk("AdventurerCompanion", AC)

        return AC.Syndicator, environment
    end

    T.test("Syndicator: module initialised", function()
        local module = loadSyndicator(nil)
        T.equal(type(module), "table")
        T.equal(type(module.GetCharacters), "function")
    end)

    T.test("Syndicator: missing database", function()
        local module = loadSyndicator(nil)
        local characters = module.GetCharacters()

        T.equal(type(characters), "table")
        T.equal(next(characters), nil)
    end)

    T.test("Syndicator: invalid database", function()
        local module = loadSyndicator("invalid")
        local characters = module.GetCharacters()

        T.equal(type(characters), "table")
        T.equal(next(characters), nil)
    end)

    T.test("Syndicator: missing character database", function()
        local module = loadSyndicator({})
        local characters = module.GetCharacters()

        T.equal(type(characters), "table")
        T.equal(next(characters), nil)
    end)

    T.test("Syndicator: empty character database", function()
        local module = loadSyndicator({
            Characters = {}
        })

        T.equal(next(module.GetCharacters()), nil)
    end)

    T.test("Syndicator: retrieve character records", function()
        local module = loadSyndicator({
            Characters = {
                ["Norse-Skuldi-PvE"] = {
                    details = {
                        className = "ROGUE"
                    }
                }
            }
        })

        local characters = module.GetCharacters()

        T.equal(
            characters["Norse-Skuldi-PvE"].details.className,
            "ROGUE"
        )
    end)

    T.test("Syndicator: reuse original database", function()
        local original = {
            ["TestCharacter"] = {}
        }

        local module = loadSyndicator({
            Characters = original
        })

        T.equal(module.GetCharacters(), original)
    end)

    T.test("Syndicator: reflect database changes", function()
        local original = {}

        local module = loadSyndicator({
            Characters = original
        })

        original["NewCharacter"] = {
            details = {}
        }

        T.equal(
            type(module.GetCharacters()["NewCharacter"]),
            "table"
        )
    end)

    T.test("Syndicator: preserve equipment records", function()
        local equipment = {
            [1] = { itemID = 1234 }
        }

        local module = loadSyndicator({
            Characters = {
                ["TestCharacter"] = {
                    equipped = equipment
                }
            }
        })

        T.equal(
            module.GetCharacters()["TestCharacter"].equipped,
            equipment
        )
    end)

    T.test("Syndicator: reject invalid character database", function()
        local module = loadSyndicator({
            Characters = "invalid"
        })

        T.equal(type(module.GetCharacters()), "table")
    end)

    T.test("Syndicator: database replacement is reflected immediately", function()
        local module, env = loadSyndicator({ Characters = { Old = {} } })
        local replacement = { New = {} }
        env.SYNDICATOR_DATA = { Characters = replacement }
        T.equal(module.GetCharacters(), replacement)
        env.SYNDICATOR_DATA = nil
        T.equal(next(module.GetCharacters()), nil)
    end)

    T.test("Syndicator: reject other invalid character database types", function()
        for _, value in ipairs({ 42, true, false }) do
            local module = loadSyndicator({ Characters = value })
            T.equal(type(module.GetCharacters()), "table")
            T.equal(next(module.GetCharacters()), nil)
        end
    end)

end
