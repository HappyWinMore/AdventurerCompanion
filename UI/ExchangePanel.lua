-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local addonName, AC = ...

AC.ExchangePanel = {}
local E = AC.Exchange
local WIDTH, HEIGHT, GAP, COLS, SLOT = 420, 490, 4, 8, 42
local TABS = {
    { key = "requests", label = "Needed for self", width = 120 },
    { key = "outgoing", label = "Send to alt", width = 100 },
    { key = "notes", label = "Notes", width = 72 },
    { key = "protected", label = "Quest items", width = 100 },
}

local function plain(value)
    return (tostring(value or ""):gsub("|", "||"))
end

local function button(parent, text, width, x, y, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 24)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

local function label(parent, x, y, w, h, font)
    local f = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    f:SetPoint("TOPLEFT", x, y)
    f:SetWidth(w)
    if h then f:SetHeight(h) end
    f:SetJustifyH("LEFT")
    f:SetJustifyV("TOP")
    f:SetWordWrap(true)
    return f
end

local function editBox(parent, width, height, x, y, numeric)
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetSize(width, height)
    box:SetPoint("TOPLEFT", x, y)
    box:SetAutoFocus(false)
    box:SetNumeric(numeric or false)
    box:SetMaxLetters(numeric and 6 or 500)
    box:SetFontObject("GameFontHighlight")
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return box
end

local function describeStock(row, itemID)
    local bags = row.bags == nil and "?" or tostring(row.bags)
    local bank = row.bank == nil and "?" or tostring(row.bank)
    local prefix = row.live and "Live bags: " or "Saved bags: "
    local s = plain(row.key) .. "  " .. prefix .. bags .. " / saved bank: " .. bank
    if row.live and row.unbound ~= nil then
        s = s .. " / unbound: " .. row.unbound
    end
    local reserved = E.Reserved(row.key, itemID)
    if reserved > 0 then s = s .. " / queued: " .. reserved end
    return s
end

-- Pure geometry decision. Compare both sides in UIParent coordinates.
function AC.ExchangePanel.ChooseSide(left, right, screenWidth, width)
    if type(left) ~= "number" or type(right) ~= "number" or type(screenWidth) ~= "number" then
        return "RIGHT"
    end
    local leftSpace, rightSpace = left, screenWidth - right
    if rightSpace >= width + GAP then return "RIGHT" end
    if leftSpace >= width + GAP then return "LEFT" end
    return leftSpace > rightSpace and "LEFT" or "RIGHT"
end

