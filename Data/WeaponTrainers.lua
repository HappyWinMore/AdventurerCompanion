-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local _, AC = ...
local W = {}
AC.WeaponTrainers = W

-- Independently structured game facts. See ADVENTURE.md for sources and
-- caveats. Locations use the Forever 1.60.1 city map IDs and fractions.
local trainers = {
    {"Horde","Hanashi",1454,.815,.196,"Orgrimmar", {45,44,136,176,172}},
    {"Horde","Sayoc",1454,.817,.196,"Orgrimmar", {45,173,473,44,176,172}},
    {"Horde","Ansekhwa",1456,.400,.631,"Thunder Bluff", {46,54,136,160}},
    {"Horde","Archibald",1458,.573,.328,"Undercity", {226,173,43,229,55}},
    {"Alliance","Ilyenia Moonfire",1457,.577,.460,"Darnassus", {45,173,473,136,176}},
    {"Alliance","Bixi Wobblebonk",1455,.622,.896,"Ironforge", {226,173,176}},
    {"Alliance","Buliwyf Stonehand",1455,.612,.895,"Ironforge", {473,46,44,172,54,160}},
    {"Alliance","Woo Ping",1453,.571,.577,"Stormwind City", {226,173,43,229,136,55}},
}
local skills = {
    {45,"Bows"},{226,"Crossbows"},{173,"Daggers"},{473,"Fist Weapons"},
    {46,"Guns"},{44,"1H Axes"},{54,"1H Maces"},{43,"1H Swords"},
    {229,"Polearms"},{136,"Staves"},{176,"Thrown"},{172,"2H Axes"},
    {160,"2H Maces"},{55,"2H Swords"},{228,"Wands"},
}
local compatible = {
    DRUID={173,473,54,160,229,136},
    HUNTER={45,226,46,176,173,473,44,43,172,55,229,136},
    MAGE={228,173,43,136},
    PALADIN={44,54,43,172,160,55,229},
    PRIEST={228,173,54,136},
    ROGUE={45,226,46,176,173,473,54,43},
    SHAMAN={173,473,44,54,172,160,136},
    WARLOCK={228,173,43,136},
    WARRIOR={45,226,46,176,173,473,44,54,43,229,136,172,160,55},
}
local function contains(lst,id)
    for _, value in ipairs(lst or {}) do if value == id then return true end end
    return false
end

function W.Rows(character, meta, all)
    local d = type(character) == "table" and character.details
    local class = type(d) == "table" and type(d.className) == "string" and d.className:upper()
    local allowed = compatible[class]
    if not allowed then return {}, "Class not recorded or not supported." end
    meta = type(meta) == "table" and meta or {}
    local result = {}
    for _, skill in ipairs(skills) do
        local id,name = skill[1],skill[2]
        local can = contains(allowed,id)
        if can or all then
            local available = type(meta.skills) == "table" and meta.skills[id] == true
            local unlearned = type(meta.skillObservations) == "table" and meta.skillObservations[id] == false
            local level = type(meta.level) == "number" and meta.level or nil
            local state
            if available then state="Learned"
            elseif not can then state="Unlearnable"
            elseif id == 228 then state="Unknown" -- innate, not sold
            elseif id == 229 and level and level < 20 then state="Level 20"
            elseif not level or (id ~= 229 and level < 10) then state="Check level"
            elseif unlearned then state="Not learned"
            else state="Unknown" end
            local row={id=id,name=name,state=state,trainers={},cost=id==229 and "1g" or "10s",
                prerequisite=id==229 and "Level 20" or "Reported level 1–10; verify with trainer"}
            if id==228 then row.cost,row.prerequisite=nil,"Innate class skill" end
            if can and id ~= 228 then
                for _, t in ipairs(trainers) do
                    if t[1]==meta.faction and contains(t[7],id) then
                        row.trainers[#row.trainers+1]={name=t[2],mapID=t[3],x=t[4],y=t[5],zone=t[6],method="trainer"}
                    end
                end
            end
            result[#result+1]=row
        end
    end
    return result
end
