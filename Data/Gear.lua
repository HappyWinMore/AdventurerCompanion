-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local addonName, AC = ...

AC.Gear = {}
local G = AC.Gear
-- Class IDs 2 = Weapon, 4 = Armor. Numeric subclasses avoid locale guesses.
G.Slots = {
    INVTYPE_HEAD={1}, INVTYPE_NECK={2}, INVTYPE_SHOULDER={3},
    INVTYPE_CHEST={5}, INVTYPE_ROBE={5}, INVTYPE_WAIST={6},
    INVTYPE_LEGS={7}, INVTYPE_FEET={8}, INVTYPE_WRIST={9},
    INVTYPE_HAND={10}, INVTYPE_FINGER={11,12}, INVTYPE_TRINKET={13,14},
    INVTYPE_CLOAK={15}, INVTYPE_WEAPON={16,17}, INVTYPE_WEAPONMAINHAND={16},
    INVTYPE_WEAPONOFFHAND={17}, INVTYPE_2HWEAPON={16}, INVTYPE_SHIELD={17},
    INVTYPE_HOLDABLE={17}, INVTYPE_RANGED={18}, INVTYPE_RANGEDRIGHT={18},
    INVTYPE_THROWN={18}, INVTYPE_RELIC={18},
}
G.Labels = {
    "Head","Neck","Shoulders","Shirt","Chest","Waist","Legs","Feet","Wrists","Hands",
    "Ring 1","Ring 2","Trinket 1","Trinket 2","Back","Main Hand","Off Hand","Ranged","Tabard",
}
local armorCaps = {
    WARRIOR=3, PALADIN=3, HUNTER=2, SHAMAN=2, ROGUE=2, DRUID=2,
    PRIEST=1, MAGE=1, WARLOCK=1,
}
local shields = { WARRIOR=true, PALADIN=true, SHAMAN=true }
-- Deliberately conservative class allowlists plus positive learned-skill
-- evidence. Custom class rules can be extended after live verification.
local weaponSets = {
    WARRIOR={0,1,2,3,4,5,6,7,8,10,13,15,16,18},
    PALADIN={0,1,4,5,6,7,8},
    HUNTER={0,1,2,3,6,7,8,10,13,15,16,18},
    SHAMAN={0,1,4,5,10,13,15},
    ROGUE={0,2,3,4,7,13,15,16,18},
    DRUID={4,5,10,13,15},
    PRIEST={4,10,15,19},
    MAGE={7,10,15,19},
    WARLOCK={7,10,15,19},
}
local weaponAllowed = {}
for class, list in pairs(weaponSets) do
    weaponAllowed[class] = {}
    for _, subclass in ipairs(list) do weaponAllowed[class][subclass] = true end
end
local relics = { PALADIN=7, DRUID=8, SHAMAN=9 }

local function statNumber(value)
    return type(value) == "number" and value == value and value >= 0 and value < 1000000
end

