-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local addonName, AC = ...

AC.Upgrades = {}
local U, G = AC.Upgrades, AC.Gear

local function candidates(item, target, source, result, recipe, bags, sender)
    if not item or AC.Exchange.IsProtected(item.itemID) then return end
    for _, slot in ipairs(G.Slots[item.loc] or {}) do
        local gain, reason, stats, oldStats = G.Compare(item, target, slot)
        if gain then
            local materials, ready
            if recipe then materials, ready = AC.Recipes.MaterialStatus(recipe, bags, sender) end
            result[#result+1] = {
                item=item, slot=slot, gain=gain, reason=reason, stats=stats, oldStats=oldStats,
                old=target.equipped[slot], profile=G.Profile(target), source=source,
                recipe=recipe, materials=materials, ready=ready, recipient=target.key,
            }
        end
    end
end

-- Deterministically allocate at most one recommendation per slot and
-- one per item ID (rings and one-handed weapons must not be promised twice).
local function best(rows)
    table.sort(rows, function(a,b)
        if a.gain ~= b.gain then return a.gain > b.gain end
        if a.ready ~= b.ready then return a.ready == true end
        if a.slot ~= b.slot then return a.slot < b.slot end
        if a.item.itemKey ~= b.item.itemKey then return a.item.itemKey < b.item.itemKey end
        return (a.recipe and a.recipe.recipeID or 0) < (b.recipe and b.recipe.recipeID or 0)
    end)
    local result, used = {}, {}
    -- Main-hand / off-hand suggestions are compared independently against
    -- the existing set. Never show a one-hand proposal beside a two-hander.
    local twoHanded = false
    for _, row in ipairs(rows) do
        if not result[row.slot] and not used[row.item.itemID]
            and not (row.slot == 17 and twoHanded)
            and not (row.item.loc == "INVTYPE_2HWEAPON" and result[17]) then
            result[row.slot] = row
            used[row.item.itemID] = true
            if row.item.loc == "INVTYPE_2HWEAPON" then twoHanded = true end
        end
    end
    return result
end

function U.Find(recipient, mode)
    local sender = AC.Characters.GetCurrentKey()
    if not sender or not recipient or sender == recipient then return {}, "Select another character." end
    if not AC.ExchangeStore.Get() then return {}, "Exchange data unavailable; recommendations disabled." end
    local cache = {}
    local target = G.Target(recipient, cache)
    if not target then return {}, "Alt needs a saved level, class and equipment snapshot." end
    local bags = AC.Inventory.ScanCurrentBags()
    if not bags then return {}, "Current bag stock unavailable." end
    local rows, scanned = {}, 0
    if mode == "craft" then
        local recipes
        recipes, scanned = AC.Recipes.List()
        if scanned == 0 then return {}, "Open each of your crafting professions to scan recipes." end
        for _, recipe in ipairs(recipes) do
            -- Outputs are item IDs, not a promise about random suffixes.
            local item = G.Read(recipe.itemID, cache)
            candidates(item, target, "craft", rows, recipe, bags, sender)
        end
    else
        for id, stock in pairs(bags) do
            if stock.unbound > AC.Exchange.Reserved(sender, id) and not AC.Exchange.IsProtected(id) then
                for key, count in pairs(stock.variants) do
                    if count > AC.Exchange.Reserved(sender, id, nil, key) then
                        local item = G.Read(key, cache)
                        candidates(item, target, "bag", rows)
                    end
                end
            end
        end
    end
    local result = best(rows)
    local count = 0
    for _ in pairs(result) do count = count+1 end
    local suffix = mode == "craft" and (" (" .. scanned .. " profession(s) scanned)") or ""
    if count == 0 then return result, "No verified candidates yet" .. suffix .. "." end
    return result, count .. " possible upgrade(s)" .. suffix .. "."
end

-- A clicked result may have become stale. Require the same current best
-- candidate and recipient at click time; the exchange ledger validates again.
local function recheck(recipient, slot, itemKey, mode, recipeID)
    local all = U.Find(recipient, mode)
    local row = all[slot]
    if not row or row.item.itemKey ~= itemKey or (recipeID and (not row.recipe or row.recipe.recipeID ~= recipeID)) then
        return nil, "Recommendation changed; review refreshed equipment."
    end
    return row
end

function U.Queue(recipient, slot, itemKey)
    local row, err = recheck(recipient, slot, itemKey, "bag")
    if not row then return nil, err end
    return AC.Exchange.AddOutgoing(recipient, row.item, 1)
end

-- Explicit modifier-click only. Requests are for this crafter, not the
-- selected recipient. Do not duplicate already-outstanding material demand.
function U.RequestMaterials(recipient, slot, itemKey, recipeID)
    local row, err = recheck(recipient, slot, itemKey, "craft", recipeID)
    if not row then return nil, err end
    if not row.materials then return nil, "Material availability unknown." end
    local sender = AC.Characters.GetCurrentKey()
    local count, skipped, failures = 0, 0, 0
    for _, mat in ipairs(row.materials) do
        if mat.missing > 0 then
            if mat.protected then
                skipped = skipped + 1
            else
                local already = 0
                for _, request in ipairs(AC.Exchange.List("requests", sender)) do
                    if request.itemID == mat.itemID then already = request.quantity - request.fulfilled end
                end
                local needed = mat.missing - already
                if needed > 0 then
                    if AC.Exchange.AddRequest(mat.itemID, needed) then count = count+1 else failures = failures+1 end
                end
            end
        end
    end
    return count, count .. " material request(s) added; " .. skipped .. " protected skipped; " .. failures .. " failed."
end
