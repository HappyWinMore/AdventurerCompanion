-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local _, AC = ...
local P = {}
AC.MailPlan = P
local E = AC.Exchange

local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if ok then return value end
end

local function realmMatches(details)
    if type(details) ~= "table" then return false end
    local realm, normalized = call(GetRealmName), call(GetNormalizedRealmName)
    return (type(realm) == "string" and realm ~= "" and details.realm == realm)
        or (type(normalized) == "string" and normalized ~= "" and details.realmNormalized == normalized)
end

function P.Recipient(key)
    local sender = AC.Characters.GetCurrentKey()
    local chars = AC.Syndicator.GetCharacters()
    local from, to = chars[sender], chars[key]
    local d = type(to) == "table" and to.details
    local name = type(d) == "table" and d.character
    if not sender or sender == key or not from or not realmMatches(from.details)
        or not realmMatches(d) or type(name) ~= "string" or name == ""
        or name:find("[%c|%-]") or name:match("^%s") or name:match("%s$") then
        return nil, "Only a different, known same-realm character can be prepared."
    end
    local count = 0
    for _, char in pairs(chars) do
        local details = type(char) == "table" and char.details
        if realmMatches(details) and type(details.character) == "string"
            and details.character:lower() == name:lower() then count = count + 1 end
    end
    if count ~= 1 then return nil, "Recipient name is ambiguous." end
    local liveFaction = call(UnitFactionGroup, "player")
    local liveSelfFound = call(_G.C_PlayerInfo and _G.C_PlayerInfo.IsSelfFoundActive)
    local target = AC.Metadata.Get(key)
    if not target or not target.faction or target.selfFound==nil then
        return nil,"Recipient mail eligibility not recorded. Log into the recipient once and retry."
    end
    if liveFaction~="Horde" and liveFaction~="Alliance" or liveSelfFound==nil then
        return nil,"Sender mail eligibility unavailable from the client; manual mail only if allowed."
    end
    if target.faction~=liveFaction then return nil,"Different factions; automatic preparation is unavailable." end
    if liveSelfFound~=false or target.selfFound~=false then return nil,"Self-found or unknown eligibility; automatic preparation is unavailable." end
    return name
end

function P.ReadSlot(bag, slot)
    local api = C_Container
    local info = call(api and api.GetContainerItemInfo, bag, slot)
    if type(info) ~= "table" or info.isBound ~= false or info.isLocked ~= false
        or type(info.hyperlink) ~= "string" then return nil end
    local item = AC.Items.Identity(info)
    local count = AC.Items.PositiveInteger(info.stackCount)
    if not item or not count or E.IsProtected(item) then return nil end
    local getter = C_Item and C_Item.GetItemInfo or GetItemInfo
    if type(getter) ~= "function" then return nil end
    -- bindType is result 14. Only ordinary unbound, BoE and BoU items;
    -- other/unknown binding modes remain for manual review.
    local ok, _, _, _, _, _, _, _, _, _, _, _, _, _, binding = pcall(getter, item.itemLink)
    if not ok or (binding ~= 0 and binding ~= 2 and binding ~= 3) then return nil end
    item.bag, item.slot, item.count = bag, slot, count
    return item
end

function P.Slots()
    local api = C_Container
    if not api or not api.GetContainerNumSlots or not api.GetContainerItemInfo then return nil end
    local slots = {}
    local last = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag == 5 and 5 or 4
    for bag = 0, last do
        local n = call(api.GetContainerNumSlots, bag)
        if n == nil and bag == 5 then n = 0 end
        if type(n) ~= "number" or n < 0 or n > 200 or n ~= math.floor(n) then return nil end
        for slot = 1, n do
            local item = P.ReadSlot(bag, slot)
            if item then item.remaining = item.count; slots[#slots + 1] = item end
        end
    end
    return slots
end

-- Reserve exact variants first, then generic items, for ALL recipients.
-- Never transfer a slot's reserved share to another recipient, and use each
-- physical slot only once per draft (the remainder can be used next time).
function P.Build(recipient, capacity)
    local sender = AC.Characters.GetCurrentKey()
    local rows, attachments, lines, signatures = {}, {}, {}, {}
    local result = { recipient = recipient, sender = sender, rows = rows,
        attachments = attachments, lines = lines }
    if not sender or not AC.ExchangeStore.Get() then result.reason = "Exchange unavailable."; return result end
    local address, reason = P.Recipient(recipient)
    result.address, result.reason = address, reason
    local slots = P.Slots()
    local records = E.List("outgoing", nil, sender)
    table.sort(records, function(a, b)
        local ag, bg = a.itemKey == "item:" .. a.itemID, b.itemKey == "item:" .. b.itemID
        if ag ~= bg then return not ag end
        return a.id < b.id
    end)
    local used = {}
    for _, record in ipairs(records) do
        local wanted, prepared = record.quantity, 0
        local generic = record.itemKey == "item:" .. record.itemID
        if slots and not AC.MailStore.IsReserved(record.id) and not E.IsProtected(record) then
            for _, item in ipairs(slots) do
                if wanted > 0 and item.remaining > 0 and record.itemID == item.itemID
                    and (generic or record.itemKey == item.itemKey) then
                    local n = math.min(wanted, item.remaining)
                    if record.recipient == recipient and not used[item] and #attachments < (capacity or 0) then
                        local part = { id = record.id, bag = item.bag, slot = item.slot,
                            itemID = item.itemID, itemLink = item.itemLink, itemKey = item.itemKey,
                            count = item.count, quantity = n }
                        attachments[#attachments + 1] = part
                        used[item] = true
                        prepared = prepared + n
                        signatures[#signatures + 1] = table.concat({ record.id, item.bag, item.slot,
                            item.itemKey, item.count, n }, "/")
                    end
                    item.remaining, wanted = item.remaining - n, wanted - n
                end
            end
        end
        if record.recipient == recipient then
            rows[#rows + 1] = { record = record, quantity = prepared,
                reason = E.IsProtected(record) and "Protected" or (AC.MailStore.IsReserved(record.id)
                    and "Pending dispatch" or (prepared == 0 and "Unavailable/reserved" or nil)) }
            if prepared > 0 then
                lines[record.id] = { itemID = record.itemID, itemLink = record.itemLink,
                    itemKey = record.itemKey, quantity = prepared, verified = 0 }
            end
            signatures[#signatures + 1] = record.id .. ":" .. record.quantity
        end
    end
    if not slots then result.reason = "Carried bag locations unavailable; manual attachment only." end
    result.signature = table.concat(signatures, ";")
    return result
end

function P.Requests()
    local sender, results = AC.Characters.GetCurrentKey(), {}
    if not sender then return results end
    local slots = P.Slots()
    local stock = {}
    for _, item in ipairs(slots or {}) do stock[item.itemID] = (stock[item.itemID] or 0) + item.count end
    for _, r in ipairs(E.List("requests")) do
        local missing = E.RequestStatus(r).missing
        if r.recipient ~= sender and missing > 0 then
            local qty = math.max(0, math.min(missing, (stock[r.itemID] or 0) - E.Reserved(sender, r.itemID)))
            results[#results + 1] = { record = r, quantity = qty, missing = missing }
        end
    end
    return results
end
