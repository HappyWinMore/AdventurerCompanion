-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local _, AC = ...
AC.MailPanel = {}
local E, P, D, C = AC.Exchange, AC.MailPlan, AC.MailDispatch, AC.MailClient
local WIDTH, HEIGHT, PAGE = 460, 450, 6

local function label(parent, x, y, w, h)
    local f = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f:SetPoint("TOPLEFT", x, y)
    f:SetWidth(w)
    f:SetHeight(h)
    f:SetJustifyH("LEFT")
    f:SetJustifyV("TOP")
    f:SetWordWrap(true)
    return f
end
local function button(parent, title, x, y, w, action)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, 24)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(title)
    b:SetScript("OnClick", action)
    return b
end
local function plain(s) return (tostring(s or ""):gsub("|", "||")) end
local function allow(b, yes) if yes then b:Enable() else b:Disable() end end

function AC.MailPanel.Create()
    local frame = CreateFrame("Frame", "ACMailDispatchFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetPoint("CENTER")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    frame:Hide()
    tinsert(UISpecialFrames, "ACMailDispatchFrame")
    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOP", 0, -7)
    title:SetText("Character Mail")
    local subtitle = label(frame, 15, -62, 430, 29)
    local status = label(frame, 15, -385, 430, 62)
    status:SetTextColor(1, 0.82, 0)
    local header = label(frame, 15, -121, 430, 24)
    local mode, selected, page = "outgoing", nil, 1
    local preview, confirmation, refresh, recipients = nil, nil, nil, {}
    local rows, rowData = {}, {}
    local api = { Frame = frame, Title = title }

    local function message(s) status:SetText(plain(s)) end
    local function switch(nextMode)
        mode, page, confirmation = nextMode, 1, nil
        refresh()
    end
    button(frame, "Outgoing", 15, -30, 100, function() switch("outgoing") end)
    button(frame, "Alt requests", 120, -30, 110, function() switch("requests") end)
    button(frame, "Pending", 235, -30, 90, function() switch("pending") end)
    button(frame, "Refresh", 330, -30, 115, function() confirmation = nil; refresh() end)
    local previous = button(frame, "Prev alt", 15, -94, 90, function()
        for i, key in ipairs(recipients) do if key == selected then selected = recipients[i-1] or selected; break end end
        page, confirmation = 1, nil; refresh()
    end)
    local nextAlt = button(frame, "Next alt", 355, -94, 90, function()
        for i, key in ipairs(recipients) do if key == selected then selected = recipients[i+1] or selected; break end end
        page, confirmation = 1, nil; refresh()
    end)
    local openSend = button(frame, "Open Send Mail", 110, -94, 240, function()
        local restriction = C.AccountRestriction()
        if restriction then message(restriction); return end
        local mail, tab = _G.MailFrame, _G.MailFrameTab2
        if not mail or not mail:IsShown() then message("Visit a mailbox first."); return end
        if tab and tab.Click then tab:Click(); refresh()
        else message("Click the native Send Mail tab yourself, then Refresh.") end
    end)
    for i = 1, PAGE do
        local y = -146 - (i - 1) * 29
        local text = label(frame, 15, y, 335, 28)
        local action = button(frame, "Queue", 355, y, 90, function()
            local row = rowData[i]
            if not row or mode ~= "requests" or D.Pending() then return end
            -- Recheck live eligibility/available stock before reserving.
            for _, live in ipairs(P.Requests()) do
                if live.record.id == row.record.id and live.quantity >= row.quantity and row.quantity > 0 then
                    local ok, err = E.QueueRequest(row.record.id, row.quantity)
                    refresh(); message(ok and "Added to outgoing queue." or err)
                    return
                end
            end
            refresh(); message("Stock or demand changed; review again.")
        end)
        rows[i] = { text = text, action = action }
    end
    local back = button(frame, "< Page", 15, -326, 90, function() page = math.max(1, page - 1); refresh() end)
    local forward = button(frame, "Page >", 110, -326, 90, function() page = page + 1; refresh() end)
    local pageText = label(frame, 220, -333, 225, 22)
    local prepare = button(frame, "Prepare draft", 15, -355, 145, function()
        if mode ~= "outgoing" then return end
        local ok, err = D.Prepare(preview)
        if D.Pending() then mode, page = "pending", 1 end
        refresh(); message(err or (ok and "Review native draft." or "Preparation unavailable."))
    end)
    local confirm = button(frame, "Confirm sent", 165, -355, 135, function()
        if mode ~= "pending" or not D.Pending() then return end
        if confirmation ~= "sent" then
            confirmation = "sent"
            message("Click Confirm sent again ONLY if exactly the verified items listed were actually sent to this recipient.")
            return
        end
        confirmation = nil
        local ok, err = D.Resolve(true)
        if ok then mode, page = "outgoing", 1 end
        refresh(); message(err)
    end)
    local release = button(frame, "Release journal", 305, -355, 140, function()
        if mode ~= "pending" or not D.Pending() then return end
        if confirmation ~= "release" then
            confirmation = "release"
            message("Click Release journal again after checking the draft and cursor. Queue stays unchanged; manually record any items actually sent.")
            return
        end
        confirmation = nil
        local ok, err = D.Resolve(false)
        if ok then mode, page = "outgoing", 1 end
        refresh(); message(err)
    end)

    refresh = function()
        local pending = D.Pending()
        local journal, problem = AC.MailStore.Get()
        local data, lines = {}, {}
        recipients = {}
        local sender = AC.Characters.GetCurrentKey()
        for _, r in ipairs(sender and E.List("outgoing", nil, sender) or {}) do
            if not data[r.recipient] then recipients[#recipients+1] = r.recipient; data[r.recipient] = true end
        end
        table.sort(recipients)
        if not selected or not data[selected] then selected = recipients[1] end
        allow(previous, mode == "outgoing" and selected ~= recipients[1])
        allow(nextAlt, mode == "outgoing" and selected ~= recipients[#recipients])
        preview = nil
        local prepareReady = false
        local restriction = C.AccountRestriction()
        local mail = _G.MailFrame
        allow(openSend, not restriction and mail and mail:IsShown() and not (_G.SendMailFrame and _G.SendMailFrame:IsShown()))
        status:SetText("")
        if mode == "pending" then
            subtitle:SetText(pending and ("To: " .. plain(pending.address) .. " | " .. plain(pending.state)) or "No pending mail.")
            header:SetText("Verified / planned quantities (not delivery confirmation)")
            if pending then
                for _, part in ipairs(pending.parts) do
                    lines[#lines+1] = { text = plain(AC.Items.Name(part)) .. "  "
                        .. (part.verified and part.quantity or 0) .. " / " .. part.quantity,
                        link = part.itemLink }
                end
                message("After sending yourself, confirm only the verified amounts. Unverified items stay queued.")
            end
        elseif mode == "requests" then
            subtitle:SetText("Requests from other characters")
            header:SetText("Item / recipient / available to queue")
            for _, row in ipairs(P.Requests()) do
                row.text = plain(AC.Items.Name(row.record)) .. "  [" .. row.quantity .. "/" .. row.missing .. "]\n" .. plain(row.record.recipient)
                lines[#lines+1] = row
            end
            message("Queue available unreserved items; no mail is sent.")
        else
            subtitle:SetText(selected and "To: " .. plain(selected) or "No outgoing shipments.")
            header:SetText("Item / this draft / queued")
            if selected then
                preview = D.Preview(selected)
                for _, row in ipairs(preview.rows) do
                    row.text = plain(AC.Items.Name(row.record)) .. "  " .. row.quantity .. "/" .. row.record.quantity
                        .. (row.reason and "  " .. row.reason or "")
                    lines[#lines+1] = row
                end
                local draft, why = C.Read()
                local ready, blocked = C.Ready()
                local reason = preview.reason or (pending and "Resolve pending dispatch first.")
                    or (not draft and why) or (not C.Empty(draft) and "Existing native draft preserved.")
                    or (not ready and blocked) or (draft and draft.price > draft.funds and "Insufficient postage.")
                prepareReady = not reason and #preview.attachments > 0
                message(reason or (#preview.attachments == 0 and "No verified eligible items in carried bags. Check bindings, protection and reservations."
                    or ("Preview: " .. #preview.attachments .. " attachment(s). Final postage shown by native mail.")))
            else
                message(restriction or "Nothing queued for this sender. Use Alt requests to queue items, or add outgoing items in Character Exchange.")
            end
        end
        if not journal then message(problem) end
        local pages = math.max(1, math.ceil(#lines / PAGE))
        page = math.min(page, pages)
        pageText:SetText("Page " .. page .. "/" .. pages)
        allow(back, page > 1); allow(forward, page < pages)
        rowData = {}
        for i, item in ipairs(rows) do
            local row = lines[(page-1)*PAGE+i]
            rowData[i] = row
            item.text:SetText(row and row.text or "")
            if row and mode == "requests" then item.action:Show(); allow(item.action, journal and not pending and row.quantity > 0)
            else item.action:Hide() end
        end
        allow(prepare, journal and not pending and preview and preview.address and prepareReady)
        allow(confirm, mode == "pending" and pending ~= nil)
        allow(release, mode == "pending" and pending ~= nil)
    end

    function api.Open(recipient)
        local sender=AC.Characters.GetCurrentKey()
        local queued=sender and #E.List("outgoing",nil,sender)>0
        if recipient then selected=recipient end
        mode, page, confirmation = D.Pending() and "pending" or (not queued and #P.Requests()>0 and "requests" or "outgoing"), 1, nil
        AC.Windows.ShowStandalone(frame); refresh()
    end
    function api.Toggle()
        if frame:IsShown() then frame:Hide(); return end
        api.Open()
    end
    api.Refresh = refresh
    E.Subscribe(function() if frame:IsShown() and not D.Busy() then confirmation = nil; refresh() end end)
    local events = CreateFrame("Frame")
    for _, event in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "MAIL_SEND_SUCCESS", "MAIL_FAILED", "MAIL_SEND_INFO_UPDATE", "BAG_UPDATE_DELAYED", "PLAYER_LOGOUT" }) do
        pcall(events.RegisterEvent, events, event)
    end
    events:SetScript("OnEvent", function(_, event)
        D.Event(event)
        if D.Busy() then return end
        if event == "MAIL_SHOW" then
            local sender = AC.Characters.GetCurrentKey()
            if sender and (D.Pending() or #E.List("outgoing", nil, sender) > 0 or #P.Requests() > 0) then
                local mail = _G.MailFrame
                if mail then
                    frame:ClearAllPoints()
                    local scale = mail:GetEffectiveScale() / UIParent:GetEffectiveScale()
                    local left, right = mail:GetLeft(), mail:GetRight()
                    local side = AC.ExchangePanel.ChooseSide(left and left*scale, right and right*scale, UIParent:GetWidth(), WIDTH)
                    if side == "LEFT" then frame:SetPoint("TOPRIGHT", mail, "TOPLEFT", -4, 0)
                    else frame:SetPoint("TOPLEFT", mail, "TOPRIGHT", 4, 0) end
                end
                mode = D.Pending() and "pending" or (#E.List("outgoing", nil, sender) > 0 and "outgoing" or "requests")
                page, confirmation = 1, nil
                AC.Windows.ShowStandalone(frame)
            end
        elseif event == "MAIL_CLOSED" then
            frame:Hide()
        elseif event == "MAIL_SEND_SUCCESS" or event == "MAIL_FAILED" then
            if D.Pending() then mode, page = "pending", 1 end
        end
        if frame:IsShown() and event ~= "PLAYER_LOGOUT" then confirmation = nil; refresh() end
    end)
    return api
end