function AC.ExchangePanel.Attach(app)
    local viewer = app.Frame
    local frame = CreateFrame("Frame", "ACExchangeFrame", viewer, "BasicFrameTemplateWithInset")
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:Hide()

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOP", 0, -7)
    title:SetText("Character Exchange")

    local mode, all, selectedID = "requests", true, nil
    local pendingConfirmation
    local noteContext = false
    local textStatus = label(frame, 15, -456, WIDTH - 30, 29)
    textStatus:SetTextColor(1, 0.82, 0)
    local context = label(frame, 15, -62, WIDTH - 30, 30)
    local instructions = label(frame, 15, -115, WIDTH - 30, 28)
    local detail = label(frame, 15, -313, WIDTH - 30, 60)
    local tabs, cells, noteRows = {}, {}, {}
    local visibleRecords = {}
    local refresh, selectRecord, dropItem, switchMode
    local api = { Frame = frame, Title = title }

    local function status(message)
        textStatus:SetText(plain(message or ""))
    end

    local function anchor()
        local scale = viewer:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local left, right = viewer:GetLeft(), viewer:GetRight()
        local side = AC.ExchangePanel.ChooseSide(left and left * scale, right and right * scale,
            UIParent:GetWidth(), WIDTH * scale)
        frame:ClearAllPoints()
        if side == "LEFT" then
            frame:SetPoint("TOPRIGHT", viewer, "TOPLEFT", -GAP, 0)
        else
            frame:SetPoint("TOPLEFT", viewer, "TOPRIGHT", GAP, 0)
        end
        api.Side = side
    end

    local x = 10
    for _, tab in ipairs(TABS) do
        local key = tab.key
        tabs[key] = button(frame, tab.label, tab.width, x, -28, function() switchMode(key) end)
        x = x + tab.width + 2
    end

    local filter = button(frame, "All alts", 110, 15, -88, function()
        all = not all
        selectedID, pendingConfirmation = nil, nil
        refresh(true)
    end)
    local addLabel = label(frame, 137, -95, 52)
    addLabel:SetText("Add qty:")
    local addQty = editBox(frame, 55, 23, 192, -88, true)
    addQty:SetText("1")
    local idLabel = label(frame, 253, -95, 42)
    idLabel:SetText("ID/link:")
    local itemEntry = editBox(frame, 65, 23, 299, -88, false)
    local addByID = button(frame, "Add", 43, 369, -88, function() end)
    local addSuggested = button(frame, "Add suggested items", 162, 250, -88, function() end)
    addSuggested:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Add suggested items")
        GameTooltip:AddLine("Queue one of each displayed bag upgrade for the selected alt. Review and remove any unwanted items.", 1,1,1,true)
        GameTooltip:AddLine("Bags mode only. No items are moved or mailed.", 0.8,0.8,0.8,true)
        GameTooltip:Show()
    end)
    addSuggested:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local noteNew = button(frame, "New note", 110, 15, -88, function()
        selectedID, pendingConfirmation = nil, nil
        noteContext = false
        refresh(true)
    end)
    local noteScope = button(frame, "Global note", 150, 135, -88, function() end)
    noteScope:SetScript("OnClick", function()
        noteContext = not noteContext
        noteScope:SetText(noteContext and "Selected alt" or "Global note")
    end)

    local adventure = button(frame, "Bookmarks", 119, 292, -88, function()
        if app.Notes then app.Notes.Open(selectedID) end
    end)
    local scroll = CreateFrame("ScrollFrame", "ACExchangeScroll", frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 15, -144)
    scroll:SetSize(WIDTH - 47, 158)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(WIDTH - 47, 158)
    scroll:SetScrollChild(content)

    local qtyLabel = label(frame, 15, -380, 72)
    qtyLabel:SetText("Quantity:")
    local editQty = editBox(frame, 57, 23, 88, -373, true)
    local update = button(frame, "Update", 85, 154, -373, function() end)
    local remove = button(frame, "Remove", 118, 249, -373, function() end)
    local action = button(frame, "Record received", 165, 15, -407, function() end)
    local queueRequest = button(frame, "Queue to requester", 180, 197, -407, function() end)
    local noteScroll = CreateFrame("ScrollFrame", "ACExchangeNoteScroll", frame, "UIPanelScrollFrameTemplate")
    noteScroll:SetPoint("TOPLEFT", 17, -375)
    noteScroll:SetSize(WIDTH - 57, 53)
    local noteBox = CreateFrame("EditBox", nil, noteScroll)
    noteBox:SetSize(WIDTH - 57, 53)
    noteBox:SetFontObject("GameFontHighlight")
    noteBox:SetMultiLine(true)
    noteBox:SetAutoFocus(false)
    noteBox:SetMaxLetters(500)
    noteBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    noteBox:SetScript("OnTextChanged", function(self)
        local value = self:GetText() or ""
        local lines = 1
        for line in (value .. "\n"):gmatch("(.-)\n") do
            lines = lines + math.max(1, math.ceil(#line / 48))
        end
        self:SetHeight(math.max(53, lines * 16))
    end)
    noteScroll:SetScrollChild(noteBox)
    noteScroll:Hide()
    local saveNote = button(frame, "Save note", 122, 15, -430, function() end)
    local removeNote = button(frame, "Remove", 125, 146, -430, function() end)
    local questNote = editBox(frame, 205, 24, 15, -407, false)
    local saveQuestNote = button(frame, "Save quest note", 150, 228, -407, function() end)

    local function resetConfirm()
        pendingConfirmation = nil
        remove:SetText("Remove")
        removeNote:SetText("Remove")
        if mode == "requests" then action:SetText("Record received")
        else action:SetText("Record sent") end
    end

    local function confirm(key, control, caption)
        if pendingConfirmation == key then
            resetConfirm()
            return true
        end
        resetConfirm()
        pendingConfirmation = key
        control:SetText(caption)
        status("Press again to confirm this record change.")
        return false
    end

    local function currentRecord()
        return selectedID and E.Get(mode, selectedID)
    end

    local function showItemTooltip(cell)
        local record = cell.record
        GameTooltip:SetOwner(cell, "ANCHOR_RIGHT")
        if not record then
            GameTooltip:SetText("Drop an item here to record it")
        else
            GameTooltip:SetHyperlink(record.itemLink)
            GameTooltip:AddLine("Adventurer Companion", 1, 0.82, 0)
            if mode == "outgoing" then
                GameTooltip:AddLine(plain(record.sender) .. " -> " .. plain(record.recipient), 1, 1, 1, true)
            else
                GameTooltip:AddLine("For: " .. plain(record.recipient), 1, 1, 1, true)
            end
            GameTooltip:AddLine("Quantity: " .. record.quantity, 1, 1, 1)
            if mode == "outgoing" and record.upgradeSlot and AC.Gear then
                GameTooltip:AddLine("Suggested upgrade: " .. plain(AC.Gear.Labels[record.upgradeSlot]), 0.2, 1, 0.35)
            end
            if E.IsProtected(record.itemID) then
                GameTooltip:AddLine("Quest protection blocks outgoing items", 1, 0.25, 0.15, true)
            end
            GameTooltip:AddLine("Stock locations (saved snapshots may be stale)", 1, 0.82, 0, true)
            for _, row in ipairs(AC.Inventory.Availability(record.itemID)) do
                if row.live or row.bags == nil or row.bank == nil or row.bags > 0 or row.bank > 0 then
                    GameTooltip:AddLine(describeStock(row, record.itemID), 1, 1, 1, true)
                end
            end
        end
        GameTooltip:Show()
    end

    local function getCell(index)
        if cells[index] then return cells[index] end
        local cell = CreateFrame("Button", nil, content)
        cell:SetSize(SLOT, SLOT)
        cell:SetPoint("TOPLEFT", ((index - 1) % COLS) * (SLOT + 3), -math.floor((index - 1) / COLS) * (SLOT + 3))
        local background = cell:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints()
        background:SetColorTexture(0.08, 0.08, 0.08, 0.95)
        cell.icon = cell:CreateTexture(nil, "ARTWORK")
        cell.icon:SetPoint("TOPLEFT", 2, -2)
        cell.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        cell.count = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cell.count:SetPoint("BOTTOMRIGHT", -3, 3)
        cell.mark = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cell.mark:SetPoint("TOPLEFT", 3, -3)
        cell:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        cell:RegisterForClicks("LeftButtonUp")
        cell:SetScript("OnReceiveDrag", function(self)
            if not self.record then dropItem() else status("Use an empty slot to add an item.") end
        end)
        cell:SetScript("OnClick", function(self)
            if self.record then
                if IsShiftKeyDown and IsShiftKeyDown() and ChatEdit_InsertLink then
                    ChatEdit_InsertLink(self.record.itemLink)
                else
                    selectRecord(self.record.id)
                end
            elseif GetCursorInfo and GetCursorInfo() == "item" then
                dropItem()
            end
        end)
        cell:SetScript("OnEnter", showItemTooltip)
        cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
        cells[index] = cell
        return cell
    end

    local function getNoteRow(index)
        if noteRows[index] then return noteRows[index] end
        local row = button(content, "", WIDTH - 50, 0, -(index - 1) * 29, function() end)
        row:SetSize(WIDTH - 50, 27)
        row:SetScript("OnClick", function(self)
            if self.record then selectRecord(self.record.id) end
        end)
        row:SetScript("OnEnter", function(self)
            if not self.record then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(plain(self.record.author), 1, 0.82, 0)
            if self.record.context then GameTooltip:AddLine("For: " .. plain(self.record.context), 1, 1, 1, true) end
            GameTooltip:AddLine(plain(self.record.text), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        noteRows[index] = row
        return row
    end

    local function setShown(control, show)
        if show then control:Show() else control:Hide() end
    end

    local function drawDetails(resetInput)
        local record = currentRecord()
        resetConfirm()
        local notes = mode == "notes"
        local protection = mode == "protected"
        setShown(qtyLabel, record and not notes)
        setShown(editQty, record and not notes)
        setShown(update, record and not notes)
        setShown(remove, record and not notes)
        setShown(action, record and (mode == "requests" or mode == "outgoing"))
        setShown(queueRequest, record and mode == "requests")
        setShown(noteScroll, notes)
        setShown(saveNote, notes)
        setShown(removeNote, notes and record)
        setShown(questNote, protection and record)
        setShown(saveQuestNote, protection and record)
        if notes then
            detail:SetText(record and ("By: " .. plain(record.author) .. (record.context and (" | For: " .. plain(record.context)) or " | All alts"))
                or "Write a note visible to all your characters.")
            if resetInput then
                noteBox:SetText(record and record.text or "")
                noteScroll:SetVerticalScroll(0)
            end
            return
        end
        if not record then
            detail:SetText("Select a saved item to inspect or edit its quantity.")
            return
        end
        if resetInput then
            editQty:SetText(tostring(record.quantity))
            if protection then questNote:SetText(record.note or "") end
        end
        local item = plain(AC.Items.Name(record))
        local message
        if mode == "requests" then
            local summary = E.RequestStatus(record)
            message = item .. "  |  For: " .. plain(record.recipient)
                .. "\nRequested: " .. record.quantity .. "  Fulfilled: " .. record.fulfilled
                .. "\nRemaining: " .. summary.remaining .. "  Queued: " .. summary.queued .. "  Unallocated: " .. summary.missing
        elseif mode == "outgoing" then
            message = item .. "\n" .. plain(record.sender) .. " -> " .. plain(record.recipient)
                .. "\nQueued: " .. record.quantity
                .. (record.upgradeSlot and AC.Gear and (" | " .. plain(AC.Gear.Labels[record.upgradeSlot])) or "")
                .. (E.IsProtected(record.itemID) and " | BLOCKED: protected quest item" or " | Planned, not sent")
        else
            message = item .. " | Protected for: " .. plain(record.recipient)
                .. "\nReserved quantity: " .. record.quantity .. " | All copies blocked from outgoing queues"
        end
        local stock = AC.Inventory.CurrentStock(record.itemID)
        local current = AC.Characters.GetCurrentKey()
        if stock and current then
            local free = math.max(0, stock.unbound - E.Reserved(current, record.itemID))
            if E.IsProtected(record.itemID) then free = 0 end
            message = message .. "\nYour bags: " .. stock.total .. " | Unreserved unbound: " .. free
        else
            message = message .. "\nCurrent bag stock: unknown"
        end
        detail:SetText(message)
    end

    refresh = function(resetInput)
        local current, selected = AC.Characters.GetCurrentKey(), app.GetSelectedKey()
        local _, problem = AC.ExchangeStore.Get()
        filter:SetText(all and "All alts" or "Selected alt")
        if mode == "requests" then
            context:SetText("New requests for: " .. plain(current or "Unknown character") .. "\nShowing: " .. plain(all and "all alts" or (selected or "no selection")))
            instructions:SetText("Drop an item or enter an item ID/link. Hover saved items to see stock.")
        elseif mode == "outgoing" then
            context:SetText("Sender: " .. plain(current or "Unknown character") .. "\nRecipient for new items: " .. plain(selected or "Select an alt"))
            instructions:SetText("Drop from bags or add suggested items. Queues are plans; review before mailing.")
        elseif mode == "protected" then
            context:SetText("Protect for: " .. plain(selected or "Select a character") .. "\nProtection applies across all alts.")
            instructions:SetText("Drop quest items or enter an item ID/link. Explicitly remove when finished.")
        else
            context:SetText("Notes are shared across all your characters.")
            instructions:SetText("Select a note to edit it, or choose New note.")
            noteScope:SetText(noteContext and "Selected alt" or "Global note")
        end
        local notes = mode == "notes"
        setShown(filter, not notes)
        setShown(addLabel, not notes)
        setShown(addQty, not notes)
        local manualEntry = mode == "requests" or mode == "protected"
        setShown(idLabel, manualEntry)
        setShown(itemEntry, manualEntry)
        setShown(addByID, manualEntry)
        setShown(addSuggested, mode == "outgoing")
        if mode == "outgoing" and not problem and current and selected and current ~= selected
            and app.Upgrades and app.Upgrades.GetMode() == "bag" then
            addSuggested:Enable()
        else
            addSuggested:Disable()
        end
        setShown(adventure, notes)
        setShown(noteNew, notes)
        setShown(noteScope, notes and not selectedID)
        for key, tab in pairs(tabs) do
            if key == mode then tab:Disable() else tab:Enable() end
        end
        for _, cell in ipairs(cells) do cell:Hide(); cell.record = nil end
        for _, row in ipairs(noteRows) do row:Hide(); row.record = nil end
        local records
        if mode == "notes" or all then
            records = E.List(mode)
        elseif selected then
            records = E.List(mode, selected)
        else
            records = {}
        end
        visibleRecords = records
        local found = false
        for _, record in ipairs(records) do
            if record.id == selectedID then found = true; break end
        end
        if not found then selectedID = nil end
        if notes then
            for i, record in ipairs(records) do
                local row = getNoteRow(i)
                row.record = record
                local preview = record.text:gsub("[\r\n]+", " ")
                if #preview > 48 then preview = preview:sub(1, 48) .. "..." end
                row:SetText((record.id == selectedID and "> " or "") .. plain(record.author) .. ": " .. plain(preview))
                row:Show()
            end
            content:SetHeight(math.max(158, #records * 29))
        else
            -- Always keep a complete row containing at least one empty slot.
            local rows = math.max(1, math.ceil((#records + 1) / COLS))
            for i = 1, rows * COLS do
                local cell, record = getCell(i), records[i]
                cell.record = record
                if record then
                    cell.icon:SetTexture(AC.Items.Icon(record))
                    cell.icon:Show()
                    cell.count:SetText(tostring(mode == "requests" and E.RequestStatus(record).remaining or record.quantity))
                    cell.mark:SetText(record.id == selectedID and ">" or (E.IsProtected(record.itemID) and "!" or ""))
                else
                    cell.icon:Hide()
                    cell.count:SetText("")
                    cell.mark:SetText("+")
                end
                cell:Show()
            end
            content:SetHeight(math.max(158, rows * (SLOT + 3)))
        end
        if resetInput then scroll:SetVerticalScroll(0) end
        drawDetails(resetInput)
        if problem then status(problem) end
    end

    selectRecord = function(id)
        selectedID = id
        status("")
        refresh(true)
    end

    switchMode = function(key)
        mode, selectedID, noteContext = key, nil, false
        all = key ~= "outgoing"
        addQty:SetText("1")
        itemEntry:SetText("")
        status("")
        refresh(true)
    end

    local function result(record, err, message)
        if not record then status(err or "Unable to save."); return end
        selectedID = E.Get(mode, record.id) and record.id or nil
        refresh(true)
        status(message)
    end

    local function validateAdd()
        local qty = AC.Items.PositiveInteger(addQty:GetText(), 999999)
        if not qty then status("Enter a positive whole quantity."); return end
        local _, problem = AC.ExchangeStore.Get()
        if problem then status(problem); return end
        local current, recipient = AC.Characters.GetCurrentKey(), app.GetSelectedKey()
        if mode == "outgoing" and (not current or not recipient or current == recipient) then
            status("Select a different alt before dropping an outgoing item.")
            return
        elseif mode == "protected" and not recipient then
            status("Select the character who needs this quest item.")
            return
        elseif mode == "requests" and not current then
            status("Current character is not identified.")
            return
        end
        return qty, current, recipient
    end

    local function addRecord(item, qty, current, recipient)
        local record, err
        if mode == "requests" then
            record, err = E.AddRequest(item, qty)
            -- A self-request must be visible even if a different alt was selected.
            if record and recipient ~= current then all = true end
        elseif mode == "outgoing" then
            record, err = E.AddOutgoing(recipient, item, qty)
        else
            record, err = E.AddProtection(recipient, item, qty)
        end
        result(record, err, mode == "protected" and "Quest item protected across all alts." or "Item recorded.")
        return record
    end

    dropItem = function()
        if mode == "notes" then return end
        local qty, current, recipient = validateAdd()
        if not qty then return end
        local item, err = AC.Items.TakeCursor()
        if not item then status(err); return end
        addRecord(item, qty, current, recipient)
    end

    local function addManual()
        if mode ~= "requests" and mode ~= "protected" then return end
        local qty, current, recipient = validateAdd()
        if not qty then return end
        local item = AC.Items.Identity(itemEntry:GetText():match("^%s*(.-)%s*$"))
        if not item then status("Enter a valid item ID or item link."); return end
        if addRecord(item, qty, current, recipient) then itemEntry:SetText("") end
    end
    addByID:SetScript("OnClick", addManual)
    itemEntry:SetScript("OnEnterPressed", function(self)
        addManual()
        self:ClearFocus()
    end)

    addSuggested:SetScript("OnClick", function()
        local recipient, sender = app.GetSelectedKey(), AC.Characters.GetCurrentKey()
        if mode ~= "outgoing" or not recipient or not sender or recipient == sender
            or not app.Upgrades or app.Upgrades.GetMode() ~= "bag" then return end
        local _, _, message, last = AC.Upgrades.QueueSuggested(recipient, app.Upgrades.GetResults())
        GameTooltip:Hide()
        api.ReviewOutgoing(last and last.id, message)
    end)

    update:SetScript("OnClick", function()
        local record = currentRecord()
        if not record then return end
        local saved, err
        if mode == "requests" then saved, err = E.EditRequest(record.id, editQty:GetText())
        elseif mode == "outgoing" then saved, err = E.EditOutgoing(record.id, editQty:GetText())
        else saved, err = E.EditProtection(record.id, editQty:GetText(), questNote:GetText()) end
        result(saved, err, "Quantity updated.")
    end)
    local function removeSelected(control)
        local record = currentRecord()
        if not record or not confirm("remove:" .. record.id, control, "Confirm remove") then return end
        local saved, err = E.Remove(mode, record.id)
        result(saved, err, mode == "protected" and "Protection removed." or "Record removed.")
    end
    remove:SetScript("OnClick", function() removeSelected(remove) end)
    removeNote:SetScript("OnClick", function() removeSelected(removeNote) end)
    action:SetScript("OnClick", function()
        local record = currentRecord()
        if not record then return end
        local qty = AC.Items.PositiveInteger(editQty:GetText(), 999999)
        if not qty then status("Enter the actual completed quantity."); return end
        if not confirm("complete:" .. record.id .. ":" .. qty, action, "Confirm actual transfer") then
            status("Confirm only if actually " .. (mode == "requests" and "received and not counted already." or "sent manually."))
            return
        end
        local saved, err
        if mode == "requests" then saved, err = E.RecordReceived(record.id, qty)
        elseif mode == "outgoing" then saved, err = E.RecordTransfer(record.id, qty) end
        result(saved, err, "Manual completion recorded.")
    end)
    queueRequest:SetScript("OnClick", function()
        local record = currentRecord()
        if not record then return end
        local qty = AC.Items.PositiveInteger(editQty:GetText(), 999999)
        if not qty then status("Enter a positive amount to queue."); return end
        -- Requests are by item ID. Exact variants can instead be dragged directly.
        local saved, err = E.QueueRequest(record.id, qty)
        if not saved then status(err); return end
        refresh(true)
        status("Queued for " .. saved.recipient .. ". No mail sent.")
    end)
    saveNote:SetScript("OnClick", function()
        local record = currentRecord()
        local saved, err
        if record then saved, err = E.EditNote(record.id, noteBox:GetText())
        elseif noteContext and not app.GetSelectedKey() then status("Select an alt for this note."); return
        else saved, err = E.AddNote(noteBox:GetText(), noteContext and app.GetSelectedKey() or nil) end
        result(saved, err, "Shared note saved.")
    end)
    saveQuestNote:SetScript("OnClick", function()
        local record = currentRecord()
        if not record then return end
        local saved, err = E.EditProtection(record.id, editQty:GetText(), questNote:GetText())
        result(saved, err, "Quest details saved.")
    end)

    -- Drawer has its own toggle, attached to the otherwise unused top-left.
    local toggle = button(viewer, "Exchange >", 90, 9, -5, function() api.Toggle() end)
    toggle:SetSize(90, 20)
    frame:SetScript("OnShow", function()
        if app.Training then app.Training.Frame:Hide() end
        anchor()
        toggle:SetText("Exchange <")
        refresh(true)
    end)
    frame:SetScript("OnHide", function()
        resetConfirm()
        noteBox:ClearFocus(); editQty:ClearFocus(); addQty:ClearFocus(); questNote:ClearFocus(); itemEntry:ClearFocus()
        toggle:SetText("Exchange >")
    end)
    frame.CloseButton:SetScript("OnClick", function() frame:Hide() end)
    viewer:HookScript("OnShow", function()
        if frame:IsShown() then anchor(); refresh(true) end
    end)
    viewer:HookScript("OnDragStop", function()
        if frame:IsShown() then anchor() end
    end)
    app.SubscribeSelectionChanged(function()
        if frame:IsShown() and viewer:IsShown() then
            if mode == "notes" then
                refresh(false)
            else
                selectedID, pendingConfirmation = nil, nil
                refresh(true)
            end
        end
    end)
    E.Subscribe(function()
        if frame:IsShown() and viewer:IsShown() then refresh(false) end
    end)
    if not pcall(frame.RegisterEvent, frame, "BAG_UPDATE_DELAYED") then
        pcall(frame.RegisterEvent, frame, "BAG_UPDATE")
    end
    for _, event in ipairs({ "GET_ITEM_INFO_RECEIVED", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do
        pcall(frame.RegisterEvent, frame, event)
    end
    frame:SetScript("OnEvent", function(_, event)
        if not frame:IsShown() or not viewer:IsShown() then return end
        if event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then anchor() end
        refresh(false)
    end)

    function api.Toggle()
        if not viewer:IsShown() then
            app.ToggleViewer()
            frame:Show()
            anchor()
        elseif frame:IsShown() then frame:Hide()
        else frame:Show() end
    end
    -- Reveal the selected alt's outgoing list after an explicit upgrade click.
    -- Does not invoke the mailbox or pick up any physical items.
    function api.ReviewOutgoing(id, message)
        -- A queue click must not silently discard a note currently being edited.
        if frame:IsShown() and mode == "notes" then
            local record = currentRecord()
            if (noteBox:GetText() or "") ~= (record and record.text or "") then
                status((message or "") .. " Save your note, then open Send to alt.")
                return false
            end
        end
        selectedID = id or (mode == "outgoing" and selectedID or nil)
        mode, all, noteContext = "outgoing", false, false
        addQty:SetText("1")
        if not frame:IsShown() then frame:Show() end
        refresh(true)
        status(message)
        return true
    end

    -- Read-only controller helpers useful to tests and future mailbox UI.
    function api.GetMode() return mode end
    function api.GetVisibleRecords() return visibleRecords end
    api.Refresh = refresh
    return api
end
