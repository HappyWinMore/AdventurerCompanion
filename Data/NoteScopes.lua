-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local _, AC = ...
local S = {}
AC.NoteScopes = S
S.Groups = {
    class = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" },
    armor = { "Cloth", "Leather", "Mail", "Plate" },
    profession = { 171, 164, 185, 333, 202, 129, 356, 182, 165, 186, 393, 197 },
}
S.ProfessionNames = { [171]="Alchemy", [164]="Blacksmithing", [185]="Cooking", [333]="Enchanting",
    [202]="Engineering", [129]="First Aid", [356]="Fishing", [182]="Herbalism",
    [165]="Leatherworking", [186]="Mining", [393]="Skinning", [197]="Tailoring" }
local armorCaps = { WARRIOR=3, PALADIN=3, HUNTER=2, SHAMAN=2, ROGUE=2, DRUID=2,
    PRIEST=1, MAGE=1, WARLOCK=1 }
function S.Valid(a)
    if a == nil then return true end
    if type(a) ~= "table" or not S.Groups[a.kind] then return false end
    for _, value in ipairs(S.Groups[a.kind]) do if a.value == value then return true end end
    return false
end
function S.Copy(a)
    if a and S.Valid(a) then return {kind=a.kind,value=a.value} end
end
function S.Equal(a,b)
    return a == b or (a and b and a.kind == b.kind and a.value == b.value) or false
end
function S.Label(a)
    if not a then return "Global note" end
    if a.kind == "profession" then return S.ProfessionNames[a.value] end
    if a.kind == "armor" then return a.value .. " proficiency" end
    return a.value:sub(1,1) .. a.value:sub(2):lower()
end
function S.ArmorTier(key)
    local c=AC.Syndicator.GetCharacters()[key]
    local class=type(c)=="table" and type(c.details)=="table" and c.details.className
    local meta=AC.Metadata.Get(key)
    local cap=armorCaps[class]
    if not cap then return nil end
    -- Match the highest known armour tier, not every lower tier. Require
    -- positive skill evidence for a higher tier.
    if meta and type(meta.level)=="number" and meta.level>=40 then
        if cap==3 and type(meta.skills)=="table" and meta.skills[AC.Training.Plate]==true then cap=4
        elseif (class=="HUNTER" or class=="SHAMAN") and type(meta.skills)=="table" and meta.skills[AC.Training.Mail]==true then cap=3 end
    end
    return S.Groups.armor[cap]
end
function S.Matches(note,key)
    if not key then return false end
    if note.context then return note.context == key end
    local a=note.audience
    if not a then return true end
    if not S.Valid(a) then return false end
    local c=AC.Syndicator.GetCharacters()[key]
    local class=type(c)=="table" and type(c.details)=="table" and c.details.className
    local meta=AC.Metadata.Get(key)
    if a.kind=="class" then return class==a.value end
    if a.kind=="profession" then
        for _,p in ipairs(meta and type(meta.professions)=="table" and meta.professions or {}) do
            if type(p)=="table" and p.skillLine==a.value and type(p.rank)=="number" and p.rank>0 then return true end
        end
        return false
    end
    return S.ArmorTier(key)==a.value
end
function S.Section(note,key,all)
    if note.context then return (all or note.context==key) and "character" or nil end
    if note.audience then return (all or S.Matches(note,key)) and "group" or nil end
    return "global"
end
