-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local _,AC=...
AC.AdventureNotes={}
local E,A,D,R,S=AC.Exchange,AC.NoteAttachments,AC.Destinations,AC.AdventureRecipes,AC.NoteScopes
local function plain(v) return (tostring(v or ""):gsub("|","||")) end
local function short(v,n)
    local s=tostring(v or ""):gsub("[\r\n]+"," ")
    -- Never split a UTF-8 sequence or a colour/link escape in a list label.
    if #s>n then
        local at=n
        while at>1 and (s:byte(at+1) or 0)>=128 and (s:byte(at+1) or 0)<192 do at=at-1 end
        s=s:sub(1,at).."…"
    end
    return plain(s)
end
local function label(parent,x,y,w,h,font)
    local l=parent:CreateFontString(nil,"OVERLAY",font or "GameFontHighlightSmall")
    l:SetPoint("TOPLEFT",x,y); l:SetWidth(w); l:SetHeight(h); l:SetJustifyH("LEFT")
    l:SetJustifyV("TOP"); l:SetWordWrap(true); return l
end
local function button(parent,text,x,y,w,click)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetSize(w,24); b:SetPoint("TOPLEFT",x,y); b:SetText(text); b:SetScript("OnClick",click)
    return b
end
local function input(parent,name,x,y,w,limit)
    local b=CreateFrame("EditBox",name,parent,"InputBoxTemplate")
    b:SetPoint("TOPLEFT",x,y); b:SetSize(w,23); b:SetMaxLetters(limit)
    b:SetAutoFocus(false); b:SetFontObject("GameFontHighlight")
    b:EnableMouse(true)
    b:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    return b
end
local function allow(b,yes) if yes then b:Enable() else b:Disable() end end
local function dropdown(parent,name,x,y,w,choices,select)
    local dd=CreateFrame("Frame",name,parent,"UIDropDownMenuTemplate")
    dd:SetPoint("TOPLEFT",x,y); UIDropDownMenu_SetWidth(dd,w)
    UIDropDownMenu_Initialize(dd,function()
        for _,entry in ipairs(choices()) do
            local v=entry.value
            local info=UIDropDownMenu_CreateInfo()
            info.text=entry.label; info.notCheckable=true
            info.func=function() select(v) end
            UIDropDownMenu_AddButton(info)
        end
    end)
    return dd
end

