-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local addonName, AC = ...

AC.ExchangeStore = {}

local KINDS = { "requests", "outgoing", "protected", "notes" }
local ready, problem = false, "Exchange data is not initialized."
local activeData

local function key(value)
    return type(value) == "string" and value ~= ""
end

local function validRecord(kind, id, record)
    if not AC.Items.PositiveInteger(id) or type(id) ~= "number"
        or type(record) ~= "table" or record.id ~= id then return false end
    if kind == "notes" then
        return key(record.author) and type(record.text) == "string"
            and #record.text <= 500 and (record.context == nil or key(record.context))
            and (record.title == nil or (type(record.title) == "string" and #record.title <= 100))
            and AC.NoteScopes.Valid(record.audience) and not (record.context and record.audience)
            and (not AC.NoteAttachments or AC.NoteAttachments.ValidList(record.attachments))
    end
    local item = AC.Items.Identity(record)
    if record.noteID ~= nil and (type(record.noteID) ~= "number" or not AC.Items.PositiveInteger(record.noteID)) then return false end
    if not item or type(record.itemID) ~= "number" or item.itemKey ~= record.itemKey
        or type(record.itemLink) ~= "string" or not key(record.recipient) or type(record.quantity) ~= "number"
        or not AC.Items.PositiveInteger(record.quantity, 999999) then return false end
    if kind == "requests" then
        return type(record.fulfilled) == "number" and record.fulfilled >= 0
            and record.fulfilled <= record.quantity and record.fulfilled == math.floor(record.fulfilled)
    elseif kind == "outgoing" then
        local slot = record.upgradeSlot
        return key(record.sender) and record.sender ~= record.recipient
            and (slot == nil or (type(slot) == "number" and AC.Items.PositiveInteger(slot, 18) ~= nil and slot ~= 4))
    else
        return record.note == nil or (type(record.note) == "string" and #record.note <= 500)
    end
end

-- Preserve unknown schema versions or malformed records instead of silently
-- deleting them or pretending lost reservations don't exist.
function AC.ExchangeStore.Initialize()
    if AC_EXCHANGE == nil then
        AC_EXCHANGE = { version = 1, nextID = 1, requests = {}, outgoing = {}, protected = {}, notes = {} }
    end
    local data = AC_EXCHANGE
    if type(data) ~= "table" or data.version ~= 1
        or type(data.nextID) ~= "number" or not AC.Items.PositiveInteger(data.nextID) then
        ready, problem = false, "Exchange data has an unknown or damaged format; not modified."
        return false, problem
    end
    local seen = {}
    for _, kind in ipairs(KINDS) do
        if type(data[kind]) ~= "table" then
            ready, problem = false, "Exchange data has an invalid " .. kind .. " table; not modified."
            return false, problem
        end
        local identities = {}
        for id, record in pairs(data[kind]) do
            if seen[id] or not validRecord(kind, id, record) then
                ready, problem = false, "Exchange data contains invalid records; not modified."
                return false, problem
            end
            seen[id] = true
            if kind ~= "notes" then
                local identity = record.recipient .. "\001" .. tostring(record.itemID)
                if kind == "outgoing" then
                    identity = record.sender .. "\001" .. identity .. "\001" .. record.itemKey
                end
                if identities[identity] then
                    ready, problem = false, "Exchange data contains duplicate records; not modified."
                    return false, problem
                end
                identities[identity] = true
            end
        end
    end
    for _, kind in ipairs({ "requests", "outgoing", "protected" }) do
        for _, record in pairs(data[kind]) do
            if record.noteID then
                local note = data.notes[record.noteID]
                if not note or note.context ~= record.recipient or note.audience then
                    ready, problem = false, "Exchange data has invalid note links; not modified."
                    return false, problem
                end
            end
        end
    end
    ready, problem, activeData = true, nil, data
    return true
end

function AC.ExchangeStore.Get()
    if ready and AC_EXCHANGE == activeData then return activeData end
    return nil, problem or "Exchange data changed unexpectedly; reload before editing."
end

function AC.ExchangeStore.Allocate(data)
    local id = data.nextID
    while id <= 2147483646 and (data.requests[id] or data.outgoing[id] or data.protected[id] or data.notes[id]) do
        id = id + 1
    end
    if id > 2147483646 then return nil end
    data.nextID = id + 1
    return id
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
    if name == addonName then
        AC.ExchangeStore.Initialize()
        self:UnregisterEvent("ADDON_LOADED")
    end
end)
