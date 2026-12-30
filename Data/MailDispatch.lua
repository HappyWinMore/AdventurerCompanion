-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local _, AC = ...
local D = {}
AC.MailDispatch = D
local E, P, C, S = AC.Exchange, AC.MailPlan, AC.MailClient, AC.MailStore

local busy = false
local expected
local function current() return AC.Characters.GetCurrentKey() end
function D.Pending() return S.Pending(current()) end
function D.Busy() return busy end

local function matches(draft, check)
    if not draft or not check or draft.name ~= check.name or draft.subject ~= check.subject
        or draft.body ~= "" or draft.money ~= 0 or draft.cod ~= 0
        or draft.count ~= check.count or draft.capacity ~= check.capacity then return false end
    for i = 1, draft.capacity do
        local a, b = draft.attachments[i], check.attachments[i]
        if (a and not b) or (b and not a)
            or (a and (a.itemKey ~= b.itemKey or a.quantity ~= b.quantity)) then return false end
    end
    return true
end

function D.Preview(recipient)
    -- If native capacity is unknown, show the outgoing ledger but don't attach.
    local capacity = C.Capacity()
    local preview = P.Build(recipient, capacity or 0)
    preview.reason = C.AccountRestriction() or preview.reason
        or (not capacity and "Open the native Send Mail tab to load attachment capacity." or nil)
    return preview
end

function D.Prepare(preview)
    local data, reason = S.Get()
    if not data then return nil, reason end
    if busy or D.Pending() then return nil, "Resolve the pending dispatch first." end
    if not preview or not preview.address or #preview.attachments == 0 then return nil, "No eligible shipment." end
    local plan = D.Preview(preview.recipient)
    if plan.sender ~= preview.sender or plan.address ~= preview.address
        or plan.signature ~= preview.signature or plan.reason then return nil, plan.reason or "Stock changed; review again." end
    local draft, err = C.Read()
    if not draft then return nil, err end
    if not C.Empty(draft) then return nil, "Existing mail draft preserved. Clear or send it yourself first." end
    local ready
    ready, err = C.Ready()
    if not ready then return nil, err end
    if draft.price > draft.funds then return nil, "Insufficient postage." end
    -- Check required movement APIs before touching the draft.
    if not C_Container or not ClickSendMailItemButton then return nil, "Attachment API unavailable; attach manually." end
    for _, p in ipairs(plan.attachments) do
        if (p.quantity == p.count and not C_Container.PickupContainerItem)
            or (p.quantity < p.count and not C_Container.SplitContainerItem) then
            return nil, "Required bag movement API unavailable; attach manually."
        end
    end
    local entry = { recipient = plan.recipient, address = plan.address, lines = plan.lines,
        parts = {}, state = "preparing", created = time() }
    -- Persist item identity/quantity, never physical bag coordinates.
    for i, part in ipairs(plan.attachments) do
        entry.parts[i] = { id = part.id, itemID = part.itemID, itemLink = part.itemLink,
            itemKey = part.itemKey, quantity = part.quantity, verified = false }
    end
    data.pending[plan.sender] = entry
    busy = true
    local function prepare()
        if not C.Fill(plan.address) then return nil, "Native address entry failed." end
        expected = { name = plan.address, subject = "Adventurer Companion", count = 0,
            capacity = draft.capacity, attachments = {} }
        for i, part in ipairs(plan.attachments) do
            local before = C.Read()
            local live = P.ReadSlot(part.bag, part.slot)
            if not C.Ready() or not matches(before, expected) or before.price > before.funds
                or current() ~= plan.sender or P.Recipient(plan.recipient) ~= plan.address
                or not live or live.itemKey ~= part.itemKey or live.count ~= part.count
                or E.IsProtected(part) then return nil, "Draft, eligibility or bags changed; inspect mail." end
            if not C.Attach(part, i) then return nil, "Attachment could not be verified; check your cursor and draft." end
            expected.attachments[i], expected.count = part, i
            local after = C.Read()
            if not matches(after, expected) then return nil, "Attachment readback differs; inspect mail." end
            local line = entry.lines[part.id]
            line.verified = line.verified + part.quantity
            entry.parts[i].verified = true
            if after.price > after.funds then return nil, "Insufficient postage for prepared draft; review manually." end
        end
        return true
    end
    local succeeded, ok, message = pcall(prepare)
    busy = false
    if not succeeded or not ok then
        entry.state = "uncertain"
        expected = nil
        return nil, (succeeded and message or "Client interrupted preparation; inspect mail.") .. " Journal retained."
    end
    entry.state = "review"
    return true, "Review the native mail, then press Send yourself. Reconcile here afterwards."
end

-- Success events carry no recipient or items. They never mutate Exchange.
function D.Event(event)
    local pending = D.Pending()
    if busy or not pending then return end
    if event == "MAIL_SEND_SUCCESS" then pending.state = "success observed"; expected = nil
    elseif event == "MAIL_FAILED" or event == "MAIL_CLOSED" or event == "PLAYER_LOGOUT" then
        if pending.state ~= "success observed" then pending.state = "uncertain" end
        expected = nil
    elseif event == "MAIL_SEND_INFO_UPDATE" and expected then
        if not matches(C.Read(), expected) then pending.state = "uncertain"; expected = nil end
    end
end

-- Called only after the player explicitly confirms exact verified amounts.
-- Do not infer delivery from a payloadless success event.
function D.Resolve(sent)
    if busy then return nil, "Preparation in progress." end
    local data, err = S.Get()
    if not data then return nil, err end
    local sender = current()
    local entry = sender and data.pending[sender]
    if not entry then return nil, "No pending dispatch." end
    if _G.MailFrame and _G.MailFrame:IsShown() and not C.Read() then
        return nil, "Open Send Mail so the native draft can be checked, or close the mailbox."
    end
    if not GetCursorInfo or GetCursorInfo() ~= nil then return nil, "Return the cursor item first." end
    if sent then
        if entry.state == "review" or entry.state == "preparing" then
            return nil, "Finish or cancel the native draft first."
        end
        local draft = C.Read()
        if draft and draft.count > 0 then return nil, "Native draft still contains attachments. Finish or clear it first." end
        local ok
        ok, err = E.RecordDispatch(sender, entry)
        if not ok then return nil, err end
    else
        -- Forgetting the journal never clears native mail or changes stock.
        local draft = C.Read()
        if draft and draft.count > 0 then return nil, "Clear or resolve the native attachments first." end
    end
    data.pending[sender] = nil
    expected = nil
    E.NotifyChanged()
    return true, sent and "Verified quantities reconciled." or "Journal released; queue unchanged."
end
