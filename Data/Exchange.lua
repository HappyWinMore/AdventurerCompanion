-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local addonName, AC = ...

AC.Exchange = {}
local E = AC.Exchange
local MAX = 999999
local kinds = { requests = true, outgoing = true, protected = true, notes = true }
local listeners = {}

local function character(key)
    return type(key) == "string" and type(AC.Syndicator.GetCharacters()[key]) == "table"
end

local function current()
    local key = AC.Characters.GetCurrentKey()
    if character(key) then return key end
end

local function amount(value)
    return AC.Items.PositiveInteger(value, MAX)
end

local function text(value, optional)
    if value == nil and optional then return "" end
    if type(value) ~= "string" or #value > 500 then return nil end
    local clean = value:match("^%s*(.-)%s*$")
    if clean == "" and not optional then return nil end
    return clean
end

function E.Subscribe(callback)
    assert(type(callback) == "function")
    listeners[#listeners + 1] = callback
end

local function changed(record)
    for _, callback in ipairs(listeners) do callback() end
    return record, nil
end

local function stamp(record)
    record.updated = time()
end

local function newRecord(data, kind, values)
    local id = AC.ExchangeStore.Allocate(data)
    if not id then return nil, "Exchange record limit reached." end
    values.id = id
    values.created = time()
    stamp(values)
    data[kind][id] = values
    return values
end

function E.Get(kind, id)
    local data = AC.ExchangeStore.Get()
    return data and kinds[kind] and data[kind][id] or nil
end

-- Returned records are references for display only. All writes go through E.
function E.List(kind, recipient, sender)
    local data = AC.ExchangeStore.Get()
    local result = {}
    if not data or not kinds[kind] then return result end
    for _, record in pairs(data[kind]) do
        if (not recipient or record.recipient == recipient)
            and (not sender or record.sender == sender) then
            result[#result + 1] = record
        end
    end
    table.sort(result, function(a, b) return a.id < b.id end)
    return result
end

local function matchingRequest(data, recipient, itemID)
    for _, record in pairs(data.requests) do
        if record.recipient == recipient and record.itemID == itemID then return record end
    end
end

function E.QueuedForRequest(recipient, itemID, exceptID)
    local sum = 0
    for _, record in ipairs(E.List("outgoing", recipient)) do
        if record.itemID == itemID and record.id ~= exceptID then sum = sum + record.quantity end
    end
    return sum
end

function E.Reserved(sender, itemID, exceptID, itemKey)
    local sum = 0
    local generic = "item:" .. tostring(itemID)
    for _, record in ipairs(E.List("outgoing", nil, sender)) do
        if record.itemID == itemID and record.id ~= exceptID
            and (not itemKey or record.itemKey == itemKey or record.itemKey == generic) then
            sum = sum + record.quantity
        end
    end
    return sum
end

-- A quantity is informative; every matching item ID is blocked account-wide.
-- Unknown/corrupt exchange state fails closed for future dispatch consumers.
function E.IsProtected(value)
    local item = AC.Items.Identity(value)
    if not item then return true end
    local data = AC.ExchangeStore.Get()
    if not data then return true end
    for _, record in pairs(data.protected) do
        if record.itemID == item.itemID then return true end
    end
    return false
end

function E.ProtectionRecords(itemID)
    local result = {}
    for _, record in ipairs(E.List("protected")) do
        if record.itemID == itemID then result[#result + 1] = record end
    end
    return result
end

function E.RequestStatus(record)
    local remaining = record.quantity - record.fulfilled
    local queued = E.QueuedForRequest(record.recipient, record.itemID)
    return {
        remaining = remaining,
        queued = queued,
        reserved = math.min(remaining, queued),
        missing = math.max(0, remaining - queued),
        complete = remaining == 0,
    }
end

function E.AddRequest(value, quantity)
    local data, err = AC.ExchangeStore.Get()
    if not data then return nil, err end
    local recipient, item, qty = current(), AC.Items.Identity(value), amount(quantity)
    if not recipient then return nil, "Current character is not identified." end
    if not item or not qty then return nil, "Choose an item and a positive whole quantity." end
    local record = matchingRequest(data, recipient, item.itemID)
    if record then
        if not amount(record.quantity + qty) then return nil, "Quantity exceeds the limit." end
        record.quantity = record.quantity + qty
        stamp(record)
    else
        item.recipient, item.quantity, item.fulfilled = recipient, qty, 0
        record, err = newRecord(data, "requests", item)
        if not record then return nil, err end
    end
    return changed(record)
end

function E.EditRequest(id, quantity)
    local data, err = AC.ExchangeStore.Get()
    if not data then return nil, err end
    local record, qty = data.requests[id], amount(quantity)
    if not record or not qty then return nil, "Invalid request or quantity." end
    local queued = E.QueuedForRequest(record.recipient, record.itemID)
    if qty < record.fulfilled or qty < record.fulfilled + queued then
        return nil, "Quantity cannot be lower than fulfilled plus queued; adjust the queue first."
    end
    record.quantity = qty
    stamp(record)
    return changed(record)
end

-- Explicit manual reconciliation only. Quantities reserved in queues are
-- reconciled from the corresponding outgoing record, not counted twice here.
function E.RecordReceived(id, quantity)
    local data, err = AC.ExchangeStore.Get()
    if not data then return nil, err end
    local record, qty = data.requests[id], amount(quantity)
    if not record or not qty then return nil, "Invalid request or quantity." end
    if current() ~= record.recipient then return nil, "Confirm receipt on the recipient character." end
    if qty > E.RequestStatus(record).missing then
        return nil, "Quantity exceeds unqueued demand; reconcile the matching outgoing record first."
    end
    record.fulfilled = record.fulfilled + qty
    stamp(record)
    return changed(record)
end

local function checkQueue(data, sender, recipient, item, qty, exceptID)
    if not sender or not character(recipient) or sender == recipient then
        return nil, "Select a different known alt as recipient."
    end
    if E.IsProtected(item.itemID) then return nil, "Protected Quest Item: not allowed in outgoing queues." end
    local stock = AC.Inventory.CurrentStock(item.itemID)
    if not stock then return nil, "Current bag stock is unavailable; return the item to your bags and retry." end
    if qty > stock.unbound - E.Reserved(sender, item.itemID, exceptID) then
        return nil, "Not enough known unbound, unreserved items in your current bags."
    end
    local generic = "item:" .. item.itemID
    if item.itemKey ~= generic
        and qty > (stock.variants[item.itemKey] or 0) - E.Reserved(sender, item.itemID, exceptID, item.itemKey) then
        return nil, "Not enough unreserved copies of this exact item variant."
    end
    local request = matchingRequest(data, recipient, item.itemID)
    if request and request.fulfilled < request.quantity then
        local available = request.quantity - request.fulfilled - E.QueuedForRequest(recipient, item.itemID, exceptID)
        if qty > available then return nil, "Quantity exceeds this alt's unreserved request." end
    end
    return true
end

function E.AddOutgoing(recipient, value, quantity, upgradeSlot)
    local data, err = AC.ExchangeStore.Get()
    if not data then return nil, err end
    local sender, item, qty = current(), AC.Items.Identity(value), amount(quantity)
    if not item or not qty then return nil, "Choose an item and a positive whole quantity." end
    -- Optional slot marker is only used for one-item upgrade suggestions.
    -- Ordinary manual quantities and legacy outgoing records remain unchanged.
    if upgradeSlot ~= nil then
        if type(upgradeSlot) ~= "number" or not AC.Items.PositiveInteger(upgradeSlot, 18)
            or upgradeSlot == 4 or qty ~= 1 then
            return nil, "Invalid suggested upgrade slot or quantity."
        end
        for _, record in pairs(data.outgoing) do
            if record.recipient == recipient
                and (record.itemID == item.itemID or record.upgradeSlot == upgradeSlot) then
                return nil, "An upgrade for this item or slot is already queued."
            end
        end
    end
    local existing
    for _, record in pairs(data.outgoing) do
        if record.sender == sender and record.recipient == recipient and record.itemKey == item.itemKey then
            existing = record
            break
        end
    end
    if existing and AC.MailStore and AC.MailStore.IsReserved(existing.id) then
        return nil, "Resolve this pending mail dispatch before editing its queue."
    end
    local total = qty + (existing and existing.quantity or 0)
    if not amount(total) then return nil, "Quantity exceeds the limit." end
    local ok
    ok, err = checkQueue(data, sender, recipient, item, total, existing and existing.id)
    if not ok then return nil, err end
    if existing then
        existing.quantity = total
        stamp(existing)
    else
        item.sender, item.recipient, item.quantity = sender, recipient, qty
        item.upgradeSlot = upgradeSlot
        existing, err = newRecord(data, "outgoing", item)
        if not existing then return nil, err end
    end
    return changed(existing)
end

function E.QueueRequest(id, quantity)
    local record, qty = E.Get("requests", id), amount(quantity)
    if not record or not qty then return nil, "Invalid request or quantity." end
    if qty > E.RequestStatus(record).missing then
        return nil, "Quantity exceeds this request's unreserved demand."
    end
    return E.AddOutgoing(record.recipient, record.itemID, qty)
end

function E.EditOutgoing(id, quantity)
    local data, err = AC.ExchangeStore.Get()
    if not data then return nil, err end
    local record, qty = data.outgoing[id], amount(quantity)
    if not record or not qty then return nil, "Invalid outgoing record or quantity." end
    if AC.MailStore and AC.MailStore.IsReserved(id) then return nil, "Pending mail dispatch; reconcile first." end
    if qty > record.quantity then
        if current() ~= record.sender then return nil, "Increase quantities only on the sending character." end
        local ok
        ok, err = checkQueue(data, record.sender, record.recipient, record, qty, id)
        if not ok then return nil, err end
    end
    record.quantity = qty
    stamp(record)
    return changed(record)
end

function E.RecordTransfer(id, quantity)
    local data, err = AC.ExchangeStore.Get()
    if not data then return nil, err end
    local record, qty = data.outgoing[id], amount(quantity)
    if not record or not qty or qty > record.quantity then return nil, "Invalid outgoing quantity." end
    if current() ~= record.sender then return nil, "Confirm completion on the sending character." end
    if AC.MailStore and AC.MailStore.IsReserved(id) then return nil, "Pending mail dispatch; reconcile first." end
    if E.IsProtected(record.itemID) then return nil, "Protection blocks this queue; remove the reservation or protection first." end
    local request = matchingRequest(data, record.recipient, record.itemID)
    if request then
        request.fulfilled = math.min(request.quantity, request.fulfilled + qty)
        stamp(request)
    end
    record.quantity = record.quantity - qty
    stamp(record)
    if record.quantity == 0 then data.outgoing[id] = nil end
    return changed(record)
end

-- Atomic ledger reconciliation of the current sender's saved journal.
-- Only readback-verified quantities are counted; no native mail action.
function E.RecordDispatch(sender, entry)
    local data, err = AC.ExchangeStore.Get()
    if not data then return nil, err end
    local journal = AC.MailStore and AC.MailStore.Get()
    if current() ~= sender or not journal or journal.pending[sender] ~= entry then
        return nil, "Dispatch does not match current sender."
    end
    local total = 0
    for id, line in pairs(entry.lines) do
        local r = data.outgoing[id]
        if not r or r.sender ~= sender or r.recipient ~= entry.recipient
            or r.itemID ~= line.itemID or r.itemKey ~= line.itemKey
            or r.quantity < line.quantity or E.IsProtected(r) then
            return nil, "Queue or protection changed; reconcile manually."
        end
        total = total + line.verified
    end
    if total == 0 then return nil, "No verified attachments; use manual reconciliation after releasing the journal." end
    for id, line in pairs(entry.lines) do
        if line.verified > 0 then
            local r = data.outgoing[id]
            local request = matchingRequest(data, r.recipient, r.itemID)
            if request then
                request.fulfilled = math.min(request.quantity, request.fulfilled + line.verified)
                stamp(request)
            end
            r.quantity = r.quantity - line.verified
            stamp(r)
            if r.quantity == 0 then data.outgoing[id] = nil end
        end
    end
    -- Consume the journal atomically with the ledger changes.
    journal.pending[sender] = nil
    return true
end

function E.AddProtection(recipient, value, quantity, note)
    local data, err = AC.ExchangeStore.Get()
    if not data then return nil, err end
    local item, qty, clean = AC.Items.Identity(value), amount(quantity), text(note, true)
    if not character(recipient) then return nil, "Select a known character for this quest item." end
    if not item or not qty or clean == nil then return nil, "Invalid item, quantity or quest note." end
    local record
    for _, valueRecord in pairs(data.protected) do
        if valueRecord.recipient == recipient and valueRecord.itemID == item.itemID then
            record = valueRecord
            break
        end
    end
    if record then
        if not amount(record.quantity + qty) then return nil, "Quantity exceeds the limit." end
        record.quantity = record.quantity + qty
        if clean ~= "" then record.note = clean end
        stamp(record)
    else
        item.recipient, item.quantity, item.note = recipient, qty, clean
        record, err = newRecord(data, "protected", item)
        if not record then return nil, err end
    end
    return changed(record)
end

function E.EditProtection(id, quantity, note)
    local data, err = AC.ExchangeStore.Get()
    if not data then return nil, err end
    local record, qty, clean = data.protected[id], amount(quantity), text(note, true)
    if not record or not qty or clean == nil then return nil, "Invalid protection or note." end
    record.quantity, record.note = qty, clean
    stamp(record)
    return changed(record)
end

function E.AddNote(value, context, attachment)
    local data, err = AC.ExchangeStore.Get()
    if not data then return nil, err end
    local author, clean = current(), text(value)
    if not author or not clean then return nil, "A current character and note text (1-500 bytes) are required." end
    if context ~= nil and not character(context) then return nil, "Select a known character or make the note global." end
    local attachments
    if attachment ~= nil then
        local a=AC.NoteAttachments and AC.NoteAttachments.Copy(attachment)
        if not a then return nil, "Invalid note bookmark." end
        a.discoveredBy=author
        if not AC.NoteAttachments.Valid(a) then return nil, "Invalid discovering character." end
        attachments={a}
    end
    local record
    record, err = newRecord(data, "notes", { author = author, text = clean, context = context, attachments=attachments })
    if not record then return nil, err end
    return changed(record)
end

function E.EditNote(id, value)
    local data, err = AC.ExchangeStore.Get()
    if not data then return nil, err end
    local record, clean = data.notes[id], text(value)
    if not record or not clean then return nil, "Note text must contain 1-500 bytes." end
    record.text = clean
    stamp(record)
    return changed(record)
end

-- Add typed note bookmarks without rewriting existing note text or moving items.
function E.AddNoteAttachment(id, value)
    local data, err = AC.ExchangeStore.Get()
    if not data then return nil, err end
    local record, a = data.notes[id], AC.NoteAttachments.Copy(value)
    local author = current()
    if not record or not a or not author then return nil, "Invalid note, bookmark or current character." end
    local list = record.attachments or {}
    if #list >= AC.NoteAttachments.MAX then return nil, "Note already has six bookmarks." end
    a.discoveredBy = author
    if not AC.NoteAttachments.Valid(a) then return nil, "Invalid discovering character." end
    list[#list+1] = a
    record.attachments = list
    stamp(record)
    return changed(record)
end

-- Replace only a selected location bookmark, after validating the whole
-- destination. Vendor evidence and other note attachments are untouched.
function E.EditLocationBookmark(id,index,expected,name,map,x,y)
    local data,err=AC.ExchangeStore.Get()
    if not data then return nil,err end
    local r=data.notes[id]
    local a=r and r.attachments and r.attachments[index]
    if not a or a~=expected or a.kind~="location" then return nil,"Select a location bookmark again." end
    local d=AC.Destinations
    local mapID=AC.Items.PositiveInteger(map)
    local mx,my=tonumber(x),tonumber(y)
    if not mapID or not mx or not my then return nil,"Enter map ID and percentage coordinates." end
    local info=d.Read(_G.C_Map and C_Map.GetMapInfo,mapID)
    if mapID~=a.destination.mapID and (type(info)~="table" or not d.Text(info.name)) then return nil,"Unknown map ID." end
    local dest={mapID=mapID,x=mx/100,y=my/100,name=name,
        zone=type(info)=="table" and d.Text(info.name) and info.name or (mapID==a.destination.mapID and a.destination.zone or nil),
        method="manual"}
    if not d.Valid(dest) then return nil,"Invalid waypoint name or coordinates (0–100). Nothing changed." end
    local replacement={kind="location",name=name,destination=dest,discoveredBy=a.discoveredBy}
    replacement=AC.NoteAttachments.Copy(replacement)
    if not replacement then return nil,"Invalid bookmark." end
    r.attachments[index]=replacement
    stamp(r)
    return changed(r)
end

function E.RemoveNoteAttachment(id, index, expected)
    local data, err = AC.ExchangeStore.Get()
    if not data then return nil, err end
    local r = data.notes[id]
    local a = r and r.attachments and r.attachments[index]
    if not a or a ~= expected then return nil, "Bookmark changed; select it again." end
    table.remove(r.attachments,index)
    stamp(r)
    return changed(r)
end

function E.SetVendorState(id,index,expected,state)
    local data, err = AC.ExchangeStore.Get()
    if not data then return nil, err end
    local r = data.notes[id]
    local a = r and r.attachments and r.attachments[index]
    if not a or a ~= expected or a.kind ~= "vendor"
        or (state ~= "outstanding" and state ~= "completed" and state ~= "dismissed") then
        return nil, "Invalid vendor reminder."
    end
    a.state = state
    stamp(r)
    return changed(r)
end

-- Note links refer to stable ledger record IDs, not raw item IDs. A link
-- is informational only and does not create, remove or move physical items.
function E.LinkedItems(id)
    local result = {}
    if not id then return result end
    for _, kind in ipairs({"requests","outgoing","protected"}) do
        for _, item in ipairs(E.List(kind)) do
            if item.noteID == id then result[#result+1] = {kind=kind, record=item} end
        end
    end
    return result
end

function E.NoteLabel(note)
    return note and ((note.title and note.title ~= "" and note.title) or note.text) or ""
end

-- Atomic edit/create and optional association with an existing ledger row.
-- All validation happens before allocation or changes; old schema remains
-- valid (optional fields only). Never replace another note implicitly.
function E.SaveNote(id, value, title, context, audience, linkKind, linkID, expected, attachment)
    local data, err = AC.ExchangeStore.Get()
    if not data then return nil, err end
    local author, clean, heading = current(), text(value,true), text(title,true)
    if clean=="" and heading and heading~="" then clean=heading end
    if not author or not clean or clean=="" or not heading or #heading > 100 then
        return nil, "Enter note text (up to 500 bytes) or a title (up to 100 bytes)."
    end
    if (context ~= nil and not character(context)) or not AC.NoteScopes.Valid(audience)
        or (context ~= nil and audience ~= nil) then return nil, "Invalid note audience." end
    local note = id and data.notes[id]
    if id and not note then return nil, "Note no longer exists." end
    if note and expected and (note.text ~= expected.text or note.title ~= expected.title
        or note.context ~= expected.context or not AC.NoteScopes.Equal(note.audience, expected.audience)) then
        return nil, "Saved note changed. Copy your draft and reopen the note."
    end
    for _, link in ipairs(E.LinkedItems(id)) do
        if context ~= link.record.recipient or audience then
            return nil, "Unlink item records before changing this note's audience."
        end
    end
    local link
    if linkKind or linkID then
        link = linkKind ~= "notes" and kinds[linkKind] and data[linkKind][linkID]
        if not link or not context or audience or link.recipient ~= context then
            return nil, "Select a matching character item record to attach."
        end
        if link.noteID and link.noteID ~= id then return nil, "Item already has a note; open that note instead." end
    end
    local part
    if attachment then
        part = AC.NoteAttachments.Copy(attachment)
        if not part then return nil, "Invalid note bookmark." end
        part.discoveredBy=author
        if not AC.NoteAttachments.Valid(part) or (note and #(note.attachments or {})>=AC.NoteAttachments.MAX) then
            return nil,"Invalid bookmark or note already has six bookmarks."
        end
    end
    if not note then
        note, err = newRecord(data, "notes", {author=author})
        if not note then return nil, err end
    end
    note.text, note.title, note.context, note.audience = clean, heading ~= "" and heading or nil, context, AC.NoteScopes.Copy(audience)
    if part then
        note.attachments=note.attachments or {}
        note.attachments[#note.attachments+1]=part
    end
    stamp(note)
    if link then link.noteID=note.id; stamp(link) end
    return changed(note)
end

function E.UnlinkNote(kind,id,expectedID)
    local data, err=AC.ExchangeStore.Get()
    if not data then return nil,err end
    local record=kind~="notes" and kinds[kind] and data[kind][id]
    if not record or not expectedID or record.noteID~=expectedID then return nil,"Item note changed." end
    record.noteID=nil; stamp(record)
    return changed(record)
end

-- Optional character scope, independent of the attached item's profession.
function E.SetNoteContext(id,context)
    local data, err = AC.ExchangeStore.Get()
    if not data then return nil, err end
    local r=data.notes[id]
    if not r or (context ~= nil and not character(context)) then return nil, "Invalid note or character." end
    for _,link in ipairs(E.LinkedItems(id)) do
        if link.record.recipient~=context then return nil,"Unlink item records before changing scope." end
    end
    r.context,r.audience=context,nil
    stamp(r)
    return changed(r)
end

-- Deliberate ledger removal; no item is removed from any actual inventory.
function E.Remove(kind, id)
    local data, err = AC.ExchangeStore.Get()
    if not data then return nil, err end
    local record = kinds[kind] and data[kind][id]
    if not record then return nil, "Record no longer exists." end
    if kind == "outgoing" and AC.MailStore and AC.MailStore.IsReserved(id) then
        return nil, "Pending mail dispatch; reconcile first."
    end
    if kind == "requests" and E.QueuedForRequest(record.recipient, record.itemID) > 0 then
        return nil, "Remove or reconcile matching outgoing queues before cancelling this request."
    end
    if kind == "notes" then
        for _,link in ipairs(E.LinkedItems(id)) do link.record.noteID=nil; stamp(link.record) end
    end
    data[kind][id] = nil
    return changed(record)
end

function E.NotifyChanged() changed(true) end

function E.Summary()
    local summary = { requests = 0, outgoing = 0, notes = 0, protected = 0, blocked = 0 }
    for _, record in ipairs(E.List("requests")) do
        if record.quantity > record.fulfilled then summary.requests = summary.requests + 1 end
    end
    local sender = current()
    if sender then
        for _, record in ipairs(E.List("outgoing", nil, sender)) do
            summary.outgoing = summary.outgoing + 1
            if E.IsProtected(record.itemID) then summary.blocked = summary.blocked + 1 end
        end
    end
    summary.notes = #E.List("notes")
    summary.protected = #E.List("protected")
    return summary
end
