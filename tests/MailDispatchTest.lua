-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
return function(T)
    local createMock = dofile("tests/WowMock.lua")
    local SELF, ALT, THIRD = "Example-Realm", "Alternate-Realm", "Third-Realm"
    local function item(id, count, variant, bound, locked)
        return { itemID = id, hyperlink = "item:" .. id .. ":" .. (variant or 1),
            stackCount = count, isBound = bound == true, isLocked = locked == true }
    end
    local function setup(custom)
        local m = createMock()
        local e = m.env
        local chars = {}
        for k, name in pairs({ [SELF] = "Example", [ALT] = "Alternate", [THIRD] = "Third" }) do
            chars[k] = { details = { character = name, realm = "Realm" } }
        end
        e.SYNDICATOR_DATA = { Characters = chars }
        e.AC_DATA = { [ALT] = { faction = "Horde", selfFound = false },
            [THIRD] = { faction = "Horde", selfFound = false } }
        e.UnitFactionGroup = function() return "Horde" end
        e.C_PlayerInfo = { IsSelfFoundActive = function() return false end }
        e.GetItemInfo = function() return "Item", nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,2 end
        e.MailFrame = e.CreateFrame("Frame", "MailFrame", e.UIParent)
        e.SendMailFrame = e.CreateFrame("Frame", "SendMailFrame", e.MailFrame)
        for _, name in ipairs({ "SendMailNameEditBox", "SendMailSubjectEditBox", "SendMailBodyEditBox" }) do
            e.CreateFrame("EditBox", name, e.SendMailFrame):SetText("")
        end
        m.attached, m.moves, m.sends, m.funds, m.money, m.cod = {}, 0, 0, 1000, 0, 0
        e.ATTACHMENTS_MAX_SEND = 12
        e.GetMoney = function() return m.funds end
        e.GetSendMailMoney = function() return m.money end
        e.GetSendMailCOD = function() return m.cod end
        e.GetSendMailPrice = function() return 30 end
        e.GetSendMailItem = function(i)
            local a = m.attached[i]
            if a then return "Item", a.itemID, 1000, a.stackCount, 1 end
        end
        e.GetSendMailItemLink = function(i) return m.attached[i] and m.attached[i].hyperlink end
        e.C_Mail = { IsCommandPending = function() return false end }
        e.SendMail = function() m.sends = m.sends + 1; error("Addon must never send mail") end
        m.bags[0] = { item(100, 10), item(101, 1), item(100, 5, 2) }
        e.C_Container.GetContainerNumSlots = function(bag) return bag == 0 and 10 or 0 end
        local function take(bag, slot, quantity)
            assert(not m.cursor)
            local original = assert(m.bags[bag][slot])
            local copy = {}
            for k,v in pairs(original) do copy[k] = v end
            copy.stackCount = quantity or original.stackCount
            original.stackCount = original.stackCount - copy.stackCount
            if original.stackCount == 0 then m.bags[bag][slot] = nil end
            m.cursor, m.held = { "item", copy.itemID, copy.hyperlink }, copy
            m.moves = m.moves + 1
        end
        e.C_Container.PickupContainerItem = function(bag, slot) take(bag, slot) end
        e.C_Container.SplitContainerItem = take
        e.ClickSendMailItemButton = function(i)
            assert(not m.attached[i] and m.held)
            m.attached[i], m.held, m.cursor = m.held, nil, nil
            m:Event("MAIL_SEND_INFO_UPDATE")
        end
        function m:ClearDraft()
            self.attached = {}
            e.SendMailNameEditBox:SetText(""); e.SendMailSubjectEditBox:SetText(""); e.SendMailBodyEditBox:SetText("")
            self:Event("MAIL_SEND_INFO_UPDATE")
        end
        if custom then custom(m,e,chars) end
        local AC = m:Load()
        return m, e, AC, AC.Exchange, AC.MailDispatch
    end
    local function queue(E, id, qty, recipient)
        return assert(E.AddOutgoing(recipient or ALT, id or 100, qty or 3))
    end
    local function prepare(D) return D.Prepare(D.Preview(ALT)) end

    T.test("Mail: journal initializes on own ADDON_LOADED", function()
        local m = createMock()
        local AC = m:Load(true)
        T.equal(m.env.AC_MAIL_DISPATCH, nil)
        m:Event("ADDON_LOADED", "Other")
        T.equal(AC.MailStore.Get(), nil)
        m:Event("ADDON_LOADED", "AdventurerCompanion")
        T.equal(m.env.AC_MAIL_DISPATCH.version, 1)
    end)
    T.test("Mail: opening mailbox only displays relevant queues, no native changes", function()
        local m,e,AC,E = setup()
        m:Event("MAIL_SHOW")
        T.equal(AC.App.Mail.Frame:IsShown(), false)
        queue(E); m:Event("MAIL_SHOW")
        T.equal(AC.App.Mail.Frame:IsShown(), true)
        T.equal(e.SendMailNameEditBox:GetText(), "")
        T.equal(m.moves, 0); T.equal(m.sends, 0)
        m:Event("MAIL_CLOSED")
        T.equal(AC.App.Mail.Frame:IsShown(), false)
    end)
    T.test("Batch 7c: mailbox preparation brings a visible mail review forward safely", function()
        local m,e,AC,E = setup()
        AC.App.Mail.Toggle()
        local frame = AC.App.Mail.Frame
        local raised = frame.raises
        AC.App.Notes.Open()
        frame:SetFrameStrata("DIALOG")
        queue(E)
        m:Event("MAIL_SHOW")
        T.equal(frame:IsShown(), true)
        T.equal(frame:GetFrameStrata(), "FULLSCREEN")
        T.equal(frame.raises, raised + 1)
        T.equal(AC.App.Notes.Frame:IsShown(), true)
        T.equal(e.SendMailNameEditBox:GetText(), "")
        T.equal(m.moves, 0)
        T.equal(m.sends, 0)
        m:Event("MAIL_CLOSED")
        T.equal(frame:IsShown(), false)
    end)
    T.test("Mail: slash command opens and closes review independent of viewer", function()
        local _,e,AC = setup()
        e.SlashCmdList.AC("mail")
        T.equal(AC.App.Mail.Frame:IsShown(), true)
        T.equal(e.ACFrame:IsShown(), false)
        e.SlashCmdList.AC("mail")
        T.equal(AC.App.Mail.Frame:IsShown(), false)
    end)
    T.test("Mail: faction and self-found observations stored only for current character", function()
        local _,e,AC = setup()
        T.equal(AC.Metadata.Get(SELF).faction, "Horde")
        T.equal(AC.Metadata.Get(SELF).selfFound, false)
        e.C_PlayerInfo.IsSelfFoundActive = function() return true end
        AC.Metadata.Collect()
        T.equal(AC.Metadata.Get(SELF).selfFound, true)
        T.equal(AC.Metadata.Get(ALT).selfFound, false)
    end)
    T.test("Mail: known recipient prepares exact native address", function()
        local m,e,AC,E,D = setup()
        local r = queue(E, 100, 3)
        local p = D.Preview(ALT)
        T.equal(p.address, "Alternate"); T.equal(#p.attachments, 1)
        assert(D.Prepare(p))
        T.equal(e.SendMailNameEditBox:GetText(), "Alternate")
        T.equal(e.SendMailSubjectEditBox:GetText(), "Adventurer Companion")
        T.equal(m.attached[1].stackCount, 3); T.equal(m.bags[0][1].stackCount, 7)
        T.equal(D.Pending().lines[r.id].verified, 3)
        T.equal(D.Pending().parts[1].itemKey, "item:100:1")
        T.equal(D.Pending().parts[1].bag, nil)
        T.equal(E.Get("outgoing", r.id).quantity, 3)
        T.equal(m.sends, 0)
    end)
    T.test("Mail: whole stack and split use correct pickup functions", function()
        local m,_,_,E,D = setup()
        queue(E, 100, 3); queue(E, 101, 1)
        assert(prepare(D))
        T.equal(m.moves, 2); T.equal(m.bags[0][2], nil)
        T.equal(m.attached[2].itemID, 101)
    end)
    T.test("Mail: existing recipient is never overwritten", function()
        local m,e,_,E,D = setup()
        queue(E); e.SendMailNameEditBox:SetText("Someone")
        T.equal(prepare(D), nil); T.equal(e.SendMailNameEditBox:GetText(), "Someone")
        T.equal(m.moves, 0); T.equal(D.Pending(), nil)
    end)
    for _, field in ipairs({ "SendMailSubjectEditBox", "SendMailBodyEditBox" }) do
        T.test("Mail: existing " .. field .. " is preserved", function()
            local m,e,_,E,D = setup()
            queue(E); e[field]:SetText("Existing")
            T.equal(prepare(D), nil); T.equal(e[field]:GetText(), "Existing"); T.equal(m.moves, 0)
        end)
    end
    T.test("Mail: COD and attached money block preparation", function()
        local m,_,_,E,D = setup()
        queue(E); m.cod = 50; T.equal(prepare(D), nil)
        m.cod, m.money = 0, 20; T.equal(prepare(D), nil); T.equal(m.moves, 0)
    end)
    T.test("Mail: existing attachment is never moved or overwritten", function()
        local m,_,_,E,D = setup()
        queue(E); m.attached[1] = item(999,1)
        T.equal(prepare(D), nil); T.equal(m.attached[1].itemID, 999); T.equal(m.moves, 0)
    end)
    T.test("Mail: cursor, combat, pending mail command and postage block", function()
        local m,e,_,E,D = setup()
        queue(E); m.cursor = { "item", 999, "item:999" }; T.equal(prepare(D), nil)
        m.cursor = nil; m.combat = true; T.equal(prepare(D), nil)
        m.combat = false; e.C_Mail.IsCommandPending = function() return true end; T.equal(prepare(D), nil)
        e.C_Mail.IsCommandPending = function() return false end; m.funds = 1
        T.equal(prepare(D), nil); T.equal(m.moves, 0)
    end)
    T.test("Mail: native tab closed, missing capacity or movement API fails safely", function()
        local m,e,_,E,D = setup()
        queue(E); e.SendMailFrame:Hide(); T.equal(prepare(D), nil)
        e.SendMailFrame:Show(); e.ATTACHMENTS_MAX_SEND = nil; T.equal(prepare(D), nil)
        e.ATTACHMENTS_MAX_SEND = 12; e.C_Container.SplitContainerItem = nil
        T.equal(prepare(D), nil); T.equal(m.moves, 0); T.equal(D.Pending(), nil)
    end)
    T.test("Mail: other realm, same character, faction and unknown/self-found recipient rejected", function()
        local _,e,AC,E,D = setup()
        queue(E)
        T.equal(AC.MailPlan.Recipient(SELF), nil)
        e.SYNDICATOR_DATA.Characters[ALT].details.realm = "Elsewhere"
        T.equal(D.Preview(ALT).address, nil)
        e.SYNDICATOR_DATA.Characters[ALT].details.realm = "Realm"
        e.AC_DATA[ALT].faction = "Alliance"; T.equal(D.Preview(ALT).address, nil)
        e.AC_DATA[ALT].faction = "Horde"; e.AC_DATA[ALT].selfFound = nil
        T.equal(D.Preview(ALT).address, nil)
        e.AC_DATA[ALT].selfFound = true; T.equal(D.Preview(ALT).address, nil)
        e.AC_DATA[ALT].selfFound = false; e.C_PlayerInfo.IsSelfFoundActive = function() return true end
        T.equal(D.Preview(ALT).address, nil)
    end)
    T.test("Mail: split character names supported; ambiguous address rejected", function()
        local _,e,AC = setup()
        e.SYNDICATOR_DATA.Characters[ALT].details.character = "Alt Name"
        T.equal(AC.MailPlan.Recipient(ALT), "Alt Name")
        e.SYNDICATOR_DATA.Characters[THIRD].details.character = "Alt Name"
        T.equal(AC.MailPlan.Recipient(ALT), nil)
    end)
    T.test("Mail: protected, bound, locked and unknown binding never attach", function()
        local m,e,_,E,D = setup()
        queue(E,100,3); queue(E,101,1)
        assert(E.AddProtection(SELF,101,1))
        m.bags[0][1].isLocked = true; m.bags[0][3].isBound = true
        T.equal(#D.Preview(ALT).attachments, 0)
        m.bags[0][1].isLocked = false; m.bags[0][1].isBound = nil
        T.equal(#D.Preview(ALT).attachments, 0)
        m.bags[0][1].isBound = false; e.GetItemInfo = function() return "Uncached" end
        T.equal(#D.Preview(ALT).attachments, 0)
    end)
    T.test("Mail: stale preview does not silently change attachment quantity", function()
        local m,_,_,E,D = setup()
        queue(E); local p = D.Preview(ALT)
        m.bags[0][1].stackCount = 2
        T.equal(D.Prepare(p), nil); T.equal(m.moves, 0); T.equal(D.Pending(), nil)
    end)
    T.test("Mail: new protection after preview cancels movement", function()
        local m,_,_,E,D = setup()
        queue(E); local p = D.Preview(ALT)
        assert(E.AddProtection(THIRD, 100, 1))
        T.equal(D.Prepare(p), nil); T.equal(m.moves, 0)
    end)
    T.test("Mail: reservations to other alts are not consumed when stock drops", function()
        local m,_,_,E,D = setup()
        queue(E,100,8,THIRD); queue(E,100,5)
        m.bags[0][3] = nil
        local p = D.Preview(ALT)
        T.equal(p.attachments[1].quantity, 2)
        assert(D.Prepare(p)); T.equal(m.bags[0][1].stackCount, 8)
    end)
    T.test("Mail: exact variants receive priority over earlier generic reservations", function()
        local m,_,_,E,D = setup()
        queue(E,100,4)
        m.bags[0][3].stackCount = 9
        queue(E,"item:100:2",5,THIRD)
        m.bags[0][3].stackCount = 5
        m.bags[0][1].stackCount = 2
        local plan = D.Preview(ALT)
        T.equal(#plan.attachments, 1); T.equal(plan.attachments[1].quantity, 2)
        T.equal(plan.attachments[1].itemKey, "item:100:1")
    end)
    T.test("Mail: attachment limit leaves remainder queued", function()
        local m,e,_,E,D = setup()
        queue(E,100,12); queue(E,101,1)
        e.ATTACHMENTS_MAX_SEND = 1
        assert(prepare(D)); T.equal(m.moves,1)
        local pending = D.Pending()
        T.equal(#D.Preview(ALT).attachments, 1) -- other unlocked record, but Prepare remains blocked
        m:ClearDraft(); m:Event("MAIL_SEND_SUCCESS")
        assert(D.Resolve(true)); T.equal(E.List("outgoing",ALT,SELF)[1].quantity,2)
        T.equal(pending.state, "success observed")
    end)
    T.test("Mail: explicit confirm only; success alone does not fulfill request", function()
        local m,_,_,E,D = setup()
        m.name = "Alternate"; local request = assert(E.AddRequest(100,5)); m.name = "Example"
        local r = queue(E,100,3)
        assert(prepare(D)); T.equal(D.Resolve(true),nil)
        m:ClearDraft(); m:Event("MAIL_SEND_SUCCESS")
        T.equal(request.fulfilled,0); T.equal(r.quantity,3)
        assert(D.Resolve(true)); T.equal(request.fulfilled,3)
        T.equal(E.Get("outgoing",r.id),nil); T.equal(D.Pending(),nil)
        T.equal(D.Resolve(true),nil); T.equal(m.sends,0)
    end)
    T.test("Mail: pending records cannot be deleted, modified, merged or manually fulfilled", function()
        local _,_,_,E,D = setup()
        local r = queue(E); assert(prepare(D))
        T.equal(E.Remove("outgoing",r.id),nil)
        T.equal(E.EditOutgoing(r.id,1),nil); T.equal(E.AddOutgoing(ALT,100,1),nil)
        T.equal(E.RecordTransfer(r.id,1),nil); T.equal(prepare(D),nil)
    end)
    T.test("Mail: failure after first attachment preserves verified subset and remaining queue", function()
        local m,e,_,E,D = setup()
        local a,b = queue(E,100,3), queue(E,101,1)
        local click = e.ClickSendMailItemButton
        e.ClickSendMailItemButton = function(i) if i == 2 then error("blocked") end; click(i) end
        T.equal(prepare(D),nil); T.equal(D.Pending().state,"uncertain")
        T.equal(D.Pending().lines[a.id].verified,3); T.equal(D.Pending().lines[b.id].verified,0)
        T.equal(D.Resolve(true),nil)
        m.cursor,m.held = nil,nil; m:ClearDraft()
        assert(D.Resolve(true))
        T.equal(E.Get("outgoing",a.id),nil); T.equal(E.Get("outgoing",b.id).quantity,1)
    end)
    T.test("Mail: mismatch in readback never counts an unverified attachment", function()
        local m,e,_,E,D = setup()
        local r = queue(E)
        local click = e.ClickSendMailItemButton
        e.ClickSendMailItemButton = function(i) click(i); m.attached[i].stackCount = 2 end
        T.equal(prepare(D),nil); T.equal(D.Pending().lines[r.id].verified,0)
        m:ClearDraft(); T.equal(D.Resolve(true),nil)
        assert(D.Resolve(false)); T.equal(r.quantity,3)
    end)
    T.test("Mail: cancel/release retains all outgoing records and does not touch native mail", function()
        local m,_,_,E,D = setup()
        local r = queue(E); assert(prepare(D))
        m:Event("MAIL_FAILED"); T.equal(D.Pending().state,"uncertain")
        T.equal(D.Resolve(false),nil)
        m:ClearDraft(); assert(D.Resolve(false))
        T.equal(r.quantity,3); T.equal(D.Pending(),nil); T.equal(m.moves,1)
    end)
    T.test("Mail: pending journal survives logout/reload and does not complete on reload", function()
        local m,e,_,E,D = setup()
        local r = queue(E); assert(prepare(D))
        m:Event("PLAYER_LOGOUT")
        local _,_,_,E2,D2 = setup(function(_,env)
            env.AC_EXCHANGE,env.AC_MAIL_DISPATCH=e.AC_EXCHANGE,e.AC_MAIL_DISPATCH
        end)
        T.equal(D2.Pending().state,"uncertain")
        T.equal(E2.Get("outgoing",r.id).quantity,3)
        assert(D2.Resolve(false)); T.equal(E2.Get("outgoing",r.id).quantity,3)
    end)
    T.test("Mail: corrupt journal is retained and blocks preparation", function()
        local saved = { version = 2, custom = true }
        local m,e,_,E,D = setup(function(_,env) env.AC_MAIL_DISPATCH=saved end)
        queue(E); T.equal(prepare(D),nil)
        T.equal(e.AC_MAIL_DISPATCH,saved); T.equal(m.moves,0)
    end)
    T.test("Mail: new protection prevents journal reconciliation atomically", function()
        local m,_,_,E,D=setup()
        local a,b=queue(E,100,3),queue(E,101,1)
        assert(prepare(D)); m:ClearDraft(); m:Event("MAIL_SEND_SUCCESS")
        assert(E.AddProtection(SELF,101,1))
        T.equal(D.Resolve(true),nil); T.equal(a.quantity,3); T.equal(b.quantity,1)
        T.equal(D.Pending().state,"success observed")
    end)
    T.test("Mail: UI requires a second deliberate confirmation before recording", function()
        local m,_,AC,E,D = setup()
        local r = queue(E); assert(prepare(D))
        m:ClearDraft(); m:Event("MAIL_SEND_SUCCESS"); m:Event("MAIL_SHOW")
        local b = assert(m:FindText(AC.App.Mail.Frame,"Confirm sent"))
        b:Fire("OnClick"); T.equal(r.quantity,3); T.equal(D.Pending() ~= nil,true)
        b:Fire("OnClick"); T.equal(E.Get("outgoing",r.id),nil); T.equal(D.Pending(),nil)
    end)
    T.test("Mail: protection added during attachment stops the next movement", function()
        local m,e,_,E,D = setup()
        local a,b = queue(E,100,3),queue(E,101,1)
        local click = e.ClickSendMailItemButton
        e.ClickSendMailItemButton = function(i)
            click(i)
            if i == 1 then assert(E.AddProtection(SELF,101,1)) end
        end
        T.equal(prepare(D),nil); T.equal(m.moves,1)
        T.equal(D.Pending().lines[a.id].verified,3)
        T.equal(D.Pending().lines[b.id].verified,0)
    end)
    T.test("Mail: alt requests show available unreserved stock and queue on explicit action", function()
        local m,e,AC,E=setup()
        m.name="Alternate"; assert(E.AddRequest(100,20)); m.name="Example"
        queue(E,100,8,THIRD)
        local results=AC.MailPlan.Requests()
        T.equal(results[1].quantity,7)
        m:Event("MAIL_SHOW")
        assert(m:FindText(AC.App.Mail.Frame,"Alt requests")):Fire("OnClick")
        local button=assert(m:FindText(AC.App.Mail.Frame,"Queue"))
        button:Fire("OnClick")
        T.equal(E.List("outgoing",ALT,SELF)[1].quantity,7)
        T.equal(e.SendMailNameEditBox:GetText(),"")
        T.equal(m.moves,0)
    end)
    T.test("AC-006: client-reported trial restriction blocks preparation before movement",function()
        local m,e,AC,E,D=setup(function(_,env) env.IsTrialAccount=function() return true end end)
        queue(E)
        local preview=D.Preview(ALT)
        assert(preview.reason:find("trial-account",1,true))
        T.equal(D.Prepare(preview),nil); T.equal(m.moves,0); T.equal(m.sends,0)
        T.equal(D.Pending(),nil)
        AC.App.Mail.Open()
        T.equal(m:FindVisibleText(AC.App.Mail.Frame,"Prepare draft").disabled,true)
    end)
    T.test("AC-006: explicit Send Mail tab opens review, never presses native Send",function()
        local m,e,AC,E=setup()
        queue(E); e.SendMailFrame:Hide()
        local calls=0
        e.MailFrameTab2={Click=function() calls=calls+1; e.SendMailFrame:Show() end}
        AC.App.Mail.Open()
        local frame=AC.App.Mail.Frame
        T.equal(m:FindVisibleText(frame,"Prepare draft").disabled,true)
        m:FindVisibleText(frame,"Open Send Mail"):Fire("OnClick")
        T.equal(calls,1); T.equal(m.sends,0); T.equal(m.moves,0)
        T.equal(m:FindVisibleText(frame,"Prepare draft").disabled,false)
    end)

    T.test("AC-006: empty attachment zero sentinels accepted, unknown occupied attachment rejected",function()
        local m,e,AC,E,D=setup()
        local original=e.GetSendMailItem
        e.GetSendMailItem=function(i) if m.attached[i] then return original(i) end return "",0,0,0,0 end
        e.GetSendMailItemLink=function(i) return m.attached[i] and m.attached[i].hyperlink or "" end
        e.HasSendMailItem=function(i) return i==3 and m.ghost==true or m.attached[i]~=nil end
        local draft=assert(AC.MailClient.Read()); T.equal(draft.count,0)
        m.ghost=true; T.equal(AC.MailClient.Read(),nil)
        m.ghost=false; queue(E); T.equal(prepare(D),true); T.equal(m.sends,0)
    end)

end
