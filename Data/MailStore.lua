-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local addonName, AC = ...
local M = {}
AC.MailStore = M

local active, problem
local function stringKey(value) return type(value) == "string" and value ~= "" end
local function validLine(id, line)
    local item = type(line) == "table" and AC.Items.Identity(line)
    return item and type(id) == "number" and AC.Items.PositiveInteger(id)
        and type(line.itemID) == "number" and item.itemKey == line.itemKey
        and type(line.quantity) == "number" and AC.Items.PositiveInteger(line.quantity, 999999)
        and type(line.verified) == "number" and line.verified >= 0
        and line.verified <= line.quantity and line.verified == math.floor(line.verified)
end

function M.Initialize()
    active = nil
    problem = "Mail journal is damaged or unsupported; preserved without changes."
    if AC_MAIL_DISPATCH == nil then AC_MAIL_DISPATCH = { version = 1, pending = {} } end
    local data = AC_MAIL_DISPATCH
    if type(data) ~= "table" or data.version ~= 1 or type(data.pending) ~= "table" then return nil, problem end
    local seen = {}
    for sender, entry in pairs(data.pending) do
        if not stringKey(sender) or type(entry) ~= "table"
            or not stringKey(entry.recipient) or sender == entry.recipient
            or not stringKey(entry.address) or not stringKey(entry.state)
            or type(entry.lines) ~= "table" or not next(entry.lines)
            or type(entry.parts) ~= "table" or #entry.parts < 1 or #entry.parts > 20 then return nil, problem end
        for id, line in pairs(entry.lines) do
            if seen[id] or not validLine(id, line) then return nil, problem end
            seen[id] = true
        end
        local counts, verified = {}, {}
        for index, part in pairs(entry.parts) do
            local item = type(part) == "table" and AC.Items.Identity(part)
            local line = item and entry.lines[part.id]
            if not line or type(index) ~= "number" or not AC.Items.PositiveInteger(index, #entry.parts)
                or item.itemID ~= line.itemID or part.itemKey ~= item.itemKey
                or (line.itemKey ~= "item:" .. line.itemID and line.itemKey ~= part.itemKey)
                or type(part.verified) ~= "boolean" or type(part.quantity) ~= "number"
                or not AC.Items.PositiveInteger(part.quantity, 999999) then return nil, problem end
            counts[part.id] = (counts[part.id] or 0) + part.quantity
            verified[part.id] = (verified[part.id] or 0) + (part.verified and part.quantity or 0)
        end
        for id, line in pairs(entry.lines) do
            if counts[id] ~= line.quantity or verified[id] ~= line.verified then return nil, problem end
        end
    end
    for _, entry in pairs(data.pending) do entry.state = "uncertain" end
    active, problem = data, nil
    return true
end

function M.Get()
    if active and active == AC_MAIL_DISPATCH then return active end
    return nil, problem or "Mail journal is not initialized; reload before preparing mail."
end

function M.Pending(sender)
    local data = M.Get()
    return data and data.pending[sender] or nil
end

function M.IsReserved(id)
    local data = M.Get()
    if not data then return false end
    for _, entry in pairs(data.pending) do
        if entry.lines[id] then return true end
    end
    return false
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
    if name == addonName then M.Initialize(); self:UnregisterEvent("ADDON_LOADED") end
end)
