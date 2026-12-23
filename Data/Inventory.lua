-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local addonName, AC = ...

AC.Inventory = {}

local function entry()
    return { total = 0, unbound = 0, unknownBinding = 0, variants = {} }
end

-- Read carried containers only. No bank, mail, auction, guild or equipped
-- items are accepted for a current outgoing reservation. Result is transient.
function AC.Inventory.ScanCurrentBags()
    local modern = C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo
    local getSlots = modern and C_Container.GetContainerNumSlots or GetContainerNumSlots
    local getInfo = modern and C_Container.GetContainerItemInfo or GetContainerItemInfo
    if not getSlots or not getInfo then return nil end
    local maxBag = 4
    if modern and ((Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag == 5)
        or NUM_TOTAL_EQUIPPED_BAG_SLOTS == 5) then
        maxBag = 5
    end

    local totals = {}
    for bag = 0, maxBag do
        local ok, slots = pcall(getSlots, bag)
        -- Some clients return nil for an unequipped optional reagent bag.
        if ok and slots == nil and bag == 5 then slots = 0 end
        if not ok or type(slots) ~= "number" or slots < 0 or slots ~= math.floor(slots) or slots > 200 then
            return nil
        end
        for slot = 1, slots do
            local item, count, bound
            if modern then
                local success, info = pcall(getInfo, bag, slot)
                if not success then return nil end
                if info then
                    if type(info) ~= "table" then return nil end
                    item = AC.Items.Identity(info)
                    count = AC.Items.PositiveInteger(info.stackCount)
                    bound = info.isBound
                    if not item or not count then return nil end
                end
            else
                local success, texture, stack, _, _, _, _, link, _, _, itemID, isBound = pcall(getInfo, bag, slot)
                if not success then return nil end
                if texture or itemID or link then
                    item = AC.Items.Identity({ itemID = itemID, itemLink = link })
                    count = AC.Items.PositiveInteger(stack)
                    bound = isBound
                    if not item or not count then return nil end
                end
            end
            if item then
                local stock = totals[item.itemID] or entry()
                totals[item.itemID] = stock
                stock.total = stock.total + count
                if bound == false then
                    stock.unbound = stock.unbound + count
                    stock.variants[item.itemKey] = (stock.variants[item.itemKey] or 0) + count
                elseif bound ~= true then
                    stock.unknownBinding = stock.unknownBinding + count
                end
            end
        end
    end
    return totals
end

function AC.Inventory.CurrentStock(itemID)
    local totals = AC.Inventory.ScanCurrentBags()
    if not totals then return nil end
    return totals[itemID] or entry()
end

-- Syndicator stores containers of slots in each character's bags and bank.
-- Do not guess at arbitrary nested fields or count opaque/malformed data as 0.
-- Empty snapshots are zero; absent/unrecognized snapshots are unknown (nil).
function AC.Inventory.CountSnapshot(containers, itemID)
    if type(containers) ~= "table" then return nil end
    local total = 0
    for bagIndex, container in pairs(containers) do
        if type(bagIndex) ~= "number" or type(container) ~= "table" then return nil end
        local slots = container
        if container.items ~= nil then
            if type(container.items) ~= "table" then return nil end
            slots = container.items
        end
        for slotIndex, slot in pairs(slots) do
            if type(slotIndex) ~= "number" then return nil end
            if slot ~= false then
                if type(slot) ~= "table" then return nil end
                if next(slot) then
                    local identity = AC.Items.Identity(slot)
                    if not identity then return nil end
                    local count = slot.itemCount == nil and 1 or AC.Items.PositiveInteger(slot.itemCount)
                    if not count then return nil end
                    if identity.itemID == itemID then total = total + count end
                end
            end
        end
    end
    return total
end

function AC.Inventory.Availability(itemID)
    local current = AC.Characters.GetCurrentKey()
    local totals = current and AC.Inventory.ScanCurrentBags()
    local result = {}
    for key, character in pairs(AC.Syndicator.GetCharacters()) do
        if type(key) == "string" and type(character) == "table" then
            local row = {
                key = key, live = key == current,
                bank = AC.Inventory.CountSnapshot(character.bank, itemID),
            }
            if row.live then
                if totals then
                    local stock = totals[itemID] or entry()
                    row.bags, row.unbound = stock.total, stock.unbound
                    row.unknownBinding = stock.unknownBinding
                end
            else
                row.bags = AC.Inventory.CountSnapshot(character.bags, itemID)
            end
            result[#result + 1] = row
        end
    end
    table.sort(result, function(a, b)
        if a.live ~= b.live then return a.live end
        return a.key < b.key
    end)
    return result
end
