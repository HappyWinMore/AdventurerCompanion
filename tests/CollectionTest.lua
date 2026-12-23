-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
return function(T)
    local loadModule = dofile("tests/LoadModule.lua")

    local function setup(options)
        options = options or {}
        local state = { collects = 0, updates = 0, frames = 0, timers = {} }
        local frame = { events = {} }
        function frame:RegisterEvent(event)
            if event == options.unsupportedEvent then error("unsupported event") end
            self.events[event] = true
        end
        function frame:SetScript(event, callback)
            self[event] = callback
        end
        local env = {
            CreateFrame = function()
                state.frames = state.frames + 1
                return frame
            end,
        }
        if not options.noTimer then
            env.C_Timer = {
                After = function(delay, fn)
                    state.timers[#state.timers + 1] = { delay, fn }
                end
            }
        end

        local AC = {
            Metadata = {
                Collect = function() state.collects = state.collects + 1 end
            }
        }
        loadModule("Core/Collection.lua", env, AC)
        local function updated() state.updates = state.updates + 1 end
        AC.Collection.Start(updated)

        function state.fire(event)
            if frame.events[event] then frame.OnEvent(frame, event) end
        end

        return AC, state, frame, updated
    end

    T.test("Collection: start creates one collector; double start is a no-op", function()
        local AC, state, frame, updated = setup()
        T.equal(AC.Collection.Start(updated), frame)
        T.equal(state.frames, 1)
    end)

    T.test("Collection: register all supported collection events", function()
        local _, _, frame = setup()
        for _, event in ipairs({
            "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP",
            "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED", "CHARACTER_POINTS_CHANGED",
            "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED",
            "SKILL_LINES_CHANGED", "TRADE_SKILL_LIST_UPDATE", "PLAYER_LOGOUT",
        }) do
            T.equal(frame.events[event], true)
        end
    end)

    T.test("Collection: an unsupported event does not block later registrations", function()
        local _, _, frame = setup({ unsupportedEvent = "TRAIT_CONFIG_UPDATED" })
        T.equal(frame.events.TRAIT_CONFIG_UPDATED, nil)
        T.equal(frame.events.PLAYER_LOGOUT, true)
        T.equal(frame.events.SKILL_LINES_CHANGED, true)
    end)

    T.test("Collection: event updates metadata before notifying", function()
        local _, state = setup()
        state.fire("PLAYER_LEVEL_UP")
        T.equal(state.collects, 1)
        T.equal(state.updates, 1)
        state.fire("SKILL_LINES_CHANGED")
        T.equal(state.collects, 2)
        T.equal(state.updates, 2)
    end)

    T.test("Collection: entering world retries and notifies after delay", function()
        local _, state = setup()
        state.fire("PLAYER_ENTERING_WORLD")
        T.equal(state.collects, 1)
        T.equal(state.updates, 1)
        T.equal(#state.timers, 1)
        T.equal(state.timers[1][1], 2)
        state.timers[1][2]()
        T.equal(state.collects, 2)
        T.equal(state.updates, 2)
    end)

    T.test("Collection: missing timer API is safe", function()
        local _, state = setup({ noTimer = true })
        state.fire("PLAYER_ENTERING_WORLD")
        T.equal(state.collects, 1)
        T.equal(state.updates, 1)
        T.equal(#state.timers, 0)
    end)

    T.test("Collection: logout collects without UI notification", function()
        local _, state = setup()
        state.fire("PLAYER_LOGOUT")
        T.equal(state.collects, 1)
        T.equal(state.updates, 0)
    end)
end
