-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local _,AC=...
local A,D={},AC.Destinations
AC.NoteAttachments=A
A.MAX=6
local function positive(v) return type(v)=="number" and AC.Items.PositiveInteger(v) end
local function number(v,min) return type(v)=="number" and v>=min and v<=2147483647 and v==math.floor(v) end

function A.Valid(a)
    if type(a)~="table" or not D.Text(a.name) then return false end
    if a.discoveredBy~=nil and not D.Text(a.discoveredBy,250) then return false end
    if a.icon~=nil and not positive(a.icon) then return false end
    if a.kind=="location" then return D.Valid(a.destination)
    elseif a.kind=="recipe" then
        return a.destination==nil and positive(a.recipeID) and positive(a.professionID) and D.Text(a.profession)
    elseif a.kind=="vendor" or a.kind=="item" then
        local item=AC.Items.Identity(a)
        if not item or item.itemKey~=a.itemKey or not positive(a.itemID)
            or type(a.itemLink)~="string" or #a.itemLink>1024 then return false end
        if a.kind=="item" then return a.destination==nil end
        return D.Text(a.profession) and (a.professionID==nil or positive(a.professionID))
            and (a.destination==nil or (D.Valid(a.destination) and (a.destination.method=="nearby" or a.destination.method=="vendor")))
            and (a.state=="outstanding" or a.state=="completed" or a.state=="dismissed")
            and (a.price==nil or number(a.price,0)) and (a.stock==nil or number(a.stock,-1))
            and (a.pack==nil or positive(a.pack)) and (a.observed==nil or positive(a.observed))
    end
    return false
end

function A.ValidList(list)
    if list==nil then return true end
    if type(list)~="table" or #list>A.MAX then return false end
    local n=0
    for i,a in pairs(list) do
        if not positive(i) or i>#list or not A.Valid(a) then return false end
        n=n+1
    end
    return n==#list
end

-- Copy only known fields; do not persist live merchant indices, callbacks,
-- frames, arbitrary data or functions from API responses.
function A.Copy(a)
    if not A.Valid(a) then return nil end
    local out={}
    for _,k in ipairs({"kind","name","icon","recipeID","professionID","profession","itemID","itemKey","itemLink",
        "state","price","stock","pack","observed","discoveredBy"}) do out[k]=a[k] end
    if a.destination then
        local d={}
        for _,k in ipairs({"mapID","x","y","name","zone","method","npcID","observed"}) do d[k]=a.destination[k] end
        out.destination=d
    end
    return out
end

function A.PendingFor(key)
    local result=0
    if not key then return result end
    for _,note in ipairs(AC.Exchange.List("notes")) do
        if AC.NoteScopes.Matches(note,key) then
            for _,a in ipairs(note.attachments or {}) do
                if a.kind=="vendor" and a.state=="outstanding" then result=result+1 end
            end
        end
    end
    return result
end
