-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local _, AC = ...
local D = {}
AC.Destinations = D

function D.Text(value, max)
    return type(value) == "string" and #value > 0 and #value <= (max or 200)
        and not value:find("[%c|]") and value:match("%S") ~= nil
end

function D.Valid(p)
    return not not (type(p) == "table" and type(p.mapID) == "number" and AC.Items.PositiveInteger(p.mapID)
        and type(p.x) == "number" and type(p.y) == "number"
        and p.x >= 0 and p.x <= 1 and p.y >= 0 and p.y <= 1 and not (p.x == 0 and p.y == 0)
        and D.Text(p.name) and (p.zone == nil or D.Text(p.zone))
        and (p.method == "player" or p.method == "nearby" or p.method == "trainer" or p.method == "vendor" or p.method == "manual")
        and (p.npcID == nil or (type(p.npcID) == "number" and AC.Items.PositiveInteger(p.npcID)))
        and (p.observed == nil or (type(p.observed) == "number" and AC.Items.PositiveInteger(p.observed))))
end

local function read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a,b end
end
D.Read = read

function D.Position(map, unit)
    local pos = read(C_Map and C_Map.GetPlayerMapPosition, map, unit)
    if (type(pos) == "table" or type(pos) == "userdata") and type(pos.GetXY) == "function" then return read(pos.GetXY, pos) end
end

function D.Capture(nearby, unit)
    local map = read(C_Map and C_Map.GetBestMapForUnit, "player")
    if not AC.Items.PositiveInteger(map) then return nil, "Current map unavailable." end
    local x,y = D.Position(map,"player")
    local info = read(C_Map and C_Map.GetMapInfo, map)
    local zone = type(info) == "table" and info.name
    local sub = read(GetSubZoneText)
    if not D.Text(zone) then zone = read(GetRealZoneText) end
    if not D.Text(zone) then zone = nil end
    if not D.Text(sub) then sub = zone or ("Map " .. map) end
    local name, npcID = sub, nil
    if nearby then
        -- A merchant/target does not expose safe exact NPC map coordinates.
        -- Deliberate nearby capture requires a readable non-player creature GUID.
        local guid = read(UnitGUID, unit or "target")
        name = read(UnitName, unit or "target")
        npcID = type(guid) == "string" and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
        if not AC.Items.PositiveInteger(npcID) or not D.Text(name) then
            return nil, "Target the NPC first. Exact NPC coordinates are not available."
        end
    end
    local p = {mapID=map,x=x,y=y,name=name,zone=zone,method=nearby and "nearby" or "player",
        npcID=npcID,observed=time()}
    if not D.Valid(p) then return nil, "No valid map coordinates here; nothing saved." end
    return p
end

function D.Describe(p)
    if not D.Valid(p) then return "Invalid destination" end
    local prefix = p.method == "nearby" and "Last seen near " or p.method == "vendor" and "Database vendor: " or p.method == "manual" and "Edited waypoint: " or ""
    return string.format("%s%s — %s %.1f, %.1f (#%d)",
        prefix,p.name,p.zone or "Map",p.x*100,p.y*100,p.mapID)
end
