-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local _,AC=...
AC.AdventureNotes={}
local E,A,D,R=AC.Exchange,AC.NoteAttachments,AC.Destinations,AC.AdventureRecipes
local function plain(value) return (tostring(value or ""):gsub("|","||")) end
local function label(parent,x,y,w,h)
    local l=parent:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    l:SetPoint("TOPLEFT",x,y); l:SetWidth(w); l:SetHeight(h); l:SetJustifyH("LEFT")
    l:SetJustifyV("TOP"); l:SetWordWrap(true); return l
end
local function button(parent,text,x,y,w,click)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetSize(w,24); b:SetPoint("TOPLEFT",x,y); b:SetText(text); b:SetScript("OnClick",click)
    return b
end
local function allow(b,yes) if yes then b:Enable() else b:Disable() end end

function AC.AdventureNotes.Create(app)
    local frame=CreateFrame("Frame","ACAdventureNotesFrame",UIParent,"BasicFrameTemplateWithInset")
    frame:SetSize(640,545); frame:SetPoint("CENTER"); frame:SetClampedToScreen(true)
    frame:SetMovable(true); frame:EnableMouse(true); frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart",function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
    frame:Hide(); tinsert(UISpecialFrames,"ACAdventureNotesFrame")
    local title=label(frame,15,-7,590,20); title:SetText("Adventure Notes")
    local status=label(frame,15,-486,610,53); status:SetTextColor(1,0.82,0)
    local leftTitle=label(frame,15,-63,185,30)
    local context=label(frame,220,-63,405,30)
    local scopeText=label(frame,220,-107,405,28)
    local details=label(frame,220,-167,405,53)
    local candidateText=label(frame,15,-395,185,34)
    local searchBox=CreateFrame("EditBox",nil,frame,"InputBoxTemplate")
    searchBox:SetPoint("TOPLEFT",20,-365); searchBox:SetSize(180,23)
    searchBox:SetMaxLetters(80); searchBox:SetAutoFocus(false); searchBox:SetFontObject("GameFontHighlight")
    searchBox:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    local scope,selected,index,candidate=nil,nil,nil,nil
    local mode,filter,page= "notes","all",1
    local confirmation
    local refresh,selectNote
    local rows,bookmarks,visible={},{},{}
    local function message(s) status:SetText(plain(s)) end
    local scroll,noteBox,noteEditor=AC.NoteEditor.Create(frame,"ACAdventureNotesScroll",385,91)
    scroll:SetPoint("TOPLEFT",222,-236)

    local itemBox=CreateFrame("EditBox",nil,frame,"InputBoxTemplate")
    itemBox:SetPoint("TOPLEFT",225,-405); itemBox:SetSize(200,25)
    itemBox:SetAutoFocus(false); itemBox:SetMaxLetters(500); itemBox:SetFontObject("GameFontHighlight")
    itemBox:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    local function note() return selected and E.Get("notes",selected) end
    local function selectedAttachment()
        local n=note()
        return n and n.attachments and n.attachments[index]
    end
    local function changeMode(nextMode)
        mode,page,candidate,confirmation=nextMode,1,nil,nil; searchBox:SetText(""); refresh(false)
    end
    local function newDraft()
        selected,index,confirmation=nil,nil,nil
        noteEditor.Reset("")
        refresh(false)
    end
    button(frame,"New note",15,-30,90,function() mode="notes"; newDraft(); noteBox:SetFocus() end)
    local filterBtn=button(frame,"All notes",110,-30,110,function()
        filter=filter=="all" and "current" or filter=="current" and "selected"
            or filter=="selected" and "currentRecipe" or filter=="currentRecipe" and "selectedRecipe" or "all"
        mode,page,candidate="notes",1,nil; refresh(false)
    end)
    button(frame,"Learned recipes",225,-30,125,function() changeMode("recipe") end)
    button(frame,"Vendor recipes",355,-30,130,function() changeMode("vendor") end)
    button(frame,"Refresh",490,-30,135,function() confirmation=nil; refresh(false) end)
    local function adjustScope(delta)
        local keys={false}
        for key in pairs(AC.Syndicator.GetCharacters()) do if type(key)=="string" then keys[#keys+1]=key end end
        table.sort(keys,function(a,b) if not a then return b~=false elseif not b then return false end return a<b end)
        local at=1
        for i,k in ipairs(keys) do if (k or nil)==scope then at=i; break end end
        scope=keys[(at-1+delta)%#keys+1] or nil
        confirmation=nil; refresh(false)
    end
    button(frame,"< Alt",220,-84,72,function() adjustScope(-1) end)
    button(frame,"Alt >",297,-84,72,function() adjustScope(1) end)
    button(frame,"Assign scope",374,-84,115,function()
        if not note() then message("Save the note first; scope is used when creating it."); return end
        local ok,err=E.SetNoteContext(selected,scope); refresh(false); message(ok and "Note scope saved." or err)
    end)
    button(frame,"All alts",494,-84,130,function() scope=nil; refresh(false) end)
    local function activate(a,control)
        if a.kind=="location" then
            local provider,why=AC.Navigation.Go(a.destination); message((provider and provider..": " or "")..why)
        elseif a.kind=="recipe" then
            local _,why=R.Open(a); message(why)
        else
            if IsShiftKeyDown and IsShiftKeyDown() and ChatEdit_InsertLink then ChatEdit_InsertLink(a.itemLink)
            else GameTooltip:SetOwner(control,"ANCHOR_RIGHT"); GameTooltip:SetHyperlink(a.itemLink); GameTooltip:Show() end
        end
    end
    for i=1,A.MAX do
        local b=button(frame,"",220+(i-1)*67,-137,64,function() end)
        b:SetScript("OnClick",function(self,mouse)
            local n=note()
            local a=n and n.attachments and n.attachments[i]
            if not a then return end
            index,confirmation=i,nil; refresh(false)
            -- Right-click selects only (for remove/state/navigation controls).
            if mouse~="RightButton" then activate(a,self) end
        end)
        b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b.icon=b:CreateTexture(nil,"ARTWORK")
        b.icon:SetSize(14,14); b.icon:SetPoint("TOPLEFT",2,-4)
        b:SetScript("OnEnter",function(self)
            local n=note(); local a=n and n.attachments and n.attachments[i]
            if not a then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            if a.kind=="vendor" or a.kind=="item" then GameTooltip:SetHyperlink(a.itemLink)
            else GameTooltip:SetText(a.name) end
            if a.destination then GameTooltip:AddLine(D.Describe(a.destination),1,1,1,true) end
            if a.discoveredBy then GameTooltip:AddLine("Saved by "..plain(a.discoveredBy),1,1,1,true) end
            if a.kind=="vendor" then
                GameTooltip:AddLine("Profession: "..plain(a.profession).."; learned state unknown",1,1,1,true)
                if a.price then GameTooltip:AddLine("Last observed price: "..a.price.." copper",1,1,1,true) end
                if a.stock then GameTooltip:AddLine("Last observed stock: "..(a.stock==-1 and "unlimited" or a.stock),1,1,1,true) end
                if a.pack then GameTooltip:AddLine("Last observed pack size: "..a.pack,1,1,1,true) end
                if a.observed and type(_G.date)=="function" then
                    local stamp=D.Read(_G.date,"%Y-%m-%d %H:%M",a.observed)
                    if stamp then GameTooltip:AddLine("Observed: "..plain(stamp),1,1,1,true) end
                end
            end
            GameTooltip:AddLine("Right-click selects bookmark without opening.",1,.82,0,true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        bookmarks[i]=b
    end
    local route=button(frame,"Navigate",220,-207,93,function()
        local a=selectedAttachment(); if not a or not a.destination then return end
        local provider,why=AC.Navigation.Go(a.destination); message((provider and provider..": " or "")..why)
    end)
    local removeAttachment=button(frame,"Remove mark",318,-207,110,function()
        local a=selectedAttachment(); if not a then return end
        if confirmation~=a then confirmation=a; message("Click Remove mark again to remove only this bookmark."); return end
        local n=note(); confirmation=nil
        local ok,err=E.RemoveNoteAttachment(n.id,index,a); index=nil
        refresh(false); message(ok and "Bookmark removed." or err)
    end)
    local stateBtn=button(frame,"Complete",433,-207,95,function()
        local a=selectedAttachment()
        if not a or a.kind~="vendor" then return end
        local state=a.state=="outstanding" and "completed" or "outstanding"
        local ok,err=E.SetVendorState(selected,index,a,state); refresh(false); message(ok and "Reminder "..state.."." or err)
    end)
    local dismiss=button(frame,"Dismiss",533,-207,91,function()
        local a=selectedAttachment()
        if not a or a.kind~="vendor" then return end
        local ok,err=E.SetVendorState(selected,index,a,"dismissed"); refresh(false); message(ok and "Reminder dismissed." or err)
    end)
    button(frame,"Save note",220,-333,110,function()
        local text=noteBox:GetText()
        local ok,err
        local n=note()
        if n then
            if not noteEditor.CanSave(n.text) then
                message("Note changed in the other window. Copy your draft, then select the note again.")
                return
            end
            ok,err=E.EditNote(selected,text)
        else ok,err=E.AddNote(text,scope) end
        if ok then selected=ok.id; index=nil; noteEditor.Reset(ok.text); noteBox:ClearFocus() end
        refresh(false); message(ok and "Note saved." or err)
    end)
    button(frame,"Delete note",335,-333,112,function()
        local n=note(); if not n then return end
        if confirmation~=n then confirmation=n; message("Click Delete note again to delete the note and its bookmarks."); return end
        confirmation=nil
        local ok,err=E.Remove("notes",n.id)
        if ok then newDraft() end
        refresh(false); message(ok and "Note deleted." or err)
    end)

    local function append(a,why)
        if not a then message(why); return end
        local n=note()
        local ok,err
        if n then
            if scope~=n.context then message("Assign the chosen scope first, or save as a new note."); return end
            ok,err=E.AddNoteAttachment(n.id,a)
        else
            local text=noteBox:GetText()
            if type(text)~="string" or not text:match("%S") then text=a.name end
            ok,err=E.AddNote(text,scope,a)
        end
        if ok then selected=ok.id; index=#(ok.attachments or {}); if not n then noteEditor.Reset(ok.text) end; scope=ok.context end
        confirmation=nil; refresh(false); message(ok and "Bookmark saved." or err)
    end
    local function capture(nearby)
        local p,why=D.Capture(nearby)
        if not p then message(why); return end
        append({kind="location",name=(nearby and "Near "..p.name or p.name),destination=p})
    end
    button(frame,"Mark my location",220,-366,140,function() capture(false) end)
    button(frame,"Mark near NPC",365,-366,140,function() capture(true) end)
    button(frame,"Cancel route",510,-366,114,function()
        message(AC.Navigation.Cancel() and "AC route released; native pins can be cleared on the map." or "Could not release AC route.")
    end)
    button(frame,"Recipe item",430,-405,95,function()
        local a,why=R.RecipeItem(itemBox:GetText())
        if a then
            a.destination=D.Capture(true)
            a.observed=time()
        end
        append(a,why)
    end)
    button(frame,"Item",530,-405,94,function()
        local item=AC.Items.Identity(itemBox:GetText())
        if not item then message("Enter a valid item ID or link."); return end
        item.kind,item.name="item",AC.Items.Name(item)
        append(item)
    end)
    local help=label(frame,220,-435,405,47)
    help:SetText("Item ID/link: use Recipe item for a manual vendor reminder. Choose an alt or all alts. Near NPC records your location, not exact NPC coordinates.")
    for i=1,8 do
        local b=button(frame,"",15,-94-(i-1)*29,185,function() end)
        b:SetScript("OnClick",function()
            local value=visible[i]
            if not value then return end
            confirmation=nil
            if mode=="notes" then selectNote(value)
            else candidate=value; refresh(false) end
        end)
        b:SetScript("OnEnter",function(self)
            local value=visible[i]; if not value then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            if mode=="vendor" then GameTooltip:SetHyperlink(value.itemLink)
            else GameTooltip:SetText(plain(mode=="notes" and value.text or value.name)) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        rows[i]=b
    end
    local prev=button(frame,"< Page",15,-330,90,function() page=math.max(1,page-1); refresh(false) end)
    local nextp=button(frame,"Page >",110,-330,90,function() page=page+1; refresh(false) end)
    local function saveCandidate(asNew)
        if not candidate then message("Select a recipe first."); return end
        local a,err
        if mode=="vendor" then a,err=R.VendorBookmark(candidate.index,candidate.itemKey)
        elseif mode=="recipe" then a,err=R.Bookmark(candidate.recipeID) end
        if not a then message(err or "Recipe no longer available."); return end
        if asNew then
            local n,why=E.AddNote((a.kind=="vendor" and "Buy " or "Recipe: ")..a.name,scope,a)
            if n then mode,page,candidate="notes",1,nil; selectNote(n); message("Recipe note saved.")
            else message(why) end
        else append(a) end
    end
    local createRecipe=button(frame,"Save as new note",15,-431,185,function() saveCandidate(true) end)
    local addRecipe=button(frame,"Add to selected note",15,-458,185,function() saveCandidate(false) end)

    selectNote=function(n)
        selected,index,scope,confirmation=n.id,nil,n.context,nil
        noteEditor.Reset(n.text); refresh(false)
    end
    refresh=function(resetText)
        local n=note()
        if selected and not n then selected,index=nil,nil end
        noteEditor.Sync(n and n.text or "")
        local lists,why={},nil
        if mode=="vendor" then lists,why=R.MerchantItems()
        elseif mode=="recipe" then lists,why=R.Known()
        else
            local currentFilter=filter=="current" or filter=="currentRecipe"
            local selectedFilter=filter=="selected" or filter=="selectedRecipe"
            local key=currentFilter and AC.Characters.GetCurrentKey() or selectedFilter and app.GetSelectedKey()
            local recipeOnly=filter=="currentRecipe" or filter=="selectedRecipe"
            for _,r in ipairs(E.List("notes")) do
                local hasRecipe=false
                for _,part in ipairs(r.attachments or {}) do
                    if part.kind=="recipe" or (part.kind=="vendor" and part.state=="outstanding") then hasRecipe=true; break end
                end
                if (filter=="all" or not r.context or (key and r.context==key)) and (not recipeOnly or hasRecipe) then
                    lists[#lists+1]=r
                end
            end
        end
        local query=(searchBox:GetText() or ""):lower():match("^%s*(.-)%s*$")
        if query and query~="" then
            local matching={}
            for _,value in ipairs(lists) do
                local text=mode=="notes" and value.text or value.name
                if type(text)=="string" and text:lower():find(query,1,true) then matching[#matching+1]=value end
            end
            lists=matching
        end
        local pages=math.max(1,math.ceil(#lists/8)); page=math.min(page,pages)
        leftTitle:SetText((mode=="notes" and "Notes" or mode=="recipe" and "Learned recipes" or "Vendor recipe items").." | "..page.."/"..pages)
        filterBtn:SetText(({all="All notes",current="My alt notes",selected="Selected alt",currentRecipe="My recipes",selectedRecipe="Alt recipes"})[filter])
        context:SetText(n and ("By: "..plain(n.author).." | For: "..plain(n.context or "All alts")) or "New note")
        scopeText:SetText("Assign to: "..plain(scope or "All alts")..(candidate and mode=="vendor" and scope and (" — "..plain(R.Suggest(candidate,scope))) or ""))
        local a=selectedAttachment()
        details:SetText(a and (plain(a.name)..(a.kind=="vendor" and (" ["..a.state.."] | "..plain(a.profession)) or "")
            ..(a.destination and ("\n"..plain(D.Describe(a.destination))) or a.kind=="recipe" and ("\n"..plain(a.profession)) or "")) or "Select a bookmark; right-click selects without opening.")
        for i,b in ipairs(bookmarks) do
            local part=n and n.attachments and n.attachments[i]
            if part then
                local name=part.kind=="location" and (part.destination.method=="nearby" and "NPC" or "Map")
                    or part.kind=="vendor" and "Vendor" or part.kind=="recipe" and "Recipe" or "Item"
                local texture=part.icon or ((part.kind=="vendor" or part.kind=="item") and AC.Items.Icon(part))
                    or (part.kind=="location" and "Interface\\Icons\\INV_Misc_Map_01") or "Interface\\Icons\\INV_Misc_Note_01"
                b.icon:SetTexture(texture)
                b:SetText((i==index and "*" or "")..name); b:Show()
            else b:Hide() end
        end
        allow(route,a and a.destination); allow(removeAttachment,a); allow(stateBtn,a and a.kind=="vendor")
        stateBtn:SetText(a and a.kind=="vendor" and a.state~="outstanding" and "Reopen" or "Complete")
        allow(dismiss,a and a.kind=="vendor" and a.state~="dismissed")
        visible={}
        for i,b in ipairs(rows) do
            local value=lists[(page-1)*8+i]; visible[i]=value
            local caption
            if value then
                if mode=="notes" then
                    local count=0
                    for _,part in ipairs(value.attachments or {}) do if part.kind=="vendor" and part.state=="outstanding" then count=count+1 end end
                    caption=(value.id==selected and "* " or "")..(count>0 and ("["..count.."] ") or "")..plain(value.text):sub(1,27):gsub("[\r\n]"," ")
                else caption=(candidate and (mode=="vendor" and value.index==candidate.index or mode=="recipe" and value.recipeID==candidate.recipeID) and "* " or "")..plain(value.name):sub(1,28) end
                b:SetText(caption); b:Show()
            else b:Hide() end
        end
        allow(prev,page>1); allow(nextp,page<pages)
        if mode=="notes" then candidateText:SetText("[".."number] = outstanding vendor reminders"); createRecipe:Hide(); addRecipe:Hide()
        else
            candidateText:SetText(candidate and plain(candidate.name) or plain(why or "Choose a recipe."))
            createRecipe:Show(); addRecipe:Show(); allow(createRecipe,candidate); allow(addRecipe,candidate and n and scope==n.context)
        end
        if resetText and n then noteEditor.Reset(n.text) end
    end
    searchBox:SetScript("OnTextChanged",function() page,candidate,confirmation=1,nil,nil; if frame:IsShown() then refresh(false) end end)
    searchBox:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    searchBox:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); GameTooltip:SetText("Filter notes or recipes by name/text"); GameTooltip:Show()
    end)
    searchBox:SetScript("OnLeave",function() GameTooltip:Hide() end)
    local function open(noteID,vendor)
        if noteID then
            local n=E.Get("notes",noteID)
            if n then
                mode,filter="notes","all"; searchBox:SetText("")
                -- A repeat Bookmarks open should not discard the current edit.
                if selected~=n.id then selectNote(n) else noteEditor.Sync(n.text) end
            end
        elseif vendor then
            mode,page,candidate,confirmation="vendor",1,nil,nil
            selected,index=nil,nil
            scope=nil; noteEditor.Reset(""); searchBox:SetText("")
        end
        AC.Windows.ShowStandalone(frame); refresh(false)
    end
    frame:HookScript("OnHide",function()
        noteBox:ClearFocus(); searchBox:ClearFocus(); itemBox:ClearFocus()
    end)
    E.Subscribe(function() if frame:IsShown() then confirmation=nil; refresh(false) end end)
    app.SubscribeSelectionChanged(function() if frame:IsShown() then refresh(false) end end)
    local events=CreateFrame("Frame")
    for _,event in ipairs({"MERCHANT_SHOW","MERCHANT_CLOSED","MERCHANT_UPDATE","TRADE_SKILL_LIST_UPDATE","TRADE_SKILL_CLOSE"}) do
        pcall(events.RegisterEvent,events,event)
    end
    local vendorButton
    events:SetScript("OnEvent",function(_,event)
        if event=="MERCHANT_SHOW" and _G.MerchantFrame then
            if not vendorButton then
                vendorButton=CreateFrame("Button",nil,MerchantFrame,"UIPanelButtonTemplate")
                vendorButton:SetSize(152,23); vendorButton:SetClampedToScreen(true); vendorButton:SetPoint("TOPLEFT",MerchantFrame,"BOTTOMLEFT",0,-4)
                vendorButton:SetText("AC: Save vendor recipe")
                vendorButton:SetScript("OnClick",function() open(nil,true) end)
            end
            vendorButton:Show()
        elseif event=="MERCHANT_CLOSED" and vendorButton then vendorButton:Hide() end
        if frame:IsShown() and mode~="notes" then candidate=nil; refresh(false) end
    end)
    return {Frame=frame,Title=title,Open=open,Toggle=function() if frame:IsShown() then frame:Hide() else open() end end}
end
