-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
return function(T)
    local createMock = dofile("tests/WowMock.lua")
    local SELF, ALT = "Example-Realm", "Alternate-Realm"

    local function setup(options)
        local m = createMock(options)
        local e = m.env
        e.SYNDICATOR_DATA = { Characters = {
            [SELF] = { details = { character = "Example", realm = "Realm", className = "ROGUE" } },
            [ALT] = { details = { character = "Alternate", realm = "Realm", className = "MAGE" },
                bags = { { { itemID = 100, itemCount = 2 } } } },
        } }
        m.bags[0] = {
            { itemID = 100, hyperlink = "item:100:1", isBound = false, stackCount = 10 },
            { itemID = 101, hyperlink = "item:101", isBound = false, stackCount = 5 },
        }
        local AC = m:Load()
        return m, AC, e
    end
    local function click(m, parent, caption)
        for _, child in ipairs(parent.children) do
            if child.kind == "Button" and child.text == caption and child:IsShown() then
                child:Fire("OnClick")
                return child
            end
        end
        error("Button not found: " .. caption)
    end
    local function findInput(frame, y)
        for _, child in ipairs(frame.children) do
            if child.kind == "EditBox" and child.point and child.point[3] == y then return child end
        end
        error("Input not found at " .. y)
    end
    local function cells(e)
        local result = {}
        for _, child in ipairs(e.ACExchangeScroll.scrollChild.children) do
            if child.icon and child:IsShown() then result[#result + 1] = child end
        end
        return result
    end
    local function drop(m, e, id, link, useClick)
        for _, cell in ipairs(cells(e)) do
            if not cell.record then
                m.cursor = { "item", id, link }
                cell:Fire(useClick and "OnClick" or "OnReceiveDrag")
                return
            end
        end
        error("No empty slot")
    end
    local function contains(lines, needle)
        for _, line in ipairs(lines) do
            if line:find(needle, 1, true) then return true end
        end
        return false
    end
    local function countWarning(lines)
        local count = 0
        for _, line in ipairs(lines) do
            if line == "Protected Quest Item" then count = count + 1 end
        end
        return count
    end

    T.test("Exchange UI: starts collapsed; /ac exchange opens and closes drawer", function()
        local m, AC, e = setup()
        T.equal(e.ACFrame:IsShown(), false)
        T.equal(e.ACExchangeFrame:IsShown(), false)
        e.SlashCmdList.AC(" exchange ")
        T.equal(e.ACFrame:IsShown(), true)
        T.equal(e.ACExchangeFrame:IsShown(), true)
        T.equal(e.ACExchangeFrame.parent, e.ACFrame)
        T.equal(AC.App.Exchange.GetMode(), "requests")
        T.equal(AC.App.Exchange.Side, "RIGHT")
        T.equal(#cells(e), 8)
        e.SlashCmdList.AC("exchange")
        T.equal(e.ACExchangeFrame:IsShown(), false)
        T.equal(e.ACFrame:IsShown(), true)
        click(m, e.ACFrame, "Exchange >")
        T.equal(e.ACExchangeFrame:IsShown(), true)
        e.ACExchangeFrame.CloseButton:Fire("OnClick")
        T.equal(e.ACExchangeFrame:IsShown(), false)
    end)

    T.test("Exchange UI: drawer chooses left/right based on available screen and dragging", function()
        local _, AC, e = setup()
        local choose = AC.ExchangePanel.ChooseSide
        T.equal(choose(500, 990, 1920, 420), "RIGHT")
        T.equal(choose(1100, 1590, 1920, 420), "LEFT")
        T.equal(choose(300, 790, 1000, 420), "LEFT")
        T.equal(choose(100, 590, 900, 420), "RIGHT")
        T.equal(choose(nil, nil, 900, 420), "RIGHT")
        AC.App.Exchange.Toggle()
        e.ACFrame:Fire("OnDragStart")
        e.ACFrame.left, e.ACFrame.right = 1200, 1690
        e.ACFrame:Fire("OnDragStop")
        T.equal(AC.App.Exchange.Side, "LEFT")
        T.equal(e.ACExchangeFrame.point[1], "TOPRIGHT")
        e.ACFrame:Fire("OnDragStart")
        e.ACFrame.left, e.ACFrame.right = 10, 500
        e.ACFrame:Fire("OnDragStop")
        T.equal(AC.App.Exchange.Side, "RIGHT")
    end)

    T.test("Exchange UI: drag self request even while selected alt differs", function()
        local m, AC, e = setup()
        AC.App.Exchange.Toggle(); m:Dropdown()[1].func()
        T.equal(AC.App.GetSelectedKey(), ALT)
        findInput(e.ACExchangeFrame, -88):SetText("3")
        drop(m, e, 100, "item:100:1")
        local records = AC.Exchange.List("requests")
        T.equal(#records, 1)
        T.equal(records[1].recipient, SELF)
        T.equal(records[1].quantity, 3)
        T.equal(m.clearedCursor, 1)
        T.equal(m.bags[0][1].stackCount, 10)
        T.equal(cells(e)[1].record, records[1])
        T.equal(cells(e)[1].count.text, "3")
        cells(e)[1]:Fire("OnEnter")
        T.equal(e.GameTooltip.link, "item:100:1")
        T.equal(contains(e.GameTooltip.lines, "Saved bags: 2"), true)
        T.equal(contains(e.GameTooltip.lines, "Live bags: 10"), true)
        cells(e)[1]:Fire("OnLeave")
        T.equal(e.GameTooltip:IsShown(), false)
    end)

    T.test("Exchange UI: full row adds another row of empty slots", function()
        local m, AC, e = setup()
        AC.App.Exchange.Toggle()
        for id = 1, 8 do drop(m, e, 200 + id, "item:" .. (200 + id)) end
        T.equal(#AC.Exchange.List("requests"), 8)
        T.equal(#cells(e), 16)
        T.equal(cells(e)[9].record, nil)
        T.equal(cells(e)[16].record, nil)
        for id = 9, 28 do drop(m, e, 200 + id, "item:" .. (200 + id)) end
        T.equal(#cells(e), 32)
        T.equal(e.ACExchangeScroll.scrollChild.height, 180)
    end)

    T.test("Exchange UI: outgoing requires a selected different alt", function()
        local m, AC, e = setup()
        AC.App.Exchange.Toggle()
        click(m, e.ACExchangeFrame, "Send to alt")
        drop(m, e, 100, "item:100:1")
        T.equal(#AC.Exchange.List("outgoing"), 0)
        T.equal(m.clearedCursor, nil)
        T.equal(m.cursor[1], "item")
        m:Dropdown()[1].func()
        findInput(e.ACExchangeFrame, -88):SetText("4")
        drop(m, e, 100, "item:100:1", true)
        local q = AC.Exchange.List("outgoing")[1]
        T.equal(q.sender, SELF)
        T.equal(q.recipient, ALT)
        T.equal(q.quantity, 4)
        T.equal(m.clearedCursor, 1)
        T.equal(AC.App.Exchange.GetVisibleRecords()[1], q)
        m:Dropdown()[2].func()
        T.equal(#AC.App.Exchange.GetVisibleRecords(), 0)
        click(m, e.ACExchangeFrame, "Selected alt")
        T.equal(#AC.App.Exchange.GetVisibleRecords(), 1)
        T.equal(m.bags[0][1].stackCount, 10)
    end)

    T.test("Exchange UI: quantity edit and explicit two-click removal", function()
        local m, AC, e = setup()
        AC.App.Exchange.Toggle()
        drop(m, e, 100, "item:100")
        local r = AC.Exchange.List("requests")[1]
        findInput(e.ACExchangeFrame, -373):SetText("4")
        click(m, e.ACExchangeFrame, "Update")
        T.equal(r.quantity, 4)
        click(m, e.ACExchangeFrame, "Remove")
        T.equal(#AC.Exchange.List("requests"), 1)
        click(m, e.ACExchangeFrame, "Confirm remove")
        T.equal(#AC.Exchange.List("requests"), 0)
        T.equal(#cells(e), 8)
    end)

    T.test("Exchange UI: sending completion records only explicit confirmation", function()
        local m, AC, e = setup()
        AC.App.Exchange.Toggle(); m:Dropdown()[1].func()
        click(m, e.ACExchangeFrame, "Send to alt")
        findInput(e.ACExchangeFrame, -88):SetText("4")
        drop(m, e, 100, "item:100:1")
        local q = AC.Exchange.List("outgoing")[1]
        findInput(e.ACExchangeFrame, -373):SetText("2")
        click(m, e.ACExchangeFrame, "Record sent")
        T.equal(q.quantity, 4)
        click(m, e.ACExchangeFrame, "Confirm actual transfer")
        T.equal(q.quantity, 2)
        T.equal(m.bags[0][1].stackCount, 10)
    end)

    T.test("Exchange UI: invalid item drop and quantity do not clear cursor", function()
        local m, AC, e = setup()
        AC.App.Exchange.Toggle()
        findInput(e.ACExchangeFrame, -88):SetText("0")
        drop(m, e, 100, "item:100:1")
        T.equal(m.cursor[1], "item")
        T.equal(m.clearedCursor, nil)
        findInput(e.ACExchangeFrame, -88):SetText("1")
        m.cursor = { "spell", 100 }
        cells(e)[1]:Fire("OnReceiveDrag")
        T.equal(m.cursor[1], "spell")
        T.equal(#AC.Exchange.List("requests"), 0)
    end)

    T.test("Batch 7d: Exchange note can be clicked, typed into and saved explicitly", function()
        local m, AC, e = setup()
        AC.App.Exchange.Toggle(); click(m, e.ACExchangeFrame, "Notes")
        local scroll = e.ACExchangeNoteScroll
        local input = scroll.scrollChild
        local hint = assert(m:FindText(scroll, "Click here to type a note"))
        T.equal(input:IsMouseEnabled(), true)
        T.equal(hint:IsShown(), true)
        T.equal(input:HasFocus(), false)
        T.equal(m:ClickInput(input), true)
        T.equal(input:HasFocus(), true)
        T.equal(hint:IsShown(), false)
        T.equal(m:TypeText("Craft hood\nCollect linen"), true)
        T.equal(#AC.Exchange.List("notes"), 0)
        click(m, e.ACExchangeFrame, "Save note")
        T.equal(AC.Exchange.List("notes")[1].text, "Craft hood\nCollect linen")
        T.equal(input:HasFocus(), false)
        T.equal(e.ACFrame.moving, nil)
    end)
    T.test("Batch 7d: Exchange New note focuses editor; close/reopen keeps unsaved text", function()
        local m, AC, e = setup()
        local app, frame = AC.App, e.ACExchangeFrame
        app.Exchange.Toggle(); click(m, frame, "Notes"); click(m, frame, "New note")
        local input = e.ACExchangeNoteScroll.scrollChild
        T.equal(input:HasFocus(), true)
        T.equal(m:TypeText("Draft not saved"), true)
        app.Exchange.Toggle()
        T.equal(input:HasFocus(), false)
        T.equal(m:TypeText("not accepted"), false)
        app.Exchange.Toggle()
        T.equal(input:GetText(), "Draft not saved")
        T.equal(input:HasFocus(), false)
        T.equal(#AC.Exchange.List("notes"), 0)
        click(m, frame, "Save note")
        T.equal(AC.Exchange.List("notes")[1].text, "Draft not saved")
        click(m, frame, "New note")
        T.equal(input:HasFocus(), true)
        click(m, frame, "Send to alt")
        T.equal(input:HasFocus(), false)
    end)
    T.test("Batch 7d: Exchange note editor follows multiline caret and releases on Escape", function()
        local m, AC, e = setup()
        AC.App.Exchange.Toggle(); click(m, e.ACExchangeFrame, "Notes")
        local scroll = e.ACExchangeNoteScroll
        local input = scroll.scrollChild
        T.equal(m:ClickInput(scroll), true)
        T.equal(input:HasFocus(), true)
        T.equal(m:TypeText(string.rep("one line\n", 20)), true)
        T.equal(scroll:GetVerticalScrollRange() > 0, true)
        input:Fire("OnCursorChanged", 0, -200, 1, 16)
        T.equal(scroll:GetVerticalScroll() > 0, true)
        input:Fire("OnCursorChanged", 0, 0, 1, 16)
        T.equal(scroll:GetVerticalScroll(), 0)
        input:Fire("OnEscapePressed")
        T.equal(input:HasFocus(), false)
        T.equal(#AC.Exchange.List("notes"), 0)
    end)
    T.test("Batch 7d: hiding the main viewer releases note focus without saving", function()
        local m, AC, e = setup()
        local app = AC.App
        app.Exchange.Toggle(); click(m, e.ACExchangeFrame, "Notes"); click(m, e.ACExchangeFrame, "New note")
        local input = e.ACExchangeNoteScroll.scrollChild
        T.equal(m:TypeText("Session draft"), true)
        app.ToggleViewer()
        T.equal(input:HasFocus(), false)
        T.equal(m:TypeText("not typed"), false)
        app.ToggleViewer()
        T.equal(input:GetText(), "Session draft")
        T.equal(input:HasFocus(), false)
        T.equal(#AC.Exchange.List("notes"), 0)
    end)
    T.test("Batch 7d: shared editors sync clean text but protect a conflicting Exchange draft", function()
        local m, AC, e = setup()
        local note = assert(AC.Exchange.AddNote("Original note"))
        AC.App.Exchange.Toggle(); click(m, e.ACExchangeFrame, "Notes")
        assert(m:FindText(e.ACExchangeFrame, "Example-Realm: Original note")):Fire("OnClick")
        AC.App.Notes.Open(note.id)
        local small = e.ACExchangeNoteScroll.scrollChild
        local large = e.ACAdventureNotesScroll.scrollChild
        T.equal(small:GetText(), "Original note")
        T.equal(large:GetText(), "Original note")
        -- Clean Exchange follows a save in Adventure Notes.
        T.equal(m:ClickInput(large), true)
        T.equal(m:TypeText(" updated"), true)
        click(m, e.ACAdventureNotesFrame, "Save note")
        T.equal(note.text, "Original note updated")
        T.equal(small:GetText(), note.text)
        -- Start a dirty draft, then save a different edit in the other pane.
        T.equal(m:ClickInput(small), true)
        T.equal(m:TypeText(" draft"), true)
        T.equal(m:ClickInput(large), true)
        T.equal(m:TypeText(" again"), true)
        click(m, e.ACAdventureNotesFrame, "Save note")
        T.equal(note.text, "Original note updated again")
        T.equal(small:GetText(), "Original note updated draft")
        click(m, e.ACExchangeFrame, "Save note")
        T.equal(note.text, "Original note updated again")
        T.equal(small:GetText(), "Original note updated draft")
        assert(m:FindText(e.ACExchangeFrame, "> Example-Realm: Original note updated again")):Fire("OnClick")
        T.equal(small:GetText(), note.text)
    end)
    T.test("Exchange UI: notes create, edit, maintain draft during alt selection, remove", function()
        local m, AC, e = setup()
        AC.App.Exchange.Toggle(); click(m, e.ACExchangeFrame, "Notes")
        local input = e.ACExchangeNoteScroll.scrollChild
        input:SetText("Remember the crafted hood")
        m:Dropdown()[1].func()
        T.equal(input:GetText(), "Remember the crafted hood")
        click(m, e.ACExchangeFrame, "Global note")
        click(m, e.ACExchangeFrame, "Save note")
        local note = AC.Exchange.List("notes")[1]
        T.equal(note.author, SELF)
        T.equal(note.context, ALT)
        T.equal(note.text, "Remember the crafted hood")
        input:SetText("Remember the sword too")
        click(m, e.ACExchangeFrame, "Save note")
        T.equal(note.text, "Remember the sword too")
        click(m, e.ACExchangeFrame, "New note")
        input:SetText("Shared note")
        click(m, e.ACExchangeFrame, "Save note")
        T.equal(#AC.Exchange.List("notes"), 2)
        click(m, e.ACExchangeFrame, "Remove")
        T.equal(#AC.Exchange.List("notes"), 2)
        click(m, e.ACExchangeFrame, "Confirm remove")
        T.equal(#AC.Exchange.List("notes"), 1)
    end)

    T.test("Exchange UI: protected quest slot and deliberate removal", function()
        local m, AC, e = setup()
        AC.App.Exchange.Toggle(); m:Dropdown()[1].func()
        click(m, e.ACExchangeFrame, "Quest items")
        drop(m, e, 100, "item:100:1")
        local p = AC.Exchange.List("protected")[1]
        T.equal(p.recipient, ALT)
        T.equal(AC.Exchange.IsProtected(100), true)
        findInput(e.ACExchangeFrame, -407):SetText("Hand-in quest")
        click(m, e.ACExchangeFrame, "Save quest note")
        T.equal(p.note, "Hand-in quest")
        click(m, e.ACExchangeFrame, "Remove")
        T.equal(AC.Exchange.IsProtected(100), true)
        click(m, e.ACExchangeFrame, "Confirm remove")
        T.equal(AC.Exchange.IsProtected(100), false)
    end)

    T.test("Exchange UI: selection change cancels pending removal", function()
        local m, AC, e = setup()
        AC.App.Exchange.Toggle()
        drop(m, e, 100, "item:100")
        click(m, e.ACExchangeFrame, "Remove")
        m:Dropdown()[1].func()
        T.equal(#AC.Exchange.List("requests"), 1)
        T.equal(cells(e)[1].record ~= nil, true)
        cells(e)[1]:Fire("OnClick")
        click(m, e.ACExchangeFrame, "Remove")
        T.equal(#AC.Exchange.List("requests"), 1)
    end)

    T.test("Protected tooltip: modern item callbacks, no duplicated warning", function()
        local m, AC, e = setup({ modernTooltip = true })
        assert(AC.Exchange.AddProtection(SELF, 100, 1))
        e.GameTooltip:SetHyperlink("item:100:1")
        T.equal(countWarning(e.GameTooltip.lines), 1)
        m.itemTooltipCallback(e.GameTooltip, { id = 100 })
        T.equal(countWarning(e.GameTooltip.lines), 1)
        e.GameTooltip:SetHyperlink("item:101")
        T.equal(countWarning(e.GameTooltip.lines), 0)
        e.GameTooltip:SetHyperlink("item:100:2")
        T.equal(countWarning(e.GameTooltip.lines), 1)
        local p = AC.Exchange.List("protected")[1]
        AC.Exchange.Remove("protected", p.id)
        e.GameTooltip:SetHyperlink("item:100")
        T.equal(countWarning(e.GameTooltip.lines), 0)
    end)

    T.test("Protected tooltip: legacy fallback and unprotected tooltip not forced visible", function()
        local _, AC, e = setup()
        e.GameTooltip:Hide()
        e.GameTooltip:SetHyperlink("item:101")
        T.equal(e.GameTooltip:IsShown(), false)
        assert(AC.Exchange.AddProtection(SELF, 100, 1))
        e.GameTooltip:SetHyperlink("item:100")
        T.equal(countWarning(e.GameTooltip.lines), 1)
        e.GameTooltip:Fire("OnTooltipSetItem")
        T.equal(countWarning(e.GameTooltip.lines), 1)
        e.GameTooltip:SetHyperlink("item:101")
        T.equal(countWarning(e.GameTooltip.lines), 0)
    end)

    T.test("DataBroker: shared notes and pending exchange summary on existing launcher", function()
        local m, AC = setup()
        assert(AC.Exchange.AddRequest(100, 2))
        assert(AC.Exchange.AddOutgoing(ALT, 101, 1))
        assert(AC.Exchange.AddNote("Remember linen"))
        assert(AC.Exchange.AddProtection(SELF, 101, 1))
        local data = AC.DataBroker.GetObject()
        local lines = {}
        data.OnTooltipShow({ AddLine = function(_, line) lines[#lines + 1] = line end })
        T.equal(m.ldb.registrations, 1)
        T.equal(contains(lines, "Open requests: 1 | Your outgoing: 1"), true)
        T.equal(contains(lines, "Shared notes: 1 | Protected: 1"), true)
        T.equal(contains(lines, "Blocked outgoing queues: 1"), true)
        T.equal(contains(lines, "Remember linen"), true)
        T.equal(contains(lines, "Need: Item 100 x2"), true)
        T.equal(contains(lines, "Send: Item 101 x1"), true)
    end)
    T.test("Exchange UI: request missing item by ID without holding a bag item", function()
        local m, AC, e = setup()
        AC.App.Exchange.Toggle()
        local idInput, qtyInput
        for _, child in ipairs(e.ACExchangeFrame.children) do
            if child.kind == "EditBox" and child.point and child.point[4] == nil and child.point[3] == -88 then
                if child.numeric then qtyInput = child else idInput = child end
            end
        end
        assert(idInput); assert(qtyInput)
        qtyInput:SetText("4")
        idInput:SetText("999")
        click(m, e.ACExchangeFrame, "Add")
        local request = AC.Exchange.List("requests")[1]
        T.equal(request.itemID, 999)
        T.equal(request.quantity, 4)
        T.equal(request.recipient, SELF)
        T.equal(idInput:GetText(), "")
        T.equal(m.clearedCursor, nil)
        idInput:SetText("spell:999")
        click(m, e.ACExchangeFrame, "Add")
        T.equal(#AC.Exchange.List("requests"), 1)
    end)

end
