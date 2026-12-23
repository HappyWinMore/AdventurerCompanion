-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
-- Load a module with isolated WoW globals (Lua 5.1).
return function(path, globals, AC)
    local env = setmetatable(globals or {}, { __index = _G })
    env._G = env
    AC = AC or {}
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    chunk("AdventurerCompanion", AC)
    return AC, env
end