function AC.AdventureNotes.Create(app)
    local shell=app.Exchange.Frame
    -- One right-side shell. This page contains three mutually exclusive
    -- content groups, and has no shell, strata, or independent drag scripts.
    local frame=CreateFrame("Frame","ACAdventureNotesFrame",shell)
    frame:SetPoint("TOPLEFT",0,-56); frame:SetSize(520,464); frame:Hide()
    local function pane(name)
        local p=CreateFrame("Frame",name,frame); p:SetAllPoints(); p:Hide(); return p
    end
    local editor,list,recipes=pane("ACNoteEditView"),pane("ACNoteListView"),pane("ACNoteRecipeView")
    local status=label(frame,15,-430,490,31)
    status:SetTextColor(1,.82,0)
    local function message(s) status:SetText(plain(s)) end
    local view="notes"
    local selected,context,audience,scopeType,index,pendingLink,stagedItem
    local baseline,confirmation,activeItem
    local dirtyScope=false
    local drafts={} -- session only; never retarget a dirty character note
    local refresh,selectNote,resetDraft,canReplace,save,append,closeMarkEditor
    local currentKey=AC.Characters.GetCurrentKey
    local function note() return selected and E.Get("notes",selected) end
    local function snapshot(n)
        return n and {text=n.text,title=n.title,context=n.context,audience=S.Copy(n.audience)} or nil
    end
    local function heading(n) return n and E.NoteLabel(n) or "" end
    local function ownCaption(key)
        if not key then return "Select a character" end
        return key..(key==currentKey() and " (Self)" or "")
    end

    local function classColor(key)
        local c=key and AC.Syndicator.GetCharacters()[key]
        local class=type(c)=="table" and type(c.details)=="table" and c.details.className
        local color=class and _G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[class]
        return color and color.r or 1,color and color.g or .82,color and color.b or .4
    end
    local function coloredName(key)
        local r,g,b=classColor(key)
        return string.format("|cff%02x%02x%02x%s|r",math.floor(r*255+.5),math.floor(g*255+.5),math.floor(b*255+.5),plain(key))
    end
    local identity=label(editor,15,-7,370,21,"GameFontNormal")
    local titleLabel=label(editor,15,-67,75,20); titleLabel:SetText("Description")
    local titleBox=input(editor,"ACNoteTitle",99,-62,402,100)
    local scroll,noteBox,noteEditor=AC.NoteEditor.Create(editor,"ACAdventureNotesScroll",468,98)
    scroll:SetPoint("TOPLEFT",17,-145)
    local green=label(editor,380,-35,125,20); green:SetTextColor(.2,1,.45);green:SetText("● All characters")
    local function scopeLabel()
        if scopeType=="character" then return "Character: "..(context or "select alt") end
        if scopeType=="global" then return "Global note" end
        return ({class="Class",armor="Armour proficiency",profession="Profession"})[scopeType] or ""
    end
    local audienceDD,groupDD
    local function chooseScope(kind)
        if stagedItem or pendingLink or (selected and #E.LinkedItems(selected)>0) then
            if kind~="character" then message("Unlink item records before changing audience."); return end
        end
        scopeType=kind; dirtyScope=true; confirmation=nil
        if kind=="character" then
            context=app.GetSelectedKey()
            audience=nil
        elseif kind=="global" then context,audience=nil,nil
        else context=nil; audience={kind=kind,value=S.Groups[kind][1]} end
        refresh()
    end
    audienceDD=dropdown(editor,"ACNoteAudience",0,-27,205,function()
        return {{label="Selected character",value="character"},{label="Global note",value="global"},
            {label="Class specific",value="class"},{label="Armour proficiency",value="armor"},
            {label="Profession",value="profession"}}
    end,chooseScope)
    groupDD=dropdown(editor,"ACNoteGroup",229,-27,230,function()
        local out={}
        if S.Groups[scopeType] then
            for _,v in ipairs(S.Groups[scopeType]) do out[#out+1]={label=S.Label({kind=scopeType,value=v}),value=v} end
        end
        return out
    end,function(v)
        if not S.Groups[scopeType] then return end
        audience={kind=scopeType,value=v}
        dirtyScope=true; confirmation=nil; refresh()
    end)
    local function isDirty()
        return noteEditor.IsDirty() or (titleBox:GetText() or "")~=(baseline and baseline.title or "")
            or dirtyScope or pendingLink~=nil or stagedItem~=nil
    end
    local function clearFocus()
        noteBox:ClearFocus(); titleBox:ClearFocus()
    end
    canReplace=function(token)
        if not isDirty() then confirmation=nil; return true end
        if confirmation==token then confirmation=nil; return true end
        confirmation=token
        message("Unsaved draft. Save first, or click the same action again to discard it.")
        return false
    end
    button(editor,"Patterns",397,-3,108,function() app.Exchange.OpenPage("recipe") end)
    local function reset(n,key)
        if closeMarkEditor then closeMarkEditor() end
        selected=n and n.id or nil; index=nil; pendingLink=nil; stagedItem=nil; confirmation=nil; activeItem=nil
        baseline=snapshot(n)
        context=n and n.context or (not n and key or nil)
        audience=n and S.Copy(n.audience) or nil
        scopeType=context and "character" or audience and audience.kind or (n and "global" or "character")
        dirtyScope=false
        titleBox:SetText(n and n.title or "")
        noteEditor.Reset(n and n.text or "")
    end
    resetDraft=function(key) reset(nil,key); refresh() end
    selectNote=function(n)
        reset(n); refresh()
    end
    local function activate(a,control)
        if a.kind=="location" then
            local provider,why=AC.Navigation.Go(a.destination); message((provider and provider..": " or "")..(why or ""))
        elseif a.kind=="recipe" then local _,why=R.Open(a); message(why)
        elseif IsShiftKeyDown and IsShiftKeyDown() and ChatEdit_InsertLink then ChatEdit_InsertLink(a.itemLink)
        else GameTooltip:SetOwner(control,"ANCHOR_RIGHT"); GameTooltip:SetHyperlink(a.itemLink); GameTooltip:Show() end
    end
    local function capture(nearby)
        local p,why=D.Capture(nearby)
        if not p then message(why); return end
        append({kind="location",name=(nearby and "Near "..p.name or p.name),destination=p})
    end
    button(editor,"Mark my location",15,-89,157,function() capture(false) end)
    button(editor,"Mark near NPC",177,-89,157,function() capture(true) end)
    button(editor,"Cancel route",339,-89,166,function()
        message(AC.Navigation.Cancel() and "AC route released; native pins can be cleared on the map." or "Could not release AC route.")
    end)
    local bookmarks={}
    local function part()
        local n=note(); return n and n.attachments and n.attachments[index]
    end
    for i=1,A.MAX do
        local b=button(editor,"",15+(i-1)*82,-117,79,function() end)
        b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b:SetScript("OnClick",function(self,mouse)
            local n=note(); local a=n and n.attachments and n.attachments[i]
            if not a then return end
            if closeMarkEditor then closeMarkEditor() end
            index=i; confirmation=nil; refresh()
            if mouse~="RightButton" then activate(a,self) end
        end)
        b:SetScript("OnEnter",function(self)
            local n=note(); local a=n and n.attachments and n.attachments[i]; if not a then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            if a.itemLink then GameTooltip:SetHyperlink(a.itemLink) else GameTooltip:SetText(plain(a.name)) end
            if a.destination then GameTooltip:AddLine(D.Describe(a.destination),1,1,1,true) end
            if a.discoveredBy then GameTooltip:AddLine("Saved by "..plain(a.discoveredBy),1,1,1,true) end
            if a.kind=="recipe" or a.kind=="vendor" then GameTooltip:AddLine(plain(a.profession),1,1,1,true) end
            if a.kind=="vendor" then
                GameTooltip:AddLine("Reminder: "..a.state.." | learned state unknown",1,.82,0,true)
                if a.price then GameTooltip:AddLine("Last observed price: "..a.price.." copper",1,1,1,true) end
                if a.stock then GameTooltip:AddLine("Last observed stock: "..(a.stock==-1 and "unlimited" or a.stock),1,1,1,true) end
                if a.pack then GameTooltip:AddLine("Last observed pack size: "..a.pack,1,1,1,true) end
                if a.observed and type(_G.date)=="function" then
                    local stamp=D.Read(_G.date,"%Y-%m-%d %H:%M",a.observed)
                    if stamp then GameTooltip:AddLine("Observed: "..plain(stamp),1,1,1,true) end
                end
            end
            GameTooltip:AddLine("Right-click selects without opening.",1,.82,0,true); GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        bookmarks[i]=b
    end
    local saveButton=button(editor,"Save note",15,-250,154,function() save() end)
    button(editor,"Discard draft",174,-250,154,function()
        if not canReplace("discard") then return end
        reset(note(),app.GetSelectedKey()); refresh(); message("Draft discarded.")
    end)
    local delete=button(editor,"Delete note",333,-250,172,function()
        if stagedItem then stagedItem=nil; refresh(); message("Staged item cleared; draft retained."); return end
        if pendingLink then pendingLink=nil; refresh(); message("Pending link removed; draft and item record retained."); return end
        local n=note(); if not n then return end
        if confirmation~="delete:"..n.id then confirmation="delete:"..n.id; message("Click Delete note again. Item records and protection remain."); return end
        local ok,err=E.Remove("notes",n.id)
        if ok then resetDraft(app.GetSelectedKey()) end
        message(ok and "Note deleted; linked item records retained." or err)
    end)
    local route=button(editor,"Navigate",15,-280,94,function()
        local a=part(); if a and a.destination then
            local provider,why=AC.Navigation.Go(a.destination); message((provider and provider..": " or "")..(why or ""))
        end
    end)
    local removeMark=button(editor,"Remove mark",114,-280,116,function()
        local a=part(); if not a then return end
        if confirmation~=a then confirmation=a; message("Click Remove mark again to remove only this bookmark."); return end
        local ok,err=E.RemoveNoteAttachment(selected,index,a); if closeMarkEditor then closeMarkEditor() end; index,confirmation=nil,nil; refresh(); message(ok and "Bookmark removed." or err)
    end)
    local complete=button(editor,"Complete",335,-280,82,function()
        local a=part(); if not a or a.kind~="vendor" then return end
        local state=a.state=="outstanding" and "completed" or "outstanding"
        local ok,err=E.SetVendorState(selected,index,a,state); refresh(); message(ok and "Reminder "..state.."." or err)
    end)
    local dismiss=button(editor,"Dismiss",422,-280,83,function()
        local a=part(); if not a or a.kind~="vendor" then return end
        local ok,err=E.SetVendorState(selected,index,a,"dismissed"); refresh(); message(ok and "Reminder dismissed." or err)
    end)
    local markEditor=CreateFrame("Frame",nil,editor)
    markEditor:SetPoint("TOPLEFT",15,-145); markEditor:SetSize(490,101); markEditor:Hide()
    local markName=input(markEditor,"ACWaypointName",60,0,429,200)
    label(markEditor,0,-4,58,20):SetText("Name")
    local markMap=input(markEditor,"ACWaypointMap",60,-29,85,12)
    local markX=input(markEditor,"ACWaypointX",191,-29,88,24)
    local markY=input(markEditor,"ACWaypointY",326,-29,88,24)
    label(markEditor,0,-33,57,18):SetText("Map ID")
    label(markEditor,153,-33,35,18):SetText("X %")
    label(markEditor,289,-33,35,18):SetText("Y %")
    local expectedMark,expectedNote,expectedIndex
    closeMarkEditor=function()
        markName:ClearFocus(); markMap:ClearFocus(); markX:ClearFocus(); markY:ClearFocus()
        markEditor:Hide(); scroll:Show()
        expectedMark,expectedNote,expectedIndex=nil,nil,nil
    end
    button(markEditor,"Save waypoint",0,-60,155,function()
        local ok,why=E.EditLocationBookmark(expectedNote,expectedIndex,expectedMark,
            markName:GetText(),markMap:GetText(),markX:GetText(),markY:GetText())
        if ok then closeMarkEditor(); refresh() end
        message(ok and "Waypoint updated. Click Navigate to start a route." or why)
    end)
    button(markEditor,"Cancel edit",161,-60,130,function() closeMarkEditor() end)
    local editMark=button(editor,"Edit mark",235,-280,95,function()
        local a=part()
        if not a or a.kind~="location" then return end
        noteBox:ClearFocus(); scroll:Hide()
        expectedMark,expectedNote,expectedIndex=a,selected,index
        markName:SetText(a.destination.name); markMap:SetText(tostring(a.destination.mapID))
        markX:SetText(tostring(a.destination.x*100)); markY:SetText(tostring(a.destination.y*100))
        markEditor:Show(); markName:SetFocus()
        message("Edit the location using map ID and percentages. Saved as a manually edited waypoint.")
    end)
    local itemLabel=label(editor,15,-314,74,20); itemLabel:SetText("ID / link")
    local itemBox=input(editor,"ACNoteBookmarkItem",90,-309,183,500)
    AC.NoteEditor.RegisterItemField(itemBox)
    local addItem=button(editor,"Add item / recipe",279,-309,226,function()
        local item=AC.Items.Identity(itemBox:GetText())
        if not item then message("Enter a valid item ID or link."); return end
        local a,_,classification=R.RecipeItem(item.itemLink)
        if a then
            -- Prefer actual merchant evidence when available, not the
            -- player's unrelated current position.
            for _,row in ipairs(R.MerchantItems()) do
                if row.itemID==item.itemID then a=R.VendorBookmark(row.index,row.itemKey) or a; break end
            end
            a.observed=a.observed or time()
        else item.kind,item.name="item",AC.Items.Name(item); a=item end
        if append(a) then
            itemBox:SetText(""); itemBox:ClearFocus()
            if classification=="unknown" then message("Item bookmark saved. Recipe classification unavailable; reopen item when data is cached.") end
        end
    end)
    addItem:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText("Automatically recognises recipe items when item data is available.")
        GameTooltip:AddLine("Shift-click a bag or vendor item into ID / link.",1,1,1,true); GameTooltip:Show()
    end)
    addItem:SetScript("OnLeave",function() GameTooltip:Hide() end)
    local inclusions=CreateFrame("Frame",nil,editor)
    inclusions:SetPoint("TOPLEFT",0,-337); inclusions:SetSize(520,89)
    local inclusionText=label(inclusions,15,0,160,18,"GameFontNormal")
    local manage=button(inclusions,"Manage items",182,-1,141,function() app.Exchange.OpenItems(context==currentKey() and "requests" or "outgoing") end)
    manage:SetSize(141,19)
    local suggest=button(inclusions,"Suggest from bags",326,-1,179,function()
        if pendingLink or stagedItem then message("Finish or clear the pending item first.");return end
        if context~=app.GetSelectedKey() or context==currentKey() then message("Select the recipient alt in the viewer first.");return end
        app.Exchange.OpenItems("outgoing",nil,true)
    end)
    suggest:SetSize(179,19)
    local itemSlots,linked={},{}
    local function characterItems()
        local rows={}
        if not context or context~=app.GetSelectedKey() then return rows end
        for _,kind in ipairs({"requests","outgoing","protected"}) do
            for _,r in ipairs(E.List(kind,context)) do
                rows[#rows+1]={kind=kind,record=r,pending=pendingLink and pendingLink.kind==kind and pendingLink.id==r.id}
            end
        end
        return rows
    end
    local itemPage=1
    local function revealSelected()
        if not activeItem then return end
        for i,entry in ipairs(characterItems()) do
            if entry.kind==activeItem.kind and entry.record.id==activeItem.id then itemPage=math.ceil(i/8); return end
        end
    end
    local function stage()
        if scopeType~="character" or not context then message("Select a character audience first."); return end
        if stagedItem or pendingLink then message("Finish or clear the pending item first."); return end
        local item,why=AC.Items.TakeCursor()
        if not item then message(why);return end
        stagedItem=item
        itemPage=math.max(1,math.ceil((#characterItems()+1)/8))
        refresh(); message("Choose Request, Send or Protect for this item. Nothing has been queued yet.")
    end
    for i=1,8 do
        local b=CreateFrame("Button",nil,inclusions)
        b:SetSize(36,36); b:SetPoint("TOPLEFT",58+(i-1)*43,-19)
        local bg=b:CreateTexture(nil,"BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(.12,.10,.08,1)
        b.icon=b:CreateTexture(nil,"ARTWORK"); b.icon:SetPoint("TOPLEFT",2,-2); b.icon:SetPoint("BOTTOMRIGHT",-2,2)
        b.mark=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); b.mark:SetPoint("BOTTOMRIGHT",-2,2)
        local glow=CreateFrame("Frame",nil,b)
        glow:SetAllPoints(); glow:EnableMouse(false)
        -- A crisp border, only for the explicitly selected item whose
        -- attached note is open. No extra mouse target or hover glow.
        for _,edge in ipairs({"TOP","BOTTOM","LEFT","RIGHT"}) do
            local line=glow:CreateTexture(nil,"OVERLAY",nil,6)
            line:SetPoint(edge,glow,edge)
            if edge=="TOP" or edge=="BOTTOM" then line:SetSize(36,2)
            else line:SetSize(2,36) end
            line:SetColorTexture(.3,1,.5,1)
        end
        glow:Hide(); b.noteGlow=glow
        b:SetScript("OnClick",function(self)
            local entry=self.entry
            if entry and entry.staged then message("Choose a purpose below, or clear the staged item.")
            elseif entry then
                if entry.record.noteID and app.Notes.OpenItem(entry.kind,entry.record.id) then
                    activeItem={kind=entry.kind,id=entry.record.id}; refresh()
                elseif not entry.record.noteID then activeItem=nil; app.Exchange.OpenItems(entry.kind,entry.record.id) end
            elseif GetCursorInfo and GetCursorInfo()=="item" then stage()
            else message("Drop an item here, or choose a purpose to browse existing records.") end
        end)
        b:SetScript("OnReceiveDrag",function(self)
            if self.entry then message("Use an empty slot.") else stage() end
        end)
        b:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            if self.entry then
                GameTooltip:SetHyperlink(self.entry.record.itemLink)
                GameTooltip:AddLine(self.entry.staged and "Staged only — choose item purpose" or ((self.entry.record.noteID and "Note attached · " or "")..self.entry.kind.." — click to review"),1,.82,0,true)
            else GameTooltip:SetText("Drop an item here, then choose a purpose") end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        itemSlots[i]=b
    end
    local itemPrev=button(inclusions,"<",15,-24,34,function() itemPage=math.max(1,itemPage-1); refresh() end)
    local itemNext=button(inclusions,">",410,-24,34,function() itemPage=itemPage+1; refresh() end)
    local function chooseItem(kind)
        if not context or scopeType~="character" then message("Choose a character audience first."); return end
        if pendingLink then message("Save or cancel the pending item link first.");return end
        local current=currentKey()
        if kind=="requests" and current~=context then message("Requests are created on the logged-in character. Select Self.");return end
        if kind=="outgoing" and (current==context or context~=app.GetSelectedKey()) then message("Select the different recipient alt in the viewer first.");return end
        if not stagedItem then
            if kind=="protected" and context~=app.GetSelectedKey() then message("Select the note's character in the viewer first.");return end
            app.Exchange.OpenItems(kind,nil,true);return
        end
        local item=stagedItem
        local record,why
        -- Link an existing matching record rather than silently incrementing
        -- its quantity. Changes to quantities still belong to the ledger.
        for _,r in ipairs(E.List(kind,context,kind=="outgoing" and current or nil)) do
            if r.itemID==item.itemID and (kind~="outgoing" or r.itemKey==item.itemKey) then record=r;break end
        end
        if record and record.noteID and record.noteID~=selected then message("Item already has a note. Open its inclusion to review.");return end
        if not record then
            if kind=="requests" then record,why=E.AddRequest(item,1)
            elseif kind=="outgoing" then record,why=E.AddOutgoing(context,item,1)
            else record,why=E.AddProtection(context,item,1) end
        end
        if not record then message(why or "Could not record item.");return end
        stagedItem=nil
        pendingLink={kind=kind,id=record.id,recipient=record.recipient}
        refresh(); message("Item recorded. Save its explanation with Attach note to item, or cancel the link.")
    end
    local requestButton=button(inclusions,"Request item",15,-61,158,function() chooseItem("requests") end)
    local sendButton=button(inclusions,"Send to alt",178,-61,158,function() chooseItem("outgoing") end)
    button(inclusions,"Protect item",341,-61,164,function() chooseItem("protected") end)

    -- List page: the selected character, matching group notes, global notes.
    -- All-notes and recipe-only filters keep old account-wide access.
    local listKey=label(list,15,-8,490,23,"GameFontNormal")
    local search=input(list,"ACNoteSearch",19,-34,245,100)
    local filter="selected"
    local filterBtn=button(list,"Relevant notes",274,-34,231,function()
        filter=({selected="all",all="selectedRecipe",selectedRecipe="selected"})[filter]
        refresh()
    end)
    local sections={}
    local blockHeights={character=118,group=100,global=89}
    local blockYs={character=-76,group=-216,global=-337}
    for _,kind in ipairs({"character","group","global"}) do
        local h=label(list,15,blockYs[kind]+19,490,18,"GameFontNormal")
        h:SetTextColor(kind=="global" and .3 or 1,kind=="global" and .9 or .82,kind=="global" and .5 or .2)
        local sc=CreateFrame("ScrollFrame","ACNoteList_"..kind,list,"UIPanelScrollFrameTemplate")
        sc:SetPoint("TOPLEFT",15,blockYs[kind]); sc:SetSize(468,blockHeights[kind])
        local content=CreateFrame("Frame",nil,sc); content:SetSize(468,blockHeights[kind]); sc:SetScrollChild(content)
        sections[kind]={heading=h,scroll=sc,content=content,rows={},height=blockHeights[kind]}
    end
    local function includesRecipe(n)
        for _,a in ipairs(n.attachments or {}) do
            if a.kind=="recipe" or (a.kind=="vendor" and a.state=="outstanding") then return true end
        end
        return false
    end
    local function drawList()
        local key=app.GetSelectedKey()
        local all=filter=="all"; local only=filter=="selectedRecipe"
        listKey:SetText(all and "All account notes" or "Notes for "..plain(ownCaption(key)))
        if all then listKey:SetTextColor(1,.82,.4) else listKey:SetTextColor(classColor(key)) end
        filterBtn:SetText(({selected="Relevant notes",all="Account overview",selectedRecipe="Recipe notes"})[filter])
        local query=(search:GetText() or ""):lower()
        local groups={character={},group={},global={}}
        for _,n in ipairs(E.List("notes")) do
            local section=S.Section(n,key,all)
            if section and (not only or includesRecipe(n)) and (query=="" or (heading(n).." "..n.text):lower():find(query,1,true)) then
                groups[section][#groups[section]+1]=n
            end
        end
        for kind,group in pairs(groups) do
            local section=sections[kind]
            local labelText=({character="Character notes",group="Group notes",global="Global notes"})[kind]
            section.heading:SetText(labelText.." ("..#group..")")
            if kind=="character" then
                if all then section.heading:SetTextColor(1,.82,.2) else section.heading:SetTextColor(classColor(key)) end
            end
            table.sort(group,function(a,b) local x,y=a.updated or 0,b.updated or 0; return x==y and a.id>b.id or x>y end)
            for i,n in ipairs(group) do
                local b=section.rows[i]
                if not b then
                    b=button(section.content,"",0,-(i-1)*26,465,function() end)
                    section.rows[i]=b
                    b:SetScript("OnClick",function(self)
                        local r=self.record
                        if not r then return end
                        if r.context and r.context~=app.GetSelectedKey() then message("Select "..r.context.." in the left window to edit this note."); return end
                        if selected~=r.id then
                            if not canReplace("select:"..r.id) then return end
                            selectNote(r)
                        elseif baseline and (r.text~=baseline.text or r.title~=baseline.title or r.context~=baseline.context or not S.Equal(r.audience,baseline.audience)) then
                            if not canReplace("select:"..r.id) then return end
                            selectNote(r)
                        end
                        app.Exchange.OpenPage("notes")
                    end)
                    b:SetScript("OnEnter",function(self)
                        local r=self.record;if not r then return end
                        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                        GameTooltip:SetText(plain(heading(r)))
                        GameTooltip:AddLine("By: "..plain(r.author).." | For: "..plain(r.context or S.Label(r.audience)),1,.82,0,true)
                        GameTooltip:AddLine(plain(r.text),1,1,1,true); GameTooltip:Show()
                    end)
                    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
                end
                b.record=n
                local prefix=kind=="group" and short(S.Label(n.audience),26)
                    or (all and kind=="character" and coloredName(n.context))
                b:SetText((prefix and prefix..": " or "")..short(heading(n),64)); b:Show()
            end
            for i=#group+1,#section.rows do section.rows[i].record=nil; section.rows[i]:Hide() end
            section.content:SetHeight(math.max(section.height,#group*26))
            section.scroll:SetVerticalScroll(math.min(section.scroll:GetVerticalScroll(),section.scroll:GetVerticalScrollRange()))
        end
    end
    search:SetScript("OnTextChanged",function() if view=="list" then drawList() end end)
    search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)

    -- Search a vendor catalogue independently of the merchant frame.
    -- The live merchant and learned views remain explicit alternatives.
    local recipeMode,recipePage,candidate="catalogue",1,nil
    local allProfessions=false
    local recipeTitle=label(recipes,15,-7,490,22,"GameFontNormal")
    local recipeSearch=input(recipes,"ACRecipeSearch",19,-34,299,100)
    local professionFilter=button(recipes,"Alt professions",326,-34,179,function()
        allProfessions=not allProfessions;candidate=nil;recipePage=1;refresh()
    end)
    local function setRecipeMode(mode) recipeMode=mode;candidate=nil;recipePage=1;refresh() end
    local catalogue=button(recipes,"Vendor catalogue",15,-64,160,function()
        R.RefreshCatalogue(); setRecipeMode("catalogue")
    end)
    local learned=button(recipes,"Learned recipes",180,-64,160,function() setRecipeMode("recipe") end)
    local vendor=button(recipes,"At vendor",345,-64,160,function() setRecipeMode("vendor") end)
    local recipeScope=label(recipes,15,-94,490,34)
    local recipeRows,recipeVisible={},{}
    for i=1,5 do
        local b=button(recipes,"",15,-129-(i-1)*39,490,function() end)
        b:SetSize(490,36)
        recipeRows[i]=b
        b:SetScript("OnClick",function() candidate=recipeVisible[i]; refresh() end)
        b:SetScript("OnEnter",function(self)
            local a=recipeVisible[i]; if not a then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            if a.itemLink then GameTooltip:SetHyperlink(a.itemLink) else GameTooltip:SetText(plain(a.name)) end
            if a.vendorName then
                GameTooltip:AddLine(plain(a.vendorName).." • "..plain(a.profession),1,.82,0,true)
                GameTooltip:AddLine(a.destination and plain(D.Describe(a.destination)) or "Location unknown",1,1,1,true)
                GameTooltip:AddLine("ForeverDB • learned status and stock not verified",.8,.8,.8,true)
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    local rp=button(recipes,"< Page",15,-329,90,function() recipePage=math.max(1,recipePage-1); refresh() end)
    local rn=button(recipes,"Page >",110,-329,90,function() recipePage=recipePage+1; refresh() end)
    local waypoint=button(recipes,"Waypoint",360,-329,145,function()
        if candidate and D.Valid(candidate.destination) then
            local provider,why=AC.Navigation.Go(candidate.destination)
            message((provider and provider..": " or "")..(why or ""))
        end
    end)
    local candidateText=label(recipes,15,-357,490,33)
    local function bookmarkCandidate()
        if not candidate then message("Select a recipe first."); return end
        if recipeMode=="catalogue" then return R.CatalogueBookmark(candidate)
        elseif recipeMode=="vendor" then return R.VendorBookmark(candidate.index,candidate.itemKey)
        else return R.Bookmark(candidate.recipeID) end
    end
    local createRecipe=button(recipes,"Save as new note",15,-391,238,function()
        if not candidate or not canReplace("newRecipe") then return end
        local a,why=bookmarkCandidate()
        if not a then message(why or "Recipe unavailable."); return end
        local key=app.GetSelectedKey()
        if not key then message("Select a character in the left window.");return end
        -- Recipe discovery is for the selected alt, not an unrelated draft audience.
        local body=(a.kind=="vendor" and "Buy " or "Recipe: ")..a.name
        if candidate.vendorName then body=body.." from "..candidate.vendorName end
        local saved,err=E.SaveNote(nil,body,a.name,key,nil,nil,nil,nil,a)
        if saved then selectNote(saved); app.Exchange.OpenPage("notes"); message("Recipe note saved.") else message(err) end
    end)
    local addRecipe=button(recipes,"Add to current note",263,-391,242,function()
        local a,why=bookmarkCandidate()
        if not a then message(why or "Recipe unavailable."); return end
        if append(a) then app.Exchange.OpenPage("notes") end
    end)
    local function drawRecipes()
        local key=app.GetSelectedKey()
        local values,why
        if recipeMode=="catalogue" then values,why=R.Catalogue()
        elseif recipeMode=="vendor" then values,why=R.MerchantItems()
        elseif key==currentKey() then values,why=R.Known()
        else values,why={},"Learned recipes are available only for your logged-in character." end
        local _,hasProfessions=R.ProfessionMatch({},key)
        local filterProfession=recipeMode=="catalogue" and hasProfessions and not allProfessions
        local query=(recipeSearch:GetText() or ""):lower()
        local filtered={}
        for _,r in ipairs(values or {}) do
            local haystack=table.concat({r.name,r.profession or "",r.vendorName or "",r.destination and r.destination.zone or ""}," "):lower()
            if (not filterProfession or R.ProfessionMatch(r,key)) and haystack:find(query,1,true) then filtered[#filtered+1]=r end
        end
        local pages=math.max(1,math.ceil(#filtered/5)); recipePage=math.min(pages,recipePage)
        recipeTitle:SetText(plain(ownCaption(key)).." • "..#filtered.." results | "..recipePage.."/"..pages)
        recipeTitle:SetTextColor(classColor(key))
        professionFilter:SetText(allProfessions and "All professions" or "Alt professions")
        allow(professionFilter,recipeMode=="catalogue" and hasProfessions)
        recipeScope:SetText(why and plain(why) or recipeMode=="catalogue" and ("ForeverDB • "..(filterProfession and "Selected alt professions" or "All professions")..(not hasProfessions and " (no saved profession skills)" or "").."\nSelect a recipe/vendor to navigate or save a reminder.")
            or recipeMode=="vendor" and "Recipes sold by the open merchant. Save for the selected character."
            or "Learned recipes in your own open profession.")
        recipeVisible={}
        local found=false
        for i,b in ipairs(recipeRows) do
            local r=filtered[(recipePage-1)*5+i]; recipeVisible[i]=r
            if r then
                if candidate==r or (candidate and recipeMode=="recipe" and r.recipeID==candidate.recipeID)
                    or (candidate and recipeMode=="vendor" and r.index==candidate.index and r.itemKey==candidate.itemKey) then
                    candidate=r;found=true
                end
                local detail=r.vendorName and (short(r.vendorName,32).." • "..short(r.destination and (r.destination.zone or ("Map "..r.destination.mapID)) or "Location unknown",28)) or plain(r.profession)
                b:SetText((candidate==r and "✓ " or "")..short(r.name,58).."\n"..detail)
                b:Show()
            else b:Hide() end
        end
        -- Noncatalogue sources return fresh objects every refresh. Rebind only
        -- identical, still-visible live recipe or merchant identity.
        if candidate and not found and recipeMode~="catalogue" then
            for _,r in ipairs(recipeVisible) do
                if recipeMode=="recipe" and r.recipeID==candidate.recipeID or recipeMode=="vendor" and r.index==candidate.index and r.itemKey==candidate.itemKey then
                    candidate=r; found=true; break
                end
            end
        end
        if not found then candidate=nil end
        local selectedText
        if candidate then
            local dest=candidate.destination
            selectedText=dest and D.Describe(dest).." • "..(candidate.faction or "faction unknown") or candidate.name
        elseif why then selectedText=why
        elseif #filtered==0 then selectedText="No matches. Clear search or try All professions."
        else selectedText="Choose a recipe to see its details." end
        candidateText:SetText(plain(selectedText))
        allow(rp,recipePage>1); allow(rn,recipePage<pages); allow(createRecipe,candidate); allow(addRecipe,candidate)
        allow(waypoint,candidate and D.Valid(candidate.destination))
        catalogue:SetText(recipeMode=="catalogue" and "Refresh catalogue" or "Vendor catalogue")
        allow(catalogue,true); allow(learned,true); allow(vendor,true)
    end
    recipeSearch:SetScript("OnTextChanged",function() candidate=nil; recipePage=1; if view=="recipe" then drawRecipes() end end)
    recipeSearch:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)

    refresh=function()
        local n=note()
        if n and not isDirty() and baseline and (n.text~=baseline.text or n.title~=baseline.title or n.context~=baseline.context or not S.Equal(n.audience,baseline.audience)) then reset(n) end
        if view=="list" then drawList(); return elseif view=="recipe" then drawRecipes(); return elseif view~="notes" then return end
        local meta=context and AC.Metadata.Get(context)
        local armor=context and S.ArmorTier(context)
        identity:SetText(context and (plain(ownCaption(context))..(meta and meta.level and (" · Lv "..meta.level) or "")..(armor and (" · "..armor) or "")) or plain(scopeType=="global" and "Global note" or S.Label(audience)))
        identity:SetTextColor(classColor(context))
        UIDropDownMenu_SetText(audienceDD,scopeType=="character" and "Selected character" or scopeLabel())
        if scopeType=="global" then groupDD:Hide(); green:Show()
        elseif scopeType=="character" then groupDD:Hide(); green:Hide()
        else groupDD:Show(); green:Hide(); UIDropDownMenu_SetText(groupDD,S.Label(audience)) end
        local a=part()
        for i,b in ipairs(bookmarks) do
            local v=n and n.attachments and n.attachments[i]
            if v then
                local name=v.kind=="location" and (v.destination.method=="nearby" and "NPC" or "Map") or v.kind=="recipe" and "Recipe" or v.kind=="vendor" and "Vendor" or "Item"
                b:SetText((i==index and "* " or "")..name); b:Show()
            else b:Hide() end
        end
        allow(route,a and a.destination); allow(removeMark,a); allow(editMark,a and a.kind=="location"); allow(complete,a and a.kind=="vendor"); allow(dismiss,a and a.kind=="vendor")
        complete:SetText(a and a.kind=="vendor" and a.state~="outstanding" and "Reopen" or "Complete")
        delete:SetText(stagedItem and "Clear staged item" or pendingLink and "Cancel item link" or "Delete note"); allow(delete,n or pendingLink or stagedItem); saveButton:SetText(pendingLink and "Attach note to item" or "Save note")
        if scopeType~="character" then inclusions:Hide() else
            inclusions:Show()
            linked=characterItems()
            if stagedItem then linked[#linked+1]={kind="staged",record=stagedItem,staged=true} end
            allow(requestButton,context and context==currentKey() and not pendingLink)
            allow(sendButton,context and context~=currentKey() and context==app.GetSelectedKey() and not pendingLink)
            allow(suggest,context and context==app.GetSelectedKey() and context~=currentKey() and not pendingLink and not stagedItem and app.Upgrades and app.Upgrades.GetMode()=="bag")
            local pages=math.max(1,math.ceil((#linked+1)/8)); itemPage=math.min(itemPage,pages)
            inclusionText:SetText("Inclusions ("..#linked..")"..(pendingLink and " *" or ""))
            for i,b in ipairs(itemSlots) do
                local entry=linked[(itemPage-1)*8+i]; b.entry=entry
                if entry then b.icon:SetTexture(AC.Items.Icon(entry.record)); b.icon:Show(); b.mark:SetText((entry.pending or entry.staged) and "*" or tostring(entry.record.quantity)); b.mark:SetTextColor(entry.kind=="protected" and 1 or .5,entry.kind=="protected" and .35 or 1,entry.kind=="outgoing" and 1 or .5)
                else b.icon:Hide(); b.mark:SetText("+") end
                if entry and activeItem and selected and entry.record.noteID==selected
                    and entry.kind==activeItem.kind and entry.record.id==activeItem.id then b.noteGlow:Show()
                else b.noteGlow:Hide() end
            end
            allow(itemPrev,itemPage>1); allow(itemNext,itemPage<pages)
        end
    end
    save=function(attachment)
        if stagedItem then message("Choose the staged item purpose or clear it before saving."); return nil end
        if scopeType=="character" and (not context or context~=app.GetSelectedKey()) then message("Select the note character in the left window.");return nil end
        local body=noteBox:GetText()
        if attachment and not selected and (not body or not body:match("%S")) then body=attachment.name end
        local linkedSelection=pendingLink or activeItem
        local n,err=E.SaveNote(selected,body,titleBox:GetText(),scopeType=="character" and context or nil,audience,
            pendingLink and pendingLink.kind,pendingLink and pendingLink.id,baseline,attachment)
        if not n then message(err); return nil end
        reset(n); activeItem=linkedSelection; revealSelected(); clearFocus(); refresh(); message(attachment and "Bookmark saved." or "Note saved.")
        return n
    end
    append=function(a,why)
        if not a then message(why or "Invalid bookmark."); return nil end
        local n=note()
        if n then
            if dirtyScope or pendingLink then message("Save the note audience/item link before adding a bookmark."); return nil end
            local ok,err=E.AddNoteAttachment(n.id,a)
            if ok then index=#ok.attachments end
            confirmation=nil; refresh(); message(ok and "Bookmark saved." or err); return ok
        end
        return save(a)
    end
    local api={Frame=shell,Content=frame,Title=app.Exchange.Title,Message=message,IsDirty=isDirty,Refresh=refresh}
    function api.NewNote()
        app.Exchange.OpenPage("notes")
        if not canReplace("new") then return false end
        resetDraft(app.GetSelectedKey()); noteBox:SetFocus(); return true
    end
    function api.HasStagedItem() return stagedItem~=nil end
    function api.RequestItem() chooseItem("requests") end
    function api.ClearFocus() clearFocus(); itemBox:ClearFocus(); search:ClearFocus(); recipeSearch:ClearFocus() end
    function api.SetPage(page)
        api.ClearFocus()
        if closeMarkEditor then closeMarkEditor() end
        view=page
        if page=="items" then frame:Hide(); return end
        frame:Show()
        if page=="notes" then editor:Show() else editor:Hide() end
        if page=="list" then list:Show() else list:Hide() end
        if page=="recipe" then recipes:Show() else recipes:Hide() end
        if not selected and not isDirty() then context=app.GetSelectedKey(); scopeType="character" end
        refresh()
    end
    function api.Open(noteID,vendorMode)
        if not app.Frame:IsShown() then app.Frame:Show() end
        if noteID then
            local n=E.Get("notes",noteID)
            if not n then message("Note no longer exists."); return false end
            if n.context and n.context~=app.GetSelectedKey() then app.Exchange.OpenPage("list"); message("Select "..n.context.." in the left window to edit this note."); return false end
            if selected~=noteID and not canReplace("open:"..noteID) then app.Exchange.OpenPage("notes"); return false end
            if selected~=noteID then selectNote(n) end
        end
        if vendorMode then recipeMode,recipePage,candidate="vendor",1,nil end
        app.Exchange.OpenPage(vendorMode and "recipe" or "notes")
        return true
    end
    function api.OpenItem(kind,id,attach)
        local record=E.Get(kind,id)
        if not record then return false end
        if record.recipient~=app.GetSelectedKey() then app.Exchange.OpenPage("notes"); message("Select "..record.recipient.." in the left window first."); return false end
        if attach then
            if stagedItem or (pendingLink and (pendingLink.kind~=kind or pendingLink.id~=id)) then
                app.Exchange.OpenPage("notes"); message("Save or clear the pending item first."); return false
            end
            if context~=record.recipient or scopeType~="character" then
                app.Exchange.OpenPage("notes"); message("Item belongs to another character; draft retained."); return false
            end
            if record.noteID and record.noteID~=selected then
                app.Exchange.OpenPage("notes"); message("Item already has a note. Open it from the ledger instead."); return false
            end
            pendingLink={kind=kind,id=id,recipient=record.recipient}
        elseif record.noteID then
            if not api.Open(record.noteID) then return false end
            activeItem={kind=kind,id=id}; revealSelected(); refresh(); return true
        else
            if not canReplace("item:"..id) then app.Exchange.OpenPage("notes"); return false end
            reset(nil,record.recipient); titleBox:SetText(AC.Items.Name(record):sub(1,100))
            if record.note then noteBox:SetText(record.note) end
            pendingLink={kind=kind,id=id,recipient=record.recipient}
        end
        app.Exchange.OpenPage("notes"); refresh(); message("Review the explanation, then Attach note to item.")
        return true
    end
    function api.Toggle()
        if shell:IsShown() and app.Frame:IsShown() and (view=="notes" or view=="list" or view=="recipe") then shell:Hide()
        else api.Open() end
    end
    frame:HookScript("OnHide",function() api.ClearFocus(); closeMarkEditor() end)
    E.Subscribe(function() if frame:IsVisible() then refresh() end end)
    app.SubscribeSelectionChanged(function(key,previous)
        candidate=nil; recipePage=1; itemPage=1; allProfessions=false
        filter="selected"
        if scopeType=="character" and context~=key then
            clearFocus()
            if context and isDirty() then
                drafts[context]={selected=selected,baseline=baseline,title=titleBox:GetText(),body=noteBox:GetText(),
                    dirtyScope=dirtyScope,pendingLink=pendingLink,stagedItem=stagedItem,index=index}
            end
            reset(nil,key)
            local draft=key and drafts[key]
            if draft then
                drafts[key]=nil
                selected,baseline,dirtyScope,pendingLink,stagedItem,index=draft.selected,draft.baseline,draft.dirtyScope,draft.pendingLink,draft.stagedItem,draft.index
                noteEditor.Reset(baseline and baseline.text or "")
                noteBox:SetText(draft.body); titleBox:SetText(draft.title)
                message("Unsaved draft restored for "..key..".")
            elseif previous and drafts[previous] then message("Unsaved draft kept for "..previous..". Select them again to continue.")
            else message("") end
        end
        search:SetText(""); recipeSearch:SetText("")
        if frame:IsVisible() then refresh() end
    end)
    local events=CreateFrame("Frame")
    for _,event in ipairs({"MERCHANT_SHOW","MERCHANT_CLOSED","MERCHANT_UPDATE","TRADE_SKILL_LIST_UPDATE","TRADE_SKILL_CLOSE"}) do pcall(events.RegisterEvent,events,event) end
    local vendorButton
    events:SetScript("OnEvent",function(_,event)
        if event=="MERCHANT_SHOW" and _G.MerchantFrame then
            if not vendorButton then
                vendorButton=CreateFrame("Button",nil,MerchantFrame,"UIPanelButtonTemplate")
                vendorButton:SetSize(152,23); vendorButton:SetClampedToScreen(true); vendorButton:SetPoint("TOPLEFT",MerchantFrame,"BOTTOMLEFT",0,-4)
                vendorButton:SetText("AC: Save vendor recipe")
                vendorButton:SetScript("OnClick",function() api.Open(nil,true) end)
            end
            vendorButton:Show()
        elseif event=="MERCHANT_CLOSED" and vendorButton then vendorButton:Hide() end
        if frame:IsVisible() and view=="recipe" then candidate=nil; refresh() end
    end)
    reset(nil,app.GetSelectedKey())
    return api
end
