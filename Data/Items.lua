-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local addonName, AC = ...

AC.Items = {}

function AC.Items.PositiveInteger(value, maximum)
    if type(value) == "string" then
        if not value:match("^%s*%d+%s*$") then return nil end
        value = tonumber(value)
    end
    if type(value) == "number" and value >= 1 and value <= (maximum or 2147483647)
        and value == math.floor(value) then
        return value
    end
end

-- Accept an ID, item link or a slot-shaped record. Persist only item identity,
-- not a bag location, since the player can move the item at any time.
function AC.Items.Identity(value)
    local id, link
    if type(value) == "table" then
        id = AC.Items.PositiveInteger(value.itemID or value.itemId)
        link = value.itemLink or value.hyperlink or value.link
        if link ~= nil and type(link) ~= "string" then return nil end
    elseif type(value) == "number" then
        id = AC.Items.PositiveInteger(value)
    elseif type(value) == "string" then
        link = value
        id = AC.Items.PositiveInteger(value)
        if id then link = nil end
    else
        return nil
    end

    local payload
    if link then
        payload = link:match("|H(item:[^|]+)|h") or link:match("^(item:[%d:%-]+)$")
        if not payload then return nil end
        local linkID = AC.Items.PositiveInteger(payload:match("^item:(%d+):") or payload:match("^item:(%d+)$"))
        if not linkID or (id and id ~= linkID) then return nil end
        id = linkID
    end
    if not id then return nil end
    return {
        itemID = id,
        itemLink = link or ("item:" .. id),
        itemKey = payload or ("item:" .. id),
    }
end

function AC.Items.Name(record)
    local link = record.itemLink
    local label = type(link) == "string" and link:match("|h%[(.-)%]|h")
    if label then return label end
    local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    if getInfo then
        local ok, name = pcall(getInfo, record.itemID)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
    return "Item " .. tostring(record.itemID)
end

function AC.Items.Icon(record)
    local getIcon = C_Item and C_Item.GetItemIconByID or GetItemIcon
    if getIcon then
        local ok, icon = pcall(getIcon, record.itemID)
        if ok and icon then return icon end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- This operation happens only in response to an explicit drop on an empty
-- addon slot. A valid item cursor is cleared back to its origin before the
-- ledger checks current bag stock. It is never placed into another game slot.
function AC.Items.TakeCursor()
    if not GetCursorInfo or not ClearCursor then return nil, "Item cursor API unavailable." end
    local kind, id, link = GetCursorInfo()
    if kind ~= "item" then return nil, "Drag an item from your bags." end
    local item = AC.Items.Identity({ itemID = id, itemLink = link })
    if not item then return nil, "Item identity unavailable." end
    local ok = pcall(ClearCursor)
    if not ok then return nil, "Could not return the item to its bag." end
    return item
end