-- Read the original item identity, not an unmodified base item for a random
-- enchantment. Metadata is cached only for a single search.
function G.Read(value, cache)
    local item = AC.Items.Identity(value)
    if not item then return nil end
    if cache and cache[item.itemKey] ~= nil then
        return cache[item.itemKey] or nil
    end
    local function fail()
        if cache then cache[item.itemKey] = false end
        return nil
    end
    local info = C_Item and C_Item.GetItemInfo or GetItemInfo
    local stats = C_Item and C_Item.GetItemStats or GetItemStats
    if not info or not stats then return fail() end
    local ok, name, link, quality, ilvl, minLevel, _, _, _, loc, texture, _, classID, subclassID, bindType =
        pcall(info, item.itemLink)
    if not ok or type(name) ~= "string" or name == "" or not G.Slots[loc] or not statNumber(ilvl)
        or not statNumber(minLevel) or (classID ~= 2 and classID ~= 4)
        or not statNumber(subclassID) then return fail() end
    local statOk, values = pcall(stats, item.itemLink)
    if not statOk or type(values) ~= "table" then return fail() end
    item.name, item.icon, item.quality = name, texture, quality
    local returned = AC.Items.Identity(link)
    item.displayLink = returned and (returned.itemKey == item.itemKey
        or item.itemKey == ("item:" .. item.itemID)) and link or item.itemLink
    item.level, item.required, item.loc = ilvl, minLevel, loc
    item.classID, item.subclass, item.bindType, item.stats = classID, subclassID, bindType, {}
    for key, value in pairs(values) do
        if type(key) == "string" and type(value) == "number" and value == value and math.abs(value) < 1000000 then item.stats[key] = value end
    end

    -- Inspect structured tooltip data without displaying or altering the
    -- player's tooltip. English restrictions are supported in this batch;
    -- other locales fail closed until verified localized parsing is added.
    local locale = GetLocale and GetLocale() or "enUS"
    local tt = C_TooltipInfo and C_TooltipInfo.GetHyperlink
    if tt and (locale == "enUS" or locale == "enGB") then
        local tooltipOK, data = pcall(tt, item.itemKey)
        if tooltipOK and type(data) == "table" and type(data.lines) == "table" and type(data.lines[1]) == "table"
            and type(data.lines[1].leftText) == "string" and data.lines[1].leftText ~= "" then
            item.tooltipKnown = true
            for _, line in ipairs(data.lines) do
                for _, str in pairs(type(line) == "table" and { line.leftText, line.rightText } or {}) do
                    if type(str) == "string" then
                        local plain = str:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                        local lower = plain:lower():match("^%s*(.-)%s*$")
                        if lower:match("^classes:") or lower:match("^races:")
                            or (lower:match("^requires%s") and not lower:match("^requires level %d+$"))
                            or lower:match("^requires:") or lower:match("^horde only")
                            or lower:match("^alliance only") then item.restricted = true end
                        local level = lower:match("^requires level (%d+)$")
                        if level then item.required = math.max(item.required, tonumber(level)) end
                        if lower:match("^unique") then item.unique = true end
                        if lower:match("^equip:") or lower:match("^use:")
                            or lower:match("^chance on hit:") or lower:match("^set:") then item.effects = true end
                        local armor = lower:match("^(%d+) armor$")
                        if armor then item.stats.RESISTANCE0_NAME = math.max(item.stats.RESISTANCE0_NAME or 0, tonumber(armor)) end
                        local dps = lower:match("([%d%.]+)%s+damage per second")
                        if dps and statNumber(tonumber(dps)) then item.dps = tonumber(dps) end
                    end
                end
            end
        end
    end
    if cache then cache[item.itemKey] = item end
    return item
end

local function occupied(raw)
    return raw ~= nil and raw ~= false and not (type(raw) == "table" and next(raw) == nil)
end

function G.Target(key, cache)
    local c = AC.Syndicator.GetCharacters()[key]
    local m = AC.Metadata.Get(key)
    local class = type(c) == "table" and type(c.details) == "table" and c.details.className
    if not armorCaps[class] or not m or not AC.Items.PositiveInteger(m.level)
        or type(c.equipped) ~= "table" then return nil end
    local result = { key=key, class=class, level=m.level, spec=m.spec, skills=m.skills,
        equipped={}, occupied={}, equippedIDs={} }
    for slot in pairs(G.Labels) do
        local raw = c.equipped[slot+1]
        if occupied(raw) then
            result.occupied[slot] = true
            local identity = AC.Items.Identity(raw)
            if identity then
                local locations = result.equippedIDs[identity.itemID] or {}
                locations[slot] = true
                result.equippedIDs[identity.itemID] = locations
            end
            result.equipped[slot] = G.Read(raw, cache)
        end
    end
    return result
end

local function trained(target, skill)
    return skill ~= nil and type(target.skills) == "table" and target.skills[skill] == true
end
local function wearing(target, classID, subclass)
    for _, item in pairs(target.equipped) do
        if item.classID == classID and item.subclass == subclass then return true end
    end
end

