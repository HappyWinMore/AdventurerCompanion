-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
return function(T)
    local make=dofile("tests/WowMock.lua")
    local SELF,ALT,THIRD="Example-Realm","Alternate-Realm","Third-Realm"
    local function setup(custom,options)
        local m=make(options); local e=m.env
        e.SYNDICATOR_DATA={Characters={
            [SELF]={details={character="Example",realm="Realm",className="ROGUE"}},
            [ALT]={details={character="Alternate",realm="Realm",className="PALADIN"}},
            [THIRD]={details={character="Third",realm="Realm",className="WARLOCK"}},
        }}
        e.AC_DATA={
            [ALT]={level=7,professions={{name="Mining",rank=20,maxRank=75,skillLine=186}},skills={}},
            [THIRD]={level=30,professions={{name="Tailoring",rank=75,maxRank=75,skillLine=197}},skills={}},
        }
        m.bags[0]={{itemID=100,hyperlink="item:100",isBound=false,stackCount=5}}
        if custom then custom(m,e) end
        local AC=m:Load()
        return m,e,AC,AC.Exchange
    end
    local function click(m,e,caption)
        local b=assert(m:FindVisibleText(e.ACExchangeFrame,caption),caption)
        b:Fire("OnClick")
        return b
    end
    local function has(lines,text)
        for _,v in ipairs(lines) do if v:find(text,1,true) then return true end end
        return false
    end
    local function emptySlot(frame)
        for _,c in ipairs(frame.children) do
            if c.kind=="Button" and c.icon and c.mark and not c.entry and c:IsVisible() then return c end
            local r=emptySlot(c); if r then return r end
        end
    end

    T.test("7e: old SavedVariables load without rewriting legacy notes, protection or queues",function()
        local old={version=1,nextID=4,notes={[1]={id=1,author=SELF,text="Old note",context=ALT}},
            protected={[2]={id=2,recipient=ALT,itemID=100,itemKey="item:100",itemLink="item:100",quantity=1,note="Old reason"}},
            requests={},outgoing={[3]={id=3,recipient=ALT,sender=SELF,itemID=101,itemKey="item:101",itemLink="item:101",quantity=2}}}
        local _,e,AC,E=setup(function(_,env) env.AC_EXCHANGE=old end)
        T.equal(AC.ExchangeStore.Get(),old); T.equal(e.AC_EXCHANGE.version,1)
        T.equal(E.Get("notes",1).title,nil); T.equal(E.Get("notes",1).text,"Old note")
        T.equal(E.Get("protected",2).note,"Old reason"); T.equal(E.Get("outgoing",3).quantity,2)
        T.equal(E.IsProtected(100),true)
    end)
    T.test("7e: title, character association and bookmark fields preserve original record identity",function()
        local _,_,AC,E=setup()
        local a={kind="location",name="Market",destination={mapID=1454,x=.4,y=.5,name="Market",zone="Orgrimmar",method="player"}}
        local n=assert(E.AddNote("Old text",ALT,a))
        local p=assert(E.AddProtection(ALT,100,1,"Legacy reason"))
        local ok=assert(E.SaveNote(n.id,"New text","Faire",ALT,nil,"protected",p.id))
        T.equal(ok,n); T.equal(n.title,"Faire"); T.equal(#n.attachments,1)
        T.equal(p.noteID,n.id); T.equal(p.note,"Legacy reason")
        T.equal(E.LinkedItems(n.id)[1].record,p)
    end)
    T.test("7e: targeted note scopes match saved classes, professions and highest verified armour",function()
        local _,e,AC,E=setup()
        local S=AC.NoteScopes
        local class=assert(E.SaveNote(nil,"Warlock only","Class",nil,{kind="class",value="WARLOCK"}))
        local mining=assert(E.SaveNote(nil,"Ore","Mining",nil,{kind="profession",value=186}))
        local mail=assert(E.SaveNote(nil,"Mail","Armour",nil,{kind="armor",value="Mail"}))
        local plate=assert(E.SaveNote(nil,"Plate","Armour",nil,{kind="armor",value="Plate"}))
        T.equal(S.Matches(class,THIRD),true); T.equal(S.Matches(class,ALT),false)
        T.equal(S.Matches(mining,ALT),true); T.equal(S.Matches(mining,THIRD),false)
        T.equal(S.Matches(mail,ALT),true); T.equal(S.Matches(plate,ALT),false)
        e.AC_DATA[ALT].level=40; e.AC_DATA[ALT].skills[AC.Training.Plate]=true
        T.equal(S.Matches(mail,ALT),false); T.equal(S.Matches(plate,ALT),true)
        T.equal(S.Matches(plate,THIRD),false)
        e.AC_DATA[ALT].professions={{name="Mining",rank=20,maxRank=75}}
        T.equal(S.Matches(mining,ALT),false) -- unknown skill ID is not guessed
    end)
    T.test("7e: reject malformed and ambiguous scopes without allocating any ID",function()
        local _,e,_,E=setup()
        local before=e.AC_EXCHANGE.nextID
        T.equal(E.SaveNote(nil,"Text","Title",ALT,{kind="class",value="PALADIN"}),nil)
        T.equal(E.SaveNote(nil,"Text","Title",nil,{kind="class",value="INVALID"}),nil)
        T.equal(E.SaveNote(nil,"Text","Title",nil,{kind="profession",value="Mining"}),nil)
        T.equal(E.SaveNote(nil,"Text",string.rep("x",101),ALT),nil)
        T.equal(E.SaveNote(nil,"Text","Title",false),nil)
        T.equal(e.AC_EXCHANGE.nextID,before); T.equal(#E.List("notes"),0)
    end)
    T.test("7e: links validate recipient and cannot overwrite another item explanation",function()
        local _,e,_,E=setup()
        local p=assert(E.AddProtection(ALT,100,1))
        local n=assert(E.SaveNote(nil,"First note","First",ALT,nil,"protected",p.id))
        local before=e.AC_EXCHANGE.nextID
        T.equal(E.SaveNote(nil,"Wrong character","Wrong",SELF,nil,"protected",p.id),nil)
        T.equal(E.SaveNote(nil,"Another note","Other",ALT,nil,"protected",p.id),nil)
        T.equal(E.SaveNote(n.id,"Change scope","Changed",nil,nil),nil)
        T.equal(E.SetNoteContext(n.id,nil),nil)
        T.equal(E.UnlinkNote("protected",p.id,n.id+1),nil)
        T.equal(e.AC_EXCHANGE.nextID,before); T.equal(p.noteID,n.id); T.equal(n.text,"First note")
        assert(E.UnlinkNote("protected",p.id,n.id)); T.equal(p.noteID,nil); T.equal(E.IsProtected(100),true)
        assert(E.SaveNote(n.id,"Global now","Global",nil,nil)); T.equal(n.context,nil)
    end)
    T.test("7e: removing a note never removes its protection, request or outgoing record",function()
        local _,_,_,E=setup()
        local p=assert(E.AddProtection(SELF,300,2))
        local r=assert(E.AddRequest(301,3))
        local n=assert(E.SaveNote(nil,"Keep these","Keep",SELF,nil,"protected",p.id))
        assert(E.SaveNote(n.id,n.text,n.title,SELF,nil,"requests",r.id))
        local q=assert(E.AddOutgoing(ALT,100,2))
        local qn=assert(E.SaveNote(nil,"Deliver","Mail",ALT,nil,"outgoing",q.id))
        assert(E.Remove("notes",n.id)); assert(E.Remove("notes",qn.id))
        T.equal(E.IsProtected(300),true)
        T.equal(p.noteID,nil); T.equal(p.quantity,2)
        T.equal(r.noteID,nil); T.equal(r.quantity,3)
        T.equal(q.noteID,nil); T.equal(q.quantity,2)
        T.equal(#E.List("notes"),0)
    end)
    T.test("7e: deleting ledger row leaves note for reference and valid storage",function()
        local _,_,AC,E=setup()
        local p=assert(E.AddProtection(ALT,100,1))
        local n=assert(E.SaveNote(nil,"Keep","Title",ALT,nil,"protected",p.id))
        assert(E.Remove("protected",p.id))
        T.equal(E.Get("notes",n.id),n); T.equal(#E.LinkedItems(n.id),0)
        T.equal(AC.ExchangeStore.Initialize(),true)
    end)
    T.test("7e: linked records and targeted notes reload using optional schema fields",function()
        local _,e,_,E=setup()
        local p=assert(E.AddProtection(ALT,100,1))
        local n=assert(E.SaveNote(nil,"Keep","Faire",ALT,nil,"protected",p.id))
        local g=assert(E.SaveNote(nil,"Ore","Mining",nil,{kind="profession",value=186}))
        local saved=e.AC_EXCHANGE
        local _,e2,AC2,E2=setup(function(_,env) env.AC_EXCHANGE=saved end)
        T.equal(AC2.ExchangeStore.Get(),saved); T.equal(e2.AC_EXCHANGE.version,1)
        T.equal(E2.Get("notes",g.id).audience.value,186); T.equal(E2.Get("protected",p.id).noteID,n.id)
        T.equal(E2.IsProtected(100),true)
    end)
    T.test("7e: malformed note link fails closed and preserves saved tables",function()
        local _,e,AC,E=setup()
        local p=assert(E.AddProtection(ALT,100,1))
        p.noteID=999
        local saved=e.AC_EXCHANGE
        T.equal(AC.ExchangeStore.Initialize(),false)
        T.equal(AC.ExchangeStore.Get(),nil); T.equal(e.AC_EXCHANGE,saved)
        T.equal(p.noteID,999); T.equal(E.IsProtected(100),true)
    end)
    T.test("7e: title and scope conflict cannot overwrite a newer saved note",function()
        local _,_,_,E=setup()
        local n=assert(E.SaveNote(nil,"Text","Before",ALT))
        local baseline={text=n.text,title=n.title,context=n.context}
        assert(E.SaveNote(n.id,"Text","After",ALT))
        T.equal(E.SaveNote(n.id,"Draft","Before",ALT,nil,nil,nil,baseline),nil)
        T.equal(n.title,"After"); T.equal(n.text,"Text")
    end)
    T.test("7e: group note filtering and DataBroker summaries avoid unrelated alt reminders",function()
        local m,e,AC,E=setup()
        assert(E.SaveNote(nil,"My character","Mine",SELF))
        assert(E.SaveNote(nil,"Other alt","Other",ALT))
        assert(E.SaveNote(nil,"Rogue","Rogue note",nil,{kind="class",value="ROGUE"}))
        assert(E.SaveNote(nil,"Warlock","Warlock note",nil,{kind="class",value="WARLOCK"}))
        assert(E.SaveNote(nil,"Global","Global note"))
        AC.App.Notes.Open()
        click(m,e,"Display Notes")
        assert(m:FindVisibleText(e.ACExchangeFrame,"Character notes (1)"))
        assert(m:FindVisibleText(e.ACExchangeFrame,"Group notes (1)"))
        assert(m:FindVisibleText(e.ACExchangeFrame,"Global notes (1)"))
        assert(m:FindVisibleText(e.ACExchangeFrame,"Mine"))
        T.equal(m:FindVisibleText(e.ACExchangeFrame,"Other"),nil)
        click(m,e,"Relevant notes")
        assert(m:FindVisibleText(e.ACExchangeFrame,"Character notes (2)"))
        assert(m:FindVisibleText(e.ACExchangeFrame,"Group notes (2)"))
        local lines={}
        AC.DataBroker.GetObject().OnTooltipShow({AddLine=function(_,v) lines[#lines+1]=v end})
        T.equal(has(lines,"Note: Mine"),true); T.equal(has(lines,"Note: Rogue note"),true)
        T.equal(has(lines,"Note: Other"),false); T.equal(has(lines,"Note: Warlock note"),false)
    end)
    T.test("7e: global indicator, group scope and character inclusions respond to audience",function()
        local m,e,AC,E=setup()
        AC.App.Notes.Open()
        T.equal(m:FindVisibleText(e.ACExchangeFrame,"● All characters"),nil)
        assert(m:FindVisibleText(e.ACExchangeFrame,"Request item"))
        m:ChooseDropdown(e.ACNoteAudience,"Global note")
        assert(m:FindVisibleText(e.ACExchangeFrame,"● All characters"))
        T.equal(m:FindVisibleText(e.ACExchangeFrame,"Request item"),nil)
        m:ChooseDropdown(e.ACNoteAudience,"Profession")
        m:ChooseDropdown(e.ACNoteGroup,"Mining")
        T.equal(m:FindVisibleText(e.ACExchangeFrame,"● All characters"),nil)
        e.ACNoteTitle:SetText("Ore")
        e.ACAdventureNotesScroll.scrollChild:SetText("Collect ore")
        click(m,e,"Save note")
        local n=E.List("notes")[1]
        T.equal(n.title,"Ore"); T.equal(n.context,nil); T.equal(n.audience.value,186)
        click(m,e,"New Note")
        assert(m:FindVisibleText(e.ACExchangeFrame,"Request item"))
    end)
    T.test("7e: bag drop only stages, explicit protect records item, attach saves explanation",function()
        local m,e,AC,E=setup()
        AC.App.Notes.Open()
        local b=assert(emptySlot(e.ACNoteEditView))
        m.cursor={"item",100,"item:100"}
        b:Fire("OnReceiveDrag")
        T.equal(m.clearedCursor,1); T.equal(#E.List("protected"),0); T.equal(#E.List("requests"),0)
        T.equal(#E.List("outgoing"),0)
        click(m,e,"Protect item")
        local p=E.List("protected")[1]; assert(p)
        T.equal(p.recipient,SELF); T.equal(p.noteID,nil)
        e.ACNoteTitle:SetText("Faire")
        e.ACAdventureNotesScroll.scrollChild:SetText("Keep for seasonal hand-in")
        click(m,e,"Attach note to item")
        local n=E.List("notes")[1]
        T.equal(p.noteID,n.id); T.equal(n.context,SELF); T.equal(n.title,"Faire"); T.equal(m.bags[0][1].stackCount,5)
        T.equal(E.IsProtected(100),true)
    end)
    T.test("7e: staged item can be cleared without creating ledger records",function()
        local m,e,AC,E=setup()
        AC.App.Notes.Open()
        e.ACAdventureNotesScroll.scrollChild:SetText("Draft")
        m.cursor={"item",100,"item:100"}; assert(emptySlot(e.ACNoteEditView)):Fire("OnReceiveDrag")
        click(m,e,"Save note"); T.equal(#E.List("notes"),0)
        click(m,e,"Clear staged item")
        T.equal(e.ACAdventureNotesScroll.scrollChild:GetText(),"Draft")
        T.equal(#E.List("outgoing"),0); T.equal(#E.List("requests"),0); T.equal(#E.List("protected"),0)
        click(m,e,"Save note"); T.equal(#E.List("notes"),1)
    end)
    T.test("7e: link from existing record via ledger; cancel link preserves item and draft",function()
        local m,e,AC,E=setup()
        local p=assert(E.AddProtection(ALT,100,2,"Older explanation"))
        AC.App.Notes.Open(); m:Dropdown()[1].func(); AC.App.Exchange.OpenItems("protected",p.id)
        click(m,e,"Add item note")
        T.equal(AC.App.Exchange.GetMode(),"notes")
        T.equal(e.ACAdventureNotesScroll.scrollChild:GetText(),"Older explanation")
        click(m,e,"Cancel item link"); T.equal(p.noteID,nil); T.equal(p.quantity,2)
        T.equal(e.ACAdventureNotesScroll.scrollChild:GetText(),"Older explanation")
        click(m,e,"Save note"); T.equal(#E.List("notes"),1)
        T.equal(E.IsProtected(100),true)
    end)
    T.test("7e: note draft is preserved across list, item and recipe pages; explicit discard warns",function()
        local m,e,AC,E=setup()
        AC.App.Notes.Open()
        local note=e.ACAdventureNotesScroll.scrollChild
        e.ACNoteTitle:SetText("Working title"); note:SetText("Draft")
        click(m,e,"Display Notes"); click(m,e,"Notes"); click(m,e,"Manage items"); click(m,e,"Notes"); click(m,e,"Patterns"); click(m,e,"Notes")
        T.equal(note:GetText(),"Draft"); T.equal(e.ACNoteTitle:GetText(),"Working title")
        click(m,e,"New Note"); T.equal(note:GetText(),"Draft")
        click(m,e,"New Note"); T.equal(note:GetText(),""); T.equal(#E.List("notes"),0)
    end)
    T.test("7e: protected tooltip warning font and glow are restored on an unrelated item",function()
        local m,e,_,E=setup(nil,{modernTooltip=true})
        local p=assert(E.AddProtection(SELF,100,1,"Original reason"))
        assert(E.SaveNote(nil,"Seasonal hand-in","Faire",SELF,nil,"protected",p.id))
        e.GameTooltip:SetHyperlink("item:100")
        local region=e.GameTooltipTextLeft1
        T.equal(region:GetText(),"Protected Quest Item")
        T.equal(region.fontSize>12,true); T.equal(region.shadow[1],1)
        T.equal(has(e.GameTooltip.lines,"Original reason"),true)
        T.equal(has(e.GameTooltip.lines,"Seasonal hand-in"),true)
        m.itemTooltipCallback(e.GameTooltip,{id=100})
        T.equal(#e.GameTooltip.lines,4)
        e.GameTooltip:SetHyperlink("item:101")
        T.equal(region.fontSize,12); T.equal(region.shadow[1],0)
        T.equal(#e.GameTooltip.lines,0)
    end)
    T.test("7e: note attach flow selects existing ledger record and preserves draft text",function()
        local m,e,AC,E=setup()
        local n=assert(E.SaveNote(nil,"My plan","Plan",SELF))
        local r=assert(E.AddRequest(100,3))
        AC.App.Notes.Open(n.id)
        e.ACAdventureNotesScroll.scrollChild:SetText("Updated plan")
        click(m,e,"Request item")
        T.equal(AC.App.Exchange.GetMode(),"requests")
        local cell=e.ACExchangeScroll.scrollChild.children[1]; assert(cell.record==r)
        cell:Fire("OnClick")
        click(m,e,"Attach to note")
        T.equal(e.ACAdventureNotesScroll.scrollChild:GetText(),"Updated plan")
        click(m,e,"Attach note to item")
        T.equal(n.text,"Updated plan"); T.equal(r.noteID,n.id); T.equal(r.quantity,3)
    end)
    T.test("7e: protected staged item cannot be queued and wrong-recipient note cannot attach",function()
        local m,e,AC,E=setup()
        assert(E.AddProtection(SELF,100,1))
        AC.App.Notes.Open()
        m:Dropdown()[1].func() -- alternate, not current
        local b=assert(emptySlot(e.ACNoteEditView))
        m.cursor={"item",100,"item:100"}; b:Fire("OnReceiveDrag")
        click(m,e,"Send to alt")
        T.equal(#E.List("outgoing"),0); T.equal(#E.List("notes"),0)
        click(m,e,"Clear staged item")
        e.ACAdventureNotesScroll.scrollChild:SetText("Alt plan")
        local protection=E.List("protected")[1]
        T.equal(AC.App.Notes.OpenItem("protected",protection.id,true),false)
        T.equal(e.ACAdventureNotesScroll.scrollChild:GetText(),"Alt plan")
        T.equal(protection.noteID,nil)
    end)
    T.test("7e: stage an existing item links without inflating quantity or replacing protection reason",function()
        local m,e,AC,E=setup()
        local p=assert(E.AddProtection(SELF,100,3,"Keep existing reason"))
        AC.App.Notes.Open()
        m.cursor={"item",100,"item:100"}
        assert(emptySlot(e.ACNoteEditView)):Fire("OnReceiveDrag")
        click(m,e,"Protect item")
        T.equal(p.quantity,3); T.equal(p.note,"Keep existing reason")
        e.ACAdventureNotesScroll.scrollChild:SetText("Extra detail")
        click(m,e,"Attach note to item")
        T.equal(E.Get("notes",p.noteID).text,"Extra detail")
    end)


    local function dbFixture(m,e)
        local items={
            [100]={id=100,name="Pattern: Leather Hood",class=9,subclass=1,icon=123},
            [101]={id=101,name="Pattern: Linen Cloak",class=9,subclass=2,icon=124},
            [102]={id=102,name="Not a recipe",class=4,subclass=1},
            [103]={id=103,name="Recipe: No location",class=9,subclass=5},
        }
        e.ForeverDB={vend={[100]={1,1,2},[101]={2},[102]={2},[103]={3},[999]={1}}}
        e.ForeverDBAPI={VERSION=1,SCHEMA=1,GetItem=function(id) return items[id] end,
            GetNPC=function(id) return {name=({[1]="Leather Vendor",[2]="Cloth Vendor",[3]="Unknown Vendor"})[id],friendTo="H"} end,
            Spots=function(key)
                if key=="c1" then return {map={[1454]={412,623},[1456]={850,100}}} end
                if key=="c2" then return {map={[1454]={450,500}}} end
                return {map={[1454]={-5,100}}}
            end}
        e.C_Map={GetMapInfo=function(id) return {name=id==1454 and "Orgrimmar" or "Thunder Bluff"} end}
    end
    T.test("AC-005: no right character dropdown; selected alt header and list use class colour",function()
        local m,e,AC,E=setup()
        e.RAID_CLASS_COLORS.PALADIN={r=1,g=.5,b=.7}
        AC.App.Notes.Open()
        T.equal(e.ACNoteGroup:IsShown(),false)
        T.equal(m:FindVisibleText(e.ACExchangeFrame,"Exchange items"),nil)
        assert(m:FindVisibleText(e.ACExchangeFrame,"Manage items"))
        m:Dropdown()[1].func()
        local heading=assert(m:FindVisibleText(e.ACNoteEditView,ALT.." · Lv 7 · Mail"))
        T.equal(heading.color[2],.5)
        click(m,e,"Display Notes")
        local title=assert(m:FindVisibleText(e.ACNoteListView,"Notes for "..ALT))
        T.equal(title.color[3],.7)
        m:Dropdown()[2].func()
        title=assert(m:FindVisibleText(e.ACNoteListView,"Notes for "..SELF.." (Self)"))
        T.equal(title.color[2],1)
    end)
    T.test("AC-005: changing alt resets clean note and protects dirty drafts by recipient",function()
        local m,e,AC,E=setup()
        local n=assert(E.SaveNote(nil,"Old text","Old title",SELF))
        AC.App.Notes.Open(n.id)
        e.ACAdventureNotesScroll.scrollChild:SetText("Self draft")
        m:Dropdown()[1].func()
        T.equal(e.ACAdventureNotesScroll.scrollChild:GetText(),"")
        e.ACAdventureNotesScroll.scrollChild:SetText("Alt text")
        click(m,e,"Save note")
        T.equal(E.List("notes")[2].context,ALT)
        m:Dropdown()[2].func()
        T.equal(e.ACAdventureNotesScroll.scrollChild:GetText(),"Self draft")
        T.equal(e.ACNoteTitle:GetText(),"Old title")
        click(m,e,"Save note"); T.equal(n.text,"Self draft")
        m:Dropdown()[1].func()
        T.equal(e.ACAdventureNotesScroll.scrollChild:GetText(),"")
        T.equal(n.context,SELF)
    end)
    T.test("AC-005: inclusions immediately show selected character records even without note links",function()
        local m,e,AC,E=setup()
        assert(E.AddProtection(ALT,100,2))
        assert(E.AddRequest(101,1))
        AC.App.Notes.Open()
        assert(m:FindVisibleText(e.ACExchangeFrame,"Inclusions (1)"))
        m:Dropdown()[1].func()
        assert(m:FindVisibleText(e.ACExchangeFrame,"Inclusions (1)"))
        local found
        local function search(f)
            if f.entry and f.entry.record.itemID==100 then found=f end
            for _,c in ipairs(f.children) do search(c) end
        end
        search(e.ACNoteEditView);assert(found)
        found:Fire("OnClick")
        T.equal(AC.App.Exchange.GetMode(),"protected")
        T.equal(AC.App.Exchange.GetVisibleRecords()[1].recipient,ALT)
    end)
    T.test("AC-005: ForeverDB catalogue includes multiple vendors and zones; no merchant needed",function()
        local m,e,AC,E=setup(dbFixture)
        local rows=AC.AdventureRecipes.Catalogue()
        T.equal(#rows,5) -- three leather, one cloth, one missing coordinates
        local a=assert(rows[1])
        T.equal(a.itemID,100); T.equal(a.vendorName,"Cloth Vendor")
        T.equal(a.destination.x,.45); T.equal(a.destination.method,"vendor")
        local missing=rows[#rows]; T.equal(missing.itemID,103); T.equal(missing.destination,nil)
        local copy=assert(AC.AdventureRecipes.CatalogueBookmark(a))
        T.equal(copy.destination.npcID,2); T.equal(AC.NoteAttachments.Valid(copy),true)
        T.equal(copy.catalogue,nil)
    end)
    T.test("AC-005: Patterns follows left selection and filters saved professions; Waypoint explicitly routes",function()
        local m,e,AC,E=setup(dbFixture)
        local route
        e.Polestar={Nav={API={version=1,Navigate=function(_,map,x,y,title) route={map,x,y,title};return true end,Cancel=function() return true end}}}
        AC.App.Notes.Open(); m:Dropdown()[3].func()
        T.equal(AC.App.GetSelectedKey(),THIRD)
        click(m,e,"Patterns")
        assert(m:FindVisibleText(e.ACExchangeFrame,THIRD.." • 1 results | 1/1"))
        local row=assert(m:FindVisibleText(e.ACExchangeFrame,"Pattern: Linen Cloak\nCloth Vendor • Orgrimmar"))
        row:Fire("OnClick"); T.equal(route,nil)
        click(m,e,"Waypoint"); T.equal(route[1],1454); T.equal(route[2],.45)
        click(m,e,"Save as new note")
        local n=assert(E.List("notes")[1]); T.equal(n.context,THIRD); T.equal(n.attachments[1].destination.method,"vendor")
        click(m,e,"Patterns"); click(m,e,"Alt professions")
        assert(m:FindVisibleText(e.ACExchangeFrame,THIRD.." • 5 results | 1/1"))
        e.ACRecipeSearch:SetText("thunder bluff")
        assert(m:FindVisibleText(e.ACExchangeFrame,THIRD.." • 1 results | 1/1"))
        m:Dropdown()[1].func()
        assert(m:FindVisibleText(e.ACExchangeFrame,ALT.." • 0 results | 1/1"))
    end)
    T.test("AC-005: missing or incompatible database remains optional and nonfatal",function()
        local m,e,AC=setup()
        local rows,why=AC.AdventureRecipes.Catalogue()
        T.equal(#rows,0); assert(why:find("ForeverDB",1,true))
        e.ForeverDB={vend={}}; e.ForeverDBAPI={VERSION=999,SCHEMA=1}
        rows,why=AC.AdventureRecipes.Catalogue();T.equal(#rows,0); assert(why:find("unsupported",1,true))
        AC.App.Notes.Open(); click(m,e,"Patterns")
        assert(m:FindVisibleText(e.ACExchangeFrame,"At vendor"))
        click(m,e,"At vendor")
        assert(m:FindVisibleText(e.ACExchangeFrame,"Open the vendor window first."))
    end)
    T.test("AC-005: Shortest Path Forever v1/v2 route priority and owner cancellation",function()
        local m,e,AC=setup(dbFixture)
        local a=AC.AdventureRecipes.Catalogue()[1]
        local sp,tt,cancel=0,0,nil
        e.ShortestPathForever={API={version=2,Navigate=function(o,map,x,y,title)
            T.equal(o,"AdventurerCompanion");T.equal(map,1454);sp=sp+1;return true
        end,Cancel=function(o) cancel=o;return true end}}
        e.TomTom={AddWaypoint=function() tt=tt+1;return {} end,RemoveWaypoint=function() end}
        e.Polestar={Nav={API={version=1,Navigate=function() return true end,Cancel=function() return true end}}}
        T.equal(AC.Navigation.Go(a.destination),"Polestar"); T.equal(sp,0)
        e.Polestar=nil
        T.equal(AC.Navigation.Go(a.destination),"Shortest Path Forever"); T.equal(sp,1);T.equal(tt,0)
        assert(AC.Navigation.Cancel()); T.equal(cancel,"AdventurerCompanion")
        e.ShortestPathForever.API.version=1
        T.equal(AC.Navigation.Go(a.destination),"Shortest Path Forever")
        e.ShortestPathForever.API.Navigate=function() return false end
        T.equal(AC.Navigation.Go(a.destination),"TomTom");T.equal(tt,1)
    end)

    T.test("AC-005: other-alt notes in account overview cannot be edited or retargeted from right",function()
        local m,e,AC,E=setup()
        local n=assert(E.SaveNote(nil,"Keep","Other",ALT))
        AC.App.Notes.Open()
        click(m,e,"Display Notes")
        click(m,e,"Relevant notes")
        local row
        for _,b in ipairs(e.ACNoteList_character.scrollChild.children) do
            if b.record==n then row=b end
        end
        assert(row):Fire("OnClick")
        T.equal(AC.App.GetSelectedKey(),SELF)
        T.equal(AC.App.Exchange.GetMode(),"list")
        T.equal(n.context,ALT)
        m:Dropdown()[1].func()
        click(m,e,"Other")
        T.equal(AC.App.Exchange.GetMode(),"notes")
        T.equal(e.ACAdventureNotesScroll.scrollChild:GetText(),"Keep")
    end)
    T.test("AC-005: Shortest Path owner guard does not override another active journey",function()
        local m,e,AC=setup(dbFixture)
        local a=AC.AdventureRecipes.Catalogue()[1]
        local calls=0
        e.ShortestPathForever={API={version=2,Active=function() return true end,CurrentStop=function() return nil end,
            Navigate=function() calls=calls+1;return true end,Cancel=function() error("not ours") end}}
        e.TomTom={AddWaypoint=function() calls=calls+1;return {} end,RemoveWaypoint=function() end}
        T.equal(AC.Navigation.Go(a.destination),nil)
        T.equal(calls,0)
        assert(AC.Navigation.Cancel())
    end)
    T.test("AC-006: visible caret tracks native insertion point and disappears on blur",function()
        local m,e,AC=setup()
        AC.App.Notes.Open()
        click(m,e,"New Note")
        local box=e.ACAdventureNotesScroll.scrollChild
        T.equal(box:HasFocus(),true); T.equal(box.ACCaret:IsShown(),true); T.equal(box.altArrow,false)
        box:Fire("OnCursorChanged",42,-36,1,16)
        T.equal(box.ACCaret.point[4],48); T.equal(box.ACCaret.point[5],-41)
        T.equal(box.ACCaret.height,16)
        box:ClearFocus(); T.equal(box.ACCaret:IsShown(),false)
    end)
    T.test("AC-006: Shift-click captures only a focused visible ID/link field via legacy and modern paths",function()
        local m,e,AC=setup()
        AC.App.Notes.Open()
        local box=e.ACNoteBookmarkItem
        local link="|cff1eff00|Hitem:100:0:0|h[Item 100]|h|r"
        box:SetFocus()
        e.ChatEdit_InsertLink(link); T.equal(box:GetText(),nil)
        m.shift=true
        e.HandleModifiedItemClick(link); T.equal(box:GetText(),link)
        e.ChatFrameUtil.InsertLink("item:101"); T.equal(box:GetText(),"item:101")
        e.HandleModifiedItemClick("spell:42"); T.equal(box:GetText(),"item:101")
        click(m,e,"Display Notes")
        e.HandleModifiedItemClick("item:103"); T.equal(box:GetText(),"item:101")
        T.equal(m.chatLink,"item:103")
    end)
    T.test("AC-006: request navigation and new note preserve a draft across page switches",function()
        local m,e,AC=setup()
        AC.App.Notes.Open()
        e.ACAdventureNotesScroll.scrollChild:SetText("Draft")
        click(m,e,"Request Item"); T.equal(AC.App.Exchange.GetMode(),"requests")
        click(m,e,"Display Notes"); T.equal(AC.App.Exchange.GetMode(),"list")
        click(m,e,"New Note"); T.equal(e.ACAdventureNotesScroll.scrollChild:GetText(),"Draft")
        click(m,e,"New Note"); T.equal(e.ACAdventureNotesScroll.scrollChild:GetText(),"")
    end)
    T.test("AC-006: only the selected linked inclusion glows; selecting unlinked item leaves no glow",function()
        local m,e,AC,E=setup()
        local a=assert(E.AddProtection(SELF,100,1))
        local b=assert(E.AddProtection(SELF,101,1))
        local c=assert(E.AddProtection(SELF,102,1))
        local n=assert(E.SaveNote(nil,"Reason","Title",SELF,nil,"protected",a.id))
        assert(E.SaveNote(n.id,"Reason","Title",SELF,nil,"protected",b.id))
        AC.App.Notes.Open(n.id)
        local cells={}
        local function visit(f)
            for _,o in ipairs(f.children) do
                if o.noteGlow and o.entry then cells[o.entry.record.id]=o end
                visit(o)
            end
        end
        visit(e.ACNoteEditView)
        T.equal(cells[a.id].noteGlow:IsShown(),false)
        cells[a.id]:Fire("OnClick")
        T.equal(cells[a.id].noteGlow:IsShown(),true); T.equal(cells[b.id].noteGlow:IsShown(),false)
        cells[b.id]:Fire("OnClick")
        T.equal(cells[a.id].noteGlow:IsShown(),false); T.equal(cells[b.id].noteGlow:IsShown(),true)
        cells[c.id]:Fire("OnClick")
        T.equal(AC.App.Exchange.GetMode(),"protected")
        click(m,e,"Notes"); T.equal(cells[b.id].noteGlow:IsShown(),false)
    end)
    T.test("AC-006: catalogue missing-provider message is prominent and refresh can recover",function()
        local m,e,AC=setup()
        AC.App.Notes.Open(); click(m,e,"Patterns")
        local msg="Vendor catalogue needs the optional ForeverDB addon. Install/enable it, then click Refresh catalogue."
        assert(m:FindVisibleText(e.ACNoteRecipeView,msg))
        dbFixture(m,e)
        click(m,e,"Refresh catalogue")
        m:Dropdown()[3].func()
        assert(m:FindVisibleText(e.ACNoteRecipeView,THIRD.." • 1 results | 1/1"))
    end)

end
