-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local addonName, AC = ...

AC.Recipes = {}
local R = AC.Recipes
local owner, professions = nil, {}

local function ownerCheck()
    local current = AC.Characters.GetCurrentKey()
    if current ~= owner then owner, professions = current, {} end
    return current
end

function R.Clear()
    professions = {}
end

-- Only simple, deterministic outputs with mandatory single-item basic
-- reagents are supported. Never guess a cost for alternative reagents.
function R.Parse(recipeID, info, schematic, profession)
    if type(info) ~= "table" or info.learned ~= true or type(schematic) ~= "table" then return nil end
    local itemID = AC.Items.PositiveInteger(schematic.outputItemID)
    if not itemID or not AC.Items.PositiveInteger(schematic.quantityMin)
        or schematic.quantityMin ~= schematic.quantityMax
        or type(schematic.reagentSlotSchematics) ~= "table" then return nil end
    local materials = {}
    local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 1
    for _, slot in pairs(schematic.reagentSlotSchematics) do
        if type(slot) ~= "table" then return nil end
        if slot.required == true or slot.reagentType == basic then
            if slot.reagentType ~= basic or type(slot.reagents) ~= "table" or #slot.reagents ~= 1 then return nil end
            local reagent = slot.reagents[1]
            local id = type(reagent) == "table" and AC.Items.PositiveInteger(reagent.itemID)
            local quantity = AC.Items.PositiveInteger(slot.quantityRequired)
            if not id or not quantity then return nil end
            materials[id] = (materials[id] or 0) + quantity
        elseif slot.required ~= false then return nil end
    end
    return { recipeID=recipeID, itemID=itemID, itemLink="item:" .. itemID,
        name=info.name or ("Recipe " .. recipeID), quantity=schematic.quantityMin,
        profession=profession, materials=materials }
end

-- Only read the logged-in player's own open profession. Linked recipes and
-- guild lists may contain learned flags for someone else. No UI is opened.
function R.ScanOpenProfession()
    if not ownerCheck() then return false end
    local api = C_TradeSkillUI
    if not api or not api.IsTradeSkillReady or not api.IsTradeSkillLinked or not api.IsTradeSkillGuild
        or not api.GetBaseProfessionInfo or not api.GetAllRecipeIDs or not api.GetRecipeInfo
        or not api.GetRecipeSchematic then return false end
    local ok, snapshot = pcall(function()
        if api.IsTradeSkillReady() ~= true or api.IsTradeSkillLinked() ~= false
            or api.IsTradeSkillGuild() ~= false then return nil end
        local p = api.GetBaseProfessionInfo()
        local id = type(p) == "table" and AC.Items.PositiveInteger(p.professionID)
        if not id or type(p.professionName) ~= "string" or not AC.Items.PositiveInteger(p.skillLevel) then return nil end
        local ids = api.GetAllRecipeIDs()
        if type(ids) ~= "table" or #ids == 0 or #ids > 5000 then return nil end
        local list, seen = {}, {}
        for _, recipeID in ipairs(ids) do
            recipeID = AC.Items.PositiveInteger(recipeID)
            if recipeID and not seen[recipeID] then
                seen[recipeID] = true
                local success, info = pcall(api.GetRecipeInfo, recipeID)
                if success and type(info) == "table" and info.learned == true then
                    local ready, data = pcall(api.GetRecipeSchematic, recipeID, false)
                    if ready then
                        local recipe = R.Parse(recipeID, info, data, p.professionName)
                        if recipe then list[#list+1] = recipe end
                    end
                end
            end
        end
        return { id=id, name=p.professionName, recipes=list }
    end)
    if not ok or not snapshot then return false end
    professions[snapshot.id] = snapshot
    return true
end

function R.List()
    ownerCheck()
    local result, scanned = {}, 0
    for _, p in pairs(professions) do
        scanned = scanned + 1
        for _, recipe in ipairs(p.recipes) do result[#result+1] = recipe end
    end
    table.sort(result, function(a,b) return a.recipeID < b.recipeID end)
    return result, scanned
end

function R.MaterialStatus(recipe, bags, sender)
    if not bags then return nil end
    local result, ready = {}, true
    for id, amount in pairs(recipe.materials) do
        local stock = bags[id] and bags[id].total or 0
        local protected = AC.Exchange.IsProtected(id)
        local available = protected and 0 or math.max(0, stock - AC.Exchange.Reserved(sender, id))
        local missing = math.max(0, amount - available)
        if missing > 0 then ready = false end
        result[#result+1] = { itemID=id, required=amount, available=available, missing=missing, protected=protected }
    end
    table.sort(result, function(a,b) return a.itemID < b.itemID end)
    return result, ready
end
