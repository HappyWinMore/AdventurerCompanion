-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Automated tests for persistent addon settings.

return function(T)

    -- Simulate the WoW environment in isolation.
    local function loadSettings(savedSettings, loadedAddonName)
        local frame = {
            events = {},
            scripts = {}
        }

        function frame:RegisterEvent(event)
            self.events[event] = true
        end

        function frame:UnregisterEvent(event)
            self.events[event] = nil
        end

        function frame:SetScript(event, callback)
            self.scripts[event] = callback
        end

        local environment = setmetatable({
            AC_SETTINGS = savedSettings,
            CreateFrame = function()
                return frame
            end
        }, {
            __index = _G
        })

        local chunk = assert(loadfile("Core/Settings.lua"))
        setfenv(chunk, environment)

        chunk("AdventurerCompanion", {})

        local registered = frame.events.ADDON_LOADED

        frame.scripts.OnEvent(
            frame,
            "ADDON_LOADED",
            loadedAddonName or "AdventurerCompanion"
        )

        return environment.AC_SETTINGS, frame, registered
    end

    T.test("Settings: first installation", function()
        local settings = loadSettings(nil)
        T.equal(type(settings), "table")
    end)

    T.test("Settings: default minimap table", function()
        local settings = loadSettings(nil)
        T.equal(type(settings.minimap), "table")
    end)

    T.test("Settings: minimap visible by default", function()
        local settings = loadSettings(nil)
        T.equal(settings.minimap.hide, false)
    end)

    T.test("Settings: preserve hidden minimap", function()
        local settings = loadSettings({
            minimap = { hide = true }
        })
        T.equal(settings.minimap.hide, true)
    end)

    T.test("Settings: preserve visible minimap", function()
        local settings = loadSettings({
            minimap = { hide = false }
        })
        T.equal(settings.minimap.hide, false)
    end)

    T.test("Settings: restore missing minimap table", function()
        local settings = loadSettings({})
        T.equal(type(settings.minimap), "table")
        T.equal(settings.minimap.hide, false)
    end)

    T.test("Settings: restore missing hide preference", function()
        local settings = loadSettings({
            minimap = {}
        })
        T.equal(settings.minimap.hide, false)
    end)

    T.test("Settings: recover invalid saved settings", function()
        local settings = loadSettings("invalid")
        T.equal(type(settings), "table")
        T.equal(settings.minimap.hide, false)
    end)

    T.test("Settings: recover invalid minimap settings", function()
        local settings = loadSettings({
            minimap = "invalid"
        })
        T.equal(type(settings.minimap), "table")
        T.equal(settings.minimap.hide, false)
    end)

    T.test("Settings: preserve unrelated preferences", function()
        local settings = loadSettings({
            customPreference = "preserved",
            minimap = {
                hide = true,
                minimapPos = 145
            }
        })

        T.equal(settings.customPreference, "preserved")
        T.equal(settings.minimap.minimapPos, 145)
    end)

    T.test("Settings: preserve existing settings table", function()
        local original = {
            minimap = { hide = true }
        }

        local settings = loadSettings(original)
        T.equal(settings, original)
    end)

    T.test("Settings: register ADDON_LOADED event", function()
        local _, _, registered = loadSettings(nil)
        T.equal(registered, true)
    end)

    T.test("Settings: ignore unrelated addon events", function()
        local settings, frame = loadSettings(nil, "OtherAddon")

        T.equal(settings, nil)
        T.equal(frame.events.ADDON_LOADED, true)
    end)

    T.test("Settings: unregister event after initialisation", function()
        local _, frame = loadSettings(nil)
        T.equal(frame.events.ADDON_LOADED, nil)
    end)

end