-- Allowed to equip is distinct from score desirability. The local player's
-- CanEquipItem/tooltip red text is not a verdict about the selected alt.
function G.Eligible(item, target, slot)
    if not item or not target or not item.tooltipKnown or item.restricted
        or item.required > target.level
        or (item.bindType ~= 0 and item.bindType ~= 2 and item.bindType ~= 3) then return false end
    local allowedSlot = false
    for _, id in ipairs(G.Slots[item.loc] or {}) do if id == slot then allowedSlot = true end end
    if not allowedSlot then return false end
    -- A random-suffix variant can improve the same base item in the same
    -- slot, but do not advertise a second copy across other slots.
    local locations = target.equippedIDs[item.itemID]
    if locations then
        for equippedSlot in pairs(locations) do
            if equippedSlot ~= slot then return false end
        end
        local old = target.equipped[slot]
        if not old or old.itemKey == item.itemKey then return false end
    end
    local main, off = target.equipped[16], target.equipped[17]
    if slot == 17 and target.occupied[16] and (not main or main.loc == "INVTYPE_2HWEAPON") then return false end
    if item.loc == "INVTYPE_2HWEAPON" and target.occupied[17] then return false end
    if slot == 16 and main and ((main.loc == "INVTYPE_2HWEAPON") ~= (item.loc == "INVTYPE_2HWEAPON")) then return false end
    -- Unique groups cannot be proven across different item IDs. Omit unique
    -- equipment rather than incorrectly promise a second usable copy.
    if item.unique then return false end

    if item.classID == 2 then
        local skill = AC.Training.WeaponSkills[item.subclass]
        if not weaponAllowed[target.class][item.subclass]
            or not (trained(target, skill) or wearing(target, 2, item.subclass)) then return false end
        if slot == 17 and (not main or main.classID ~= 2
            or not (trained(target, AC.Training.DualWield) or (off and off.classID == 2))) then return false end
        return true
    end
    if item.classID ~= 4 then return false end
    if item.loc == "INVTYPE_SHIELD" then
        return item.subclass == 6 and shields[target.class] == true
    elseif item.loc == "INVTYPE_RELIC" then
        return relics[target.class] == item.subclass
    elseif item.loc == "INVTYPE_NECK" or item.loc == "INVTYPE_FINGER"
        or item.loc == "INVTYPE_TRINKET" or item.loc == "INVTYPE_HOLDABLE"
        or item.loc == "INVTYPE_CLOAK" then
        return item.subclass == 0 or (item.loc == "INVTYPE_CLOAK" and item.subclass == 1)
    end
    local cap = armorCaps[target.class]
    if target.level >= 40 then
        if cap == 3 and (trained(target, AC.Training.Plate) or wearing(target, 4, 4)) then cap = 4 end
        if (target.class == "HUNTER" or target.class == "SHAMAN")
            and (trained(target, AC.Training.Mail) or wearing(target, 4, 3)) then cap = 3 end
    end
    return item.subclass >= 1 and item.subclass <= cap
end

