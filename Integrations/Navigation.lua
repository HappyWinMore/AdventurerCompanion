-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local _, AC = ...
local N, D = {}, AC.Destinations
AC.Navigation = N
local owner = "AdventurerCompanion"
local active
local serial=0

local function pole()
    local p = _G.Polestar
    local api = type(p) == "table" and type(p.Nav) == "table" and p.Nav.API
    if type(api) == "table" and api.version == 1 and type(api.Navigate) == "function"
        and type(api.Cancel) == "function" then return api end
end
local function shortestPath()
    local sp=_G.ShortestPathForever
    local api=type(sp)=="table" and sp.API
    if type(api)=="table" and (api.version==1 or api.version==2)
        and type(api.Navigate)=="function" and type(api.Cancel)=="function" then return api end
end
local function nativeMatches(p)
    local api = _G.C_Map
    local current = api and D.Read(api.GetUserWaypoint)
    if (type(current) ~= "table" and type(current) ~= "userdata") or current.uiMapID ~= p.mapID then return false end
    local pos=current.position
    if type(pos) ~= "table" and type(pos) ~= "userdata" then return false end
    local x,y = D.Read(pos.GetXY, pos)
    return type(x) == "number" and type(y) == "number"
        and math.abs(x-p.x) < 0.00001 and math.abs(y-p.y) < 0.00001
end

-- Only cleanup our transient route, never clear another addon's waypoints.
function N.Cancel()
    if not active then return true end
    local old = active
    active = nil
    if old.kind == "Polestar" or old.kind == "Shortest Path Forever" then
        local ok, result = pcall(old.api.Cancel,owner)
        -- false means the owner's route is no longer active.
        if not ok or type(result) ~= "boolean" then active = old; return nil end
    elseif old.kind == "TomTom" then
        local ok = pcall(old.api.RemoveWaypoint,old.api,old.uid)
        if not ok then active = old; return nil end
    elseif old.kind == "Map pin" and nativeMatches(old.point) then
        -- A native pin has no owner token. Do not remove it automatically,
        -- even if equal coordinates could belong to our previous write.
        -- Let the user clear it with the native map.
    end
    return true
end

function N.Go(p)
    if not D.Valid(p) then return nil, "Invalid waypoint." end
    if InCombatLockdown and InCombatLockdown() then return nil, "Leave combat first." end
    local apiMap = _G.C_Map
    if apiMap and apiMap.GetMapInfo and not D.Read(apiMap.GetMapInfo,p.mapID) then
        return nil, "Map unavailable on this client. " .. D.Describe(p)
    end
    if not N.Cancel() then return nil, "Previous waypoint could not be released; check navigation." end
    local title = (p.method == "nearby" and "Last seen near " or "") .. p.name
    local api = pole()
    if api then
        local ok, result = pcall(api.Navigate,owner,p.mapID,p.x,p.y,title)
        if ok and result == true then active={kind="Polestar",api=api}; return "Polestar",D.Describe(p) end
        -- If the provider throws or returns an undocumented response, it
        -- may have created a route. Don't start a second provider blindly.
        if not ok or result ~= false then
            active={kind="Polestar",api=api}
            return nil, "Polestar response uncertain; cancel or inspect its route. " .. D.Describe(p)
        end
    end
    api=shortestPath()
    if api then
        -- Do not replace an unrelated journey. Use the owner-aware API
        -- rather than private route internals.
        if type(api.Active)=="function" and D.Read(api.Active)==true then
            local stop=D.Read(api.CurrentStop,owner)
            if not stop then return nil,"Shortest Path Forever is guiding another journey. Cancel it first. "..D.Describe(p) end
        end
        local ok,result=pcall(api.Navigate,owner,p.mapID,p.x,p.y,title)
        if ok and result==true then
            active={kind="Shortest Path Forever",api=api}
            return "Shortest Path Forever",D.Describe(p)
        end
        if not ok or result~=false then
            active={kind="Shortest Path Forever",api=api}
            return nil,"Shortest Path Forever response uncertain; cancel or inspect its route. "..D.Describe(p)
        end
    end
    local tt = _G.TomTom
    if type(tt) == "table" and type(tt.AddWaypoint) == "function" and type(tt.RemoveWaypoint) == "function" then
        -- Unique label to avoid taking ownership of a previously existing
        -- waypoint at the same coordinates. Never use ClearAllWaypoints.
        serial=serial+1
        local ok, uid = pcall(tt.AddWaypoint,tt,p.mapID,p.x,p.y,
            {title="AC: " .. title .. " [" .. time() .. "-" .. serial .. "]",persistent=false,from=owner,source=owner,crazy=true,cleardistance=0})
        if ok and uid then
            active={kind="TomTom",api=tt,uid=uid}
            -- Some TomTom builds select the provided waypoint explicitly;
            -- never choose the closest unrelated waypoint.
            if type(tt.SetCrazyArrow) == "function" then
                pcall(tt.SetCrazyArrow,tt,uid,10,title)
            end
            return "TomTom",D.Describe(p)
        end
        return nil,"TomTom response uncertain; inspect its route. " .. D.Describe(p)
    end
    -- Native map has one user pin; preserve any existing pin without an
    -- owner token. Set a new one only if the pin slot is demonstrably empty.
    local factory = _G.UiMapPoint
    if apiMap and type(factory) == "table" and factory.CreateFromCoordinates
        and apiMap.GetUserWaypoint and apiMap.SetUserWaypoint and apiMap.CanSetUserWaypointOnMap then
        local ok, current = pcall(apiMap.GetUserWaypoint)
        if ok and not current and D.Read(apiMap.CanSetUserWaypointOnMap,p.mapID) == true then
            local point = D.Read(factory.CreateFromCoordinates,p.mapID,p.x,p.y)
            if point then
                local success, result = pcall(apiMap.SetUserWaypoint,point)
                if success and (result == true or nativeMatches(p)) then
                    active={kind="Map pin",point=p}; return "Map pin",D.Describe(p)
                end
            end
        end
    end
    return "Coordinates",D.Describe(p) .. " (no route started; use the displayed coordinates)"
end
