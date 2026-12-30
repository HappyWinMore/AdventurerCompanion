-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local _, AC = ...
local C = {}
AC.MailClient = C

function C.Capacity()
    local n = _G.ATTACHMENTS_MAX_SEND
    if type(n) == "number" then return AC.Items.PositiveInteger(n, 20) end
end

function C.Read()
    local mail, send = _G.MailFrame, _G.SendMailFrame
    if not mail or not send or not mail:IsShown() or not send:IsShown() then
        return nil, "Open the native mailbox Send Mail tab."
    end
    local capacity = C.Capacity()
    local name, subject, body = _G.SendMailNameEditBox, _G.SendMailSubjectEditBox, _G.SendMailBodyEditBox
    if not capacity or not name or not subject or not body
        or not GetSendMailItem or not GetSendMailItemLink or not GetSendMailMoney or not GetSendMailCOD
        or not GetSendMailPrice or not GetMoney then return nil, "Native mail API unavailable; use manual attachment." end
    local ok, draft = pcall(function()
        local d = { name = name:GetText(), subject = subject:GetText(), body = body:GetText(),
            money = GetSendMailMoney(), cod = GetSendMailCOD(), price = GetSendMailPrice(),
            funds = GetMoney(), attachments = {}, count = 0, capacity = capacity }
        for _, field in ipairs({ "name", "subject", "body" }) do
            if type(d[field]) ~= "string" then error("Unknown mail text") end
        end
        for _, field in ipairs({ "money", "cod", "price", "funds" }) do
            if type(d[field]) ~= "number" or d[field] < 0 then error("Unknown mail amount") end
        end
        for i = 1, capacity do
            local label, id, texture, count = GetSendMailItem(i)
            local link = GetSendMailItemLink(i)
            local has = type(_G.HasSendMailItem) == "function" and _G.HasSendMailItem(i)
            -- Some client builds use zero sentinel values for empty slots.
            -- Treat positive evidence as an attachment, and fail closed if
            -- presence is reported but identity/count cannot be read.
            if has or (label and label ~= "") or (id and id ~= 0) or (texture and texture ~= 0) or
                (link and link ~= "") or (count and count ~= 0) then
                local item = AC.Items.Identity({ itemID = id, itemLink = link })
                if not item or type(link) ~= "string" or not AC.Items.PositiveInteger(count) then
                    error("Attachment identity unavailable")
                end
                item.quantity = count
                d.attachments[i] = item
                d.count = d.count + 1
            end
        end
        return d
    end)
    if ok then return draft end
    return nil, "Cannot read native draft safely; use manual attachment."
end

function C.Empty(draft)
    return draft and draft.name == "" and draft.subject == "" and draft.body == ""
        and draft.money == 0 and draft.cod == 0 and draft.count == 0
end

-- A positive client restriction is a block, never a reason to attempt
-- an alternate path around the game's mailing rules.
function C.AccountRestriction()
    for _, name in ipairs({"IsTrialAccount", "IsVeteranTrialAccount"}) do
        local fn = _G[name]
        if type(fn) == "function" then
            local ok, restricted = pcall(fn)
            if ok and restricted == true then return "The client reports trial-account restrictions; mail may be unavailable." end
        end
    end
end

function C.Ready()
    local restriction = C.AccountRestriction()
    if restriction then return nil, restriction end
    if not GetCursorInfo or GetCursorInfo() ~= nil then return nil, "Empty the cursor first." end
    if not InCombatLockdown or InCombatLockdown() then return nil, "Leave combat first." end
    local api = _G.C_Mail
    if api and api.IsCommandPending then
        local ok, pending = pcall(api.IsCommandPending)
        if not ok or pending ~= false then return nil, "Mail operation pending; wait." end
    end
    return true
end

function C.Fill(address)
    local ok = pcall(function()
        _G.SendMailNameEditBox:SetText(address)
        _G.SendMailSubjectEditBox:SetText("Adventurer Companion")
    end)
    return ok
end

-- Never call SendMail or a native Send button. Leave cursor/draft alone if
-- the client rejects a movement; the user can safely inspect/restore it.
function C.Attach(part, index)
    local api = C_Container
    local fn = part.quantity == part.count and api and api.PickupContainerItem
        or api and api.SplitContainerItem
    -- Do not fall back to a split if a whole-stack pickup is unavailable.
    if part.quantity == part.count then fn = api and api.PickupContainerItem end
    if not fn or not ClickSendMailItemButton or not GetCursorInfo then return nil end
    local ok
    if part.quantity == part.count then ok = pcall(fn, part.bag, part.slot)
    else ok = pcall(fn, part.bag, part.slot, part.quantity) end
    if not ok then return nil end
    local kind, id, link = GetCursorInfo()
    local item = kind == "item" and AC.Items.Identity({ itemID = id, itemLink = link })
    if not item or item.itemKey ~= part.itemKey then return nil end
    ok = pcall(ClickSendMailItemButton, index)
    if not ok or GetCursorInfo() ~= nil then return nil end
    return true
end