-- Heuristic stat profiles, not a simulation or item-level comparison.
local roleWeights = {
    melee={str=2,agi=1.2,sta=1,int=0.15,spi=0.1,ap=1,crit=1.3,hit=1.4,armor=0.035,dps=4},
    agile={str=0.7,agi=2,sta=1,int=0.2,spi=0.1,ap=1,crit=1.3,hit=1.4,armor=0.035,dps=4},
    hunter={str=0.15,agi=2,sta=1,int=0.65,spi=0.2,ap=0.8,rap=1.1,crit=1.3,hit=1.4,armor=0.04,dps=5},
    tank={str=1.5,agi=1.4,sta=2.5,int=0.4,spi=0.1,ap=0.6,crit=0.5,hit=1,armor=0.13,dps=3,def=2,dodge=2,parry=2,block=2},
    caster={str=0.05,agi=0.1,sta=0.8,int=2,spi=0.8,sp=1.7,crit=1,hit=1.3,armor=0.025,dps=0.2},
    healer={str=0.05,agi=0.1,sta=0.8,int=2,spi=1.5,sp=1.3,heal=2,crit=0.8,armor=0.025,mp5=2,dps=0.15},
}
local keys = {
    str={"ITEM_MOD_STRENGTH_SHORT"}, agi={"ITEM_MOD_AGILITY_SHORT"}, sta={"ITEM_MOD_STAMINA_SHORT"},
    int={"ITEM_MOD_INTELLECT_SHORT"}, spi={"ITEM_MOD_SPIRIT_SHORT"},
    ap={"ITEM_MOD_ATTACK_POWER_SHORT"}, rap={"ITEM_MOD_RANGED_ATTACK_POWER_SHORT"},
    crit={"ITEM_MOD_CRIT_RATING_SHORT","ITEM_MOD_CRIT_MELEE_RATING_SHORT"},
    hit={"ITEM_MOD_HIT_RATING_SHORT","ITEM_MOD_HIT_MELEE_RATING_SHORT"},
    armor={"RESISTANCE0_NAME","ITEM_MOD_ARMOR_SHORT"},
    sp={"ITEM_MOD_SPELL_POWER_SHORT","ITEM_MOD_SPELL_DAMAGE_DONE_SHORT"},
    heal={"ITEM_MOD_HEALING_DONE_SHORT"},
    def={"ITEM_MOD_DEFENSE_SKILL_RATING_SHORT","ITEM_MOD_DEFENSE_SKILL_SHORT"},
    dodge={"ITEM_MOD_DODGE_RATING_SHORT"}, parry={"ITEM_MOD_PARRY_RATING_SHORT"},
    block={"ITEM_MOD_BLOCK_RATING_SHORT","ITEM_MOD_BLOCK_VALUE_SHORT"},
    mp5={"ITEM_MOD_MANA_REGENERATION_SHORT"},
}
function G.Profile(target)
    local c, s = target.class, target.spec
    if c == "WARRIOR" then return s == "Protection" and "tank" or "melee" end
    if c == "PALADIN" then return s == "Protection" and "tank" or s == "Holy" and "healer" or "melee" end
    if c == "ROGUE" then return "agile" end
    if c == "HUNTER" then return "hunter" end
    if c == "DRUID" then return s == "Feral Combat" and "agile" or s == "Restoration" and "healer" or "caster" end
    if c == "SHAMAN" then return s == "Enhancement" and "melee" or s == "Restoration" and "healer" or "caster" end
    if c == "PRIEST" then return (s == "Holy" or s == "Discipline") and "healer" or "caster" end
    return "caster"
end

-- Return weighted base stats and a breakdown of meaningful changes.
-- Aliases use max rather than summing duplicate representations.
function G.Score(item, target)
    local profile = G.Profile(target)
    local w = roleWeights[profile]
    local score, parts = 0, {}
    for name, aliases in pairs(keys) do
        local value = 0
        for _, key in ipairs(aliases) do
            local v = item.stats[key] or 0
            if math.abs(v) > math.abs(value) then value = v end
        end
        if value ~= 0 then
            parts[name] = value
            score = score + value * (w[name] or 0)
        end
    end
    if item.classID == 2 and item.dps then
        parts.dps = item.dps
        local weight = profile == "hunter" and item.loc ~= "INVTYPE_RANGED" and item.loc ~= "INVTYPE_RANGEDRIGHT" and 0.2 or w.dps
        score = score + item.dps * weight
    end
    return score, parts
end

function G.Compare(item, target, slot)
    if not G.Eligible(item, target, slot) then return nil end
    local old = target.equipped[slot]
    if target.occupied[slot] and not old then return nil end
    local score, stats = G.Score(item, target)
    if not old then
        return score, "Empty equipment slot", stats, {}
    end
    -- Do not compare against an unresolved effect, tooltip or weapon DPS.
    if not old.tooltipKnown or old.effects then return nil end
    if item.classID == 2 or old.classID == 2 then
        if item.classID ~= old.classID or not item.dps or not old.dps then return nil end
        -- Wand vs bow, melee/ranged or different ranged types cannot be
        -- reliably compared on DPS alone; class + skill still constrain them.
        if slot == 18 and item.subclass ~= old.subclass then return nil end
    end
    local before, oldStats = G.Score(old, target)
    local gain = score - before
    if gain <= 0.5 then return nil end
    return gain, "Higher weighted base-stat score", stats, oldStats
end
