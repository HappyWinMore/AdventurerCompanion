-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
return function(T)
    local createMock=dofile("tests/WowMock.lua")
    local SELF,ALT,THIRD="Example-Realm","Alternate-Realm","Third-Realm"
    local function point(map,x,y,name,method)
        return {mapID=map or 1454,x=x or .4,y=y or .5,name=name or "Market",zone="Orgrimmar",method=method or "player"}
    end
    local function mark()
        return {kind="location",name="Market",destination=point()}
    end
    local function setup(custom)
        local m=createMock()
        local e=m.env
        local chars={
            [SELF]={details={character="Example",realm="Realm",className="ROGUE"}},
            [ALT]={details={character="Alternate",realm="Realm",className="WARRIOR"}},
            [THIRD]={details={character="Third",realm="Realm",className="DRUID"}}
        }
        e.SYNDICATOR_DATA={Characters=chars}
        e.AC_DATA={
            [ALT]={level=19,faction="Horde",skills={[44]=true},
                skillObservations={[44]=true,[45]=false,[229]=false},professions={{name="Leatherworking",rank=50,maxRank=75,skillLine=165}}},
            [THIRD]={level=30,faction="Alliance",skills={[136]=true}}
        }
        e.UnitFactionGroup=function() return "Horde" end
        e.C_PlayerInfo={IsSelfFoundActive=function() return false end}
        e.GetProfessions=function() return 1 end
        e.GetProfessionInfo=function() return "Tailoring",1,50,75,0,0,197 end
        e.C_Map={
            GetBestMapForUnit=function(unit) assert(unit=="player"); return 1454 end,
            GetPlayerMapPosition=function(map,unit) assert(map==1454 and unit=="player"); return {GetXY=function() return .42,.55 end} end,
            GetMapInfo=function(map) return {mapID=map,name="Orgrimmar"} end,
        }
        e.GetSubZoneText=function() return "Valley of Honor" end
        e.UnitGUID=function(unit)
            if unit=="npc" then return "Creature-0-1-2-3-12345-00000000" end
            if unit=="target" then return "Creature-0-1-2-3-54321-00000000" end
        end
        e.UnitName=function(unit)
            if unit=="target" then return "Weapon Master" end
            if unit=="npc" then return "Recipe Vendor" end
            return m.name
        end
        m.crafts,m.opens,m.recipesOpened,m.purchases=0,0,0,0
        m.professionOpen,m.recipeLearned,m.linked,m.guild=true,true,false,false
        e.C_TradeSkillUI={
            IsTradeSkillReady=function() return m.professionOpen end,
            IsTradeSkillLinked=function() return m.linked end,
            IsTradeSkillGuild=function() return m.guild end,
            GetBaseProfessionInfo=function() return {professionID=197,professionName="Tailoring",skillLevel=50} end,
            GetAllRecipeIDs=function() return {101,102,101} end,
            GetRecipeInfo=function(id)
                return {recipeID=id,name=id==101 and "Linen Robe" or "Unknown Robe",learned=id==101 and m.recipeLearned,icon=123}
            end,
            OpenTradeSkill=function(id) assert(id==197); m.opens=m.opens+1; return true end,
            OpenRecipe=function(id) assert(id==101); m.recipesOpened=m.recipesOpened+1 end,
            CraftRecipe=function() m.crafts=m.crafts+1; error("Must never craft") end,
        }
        e.MerchantFrame=e.CreateFrame("Frame","MerchantFrame",e.UIParent); e.MerchantFrame:Hide()
        m.items={"item:100","item:200","item:300"}
        e.GetMerchantNumItems=function() return #m.items end
        e.GetMerchantItemLink=function(i) return m.items[i] end
        e.GetItemInfoInstant=function(value)
            local id=tonumber(tostring(value):match("item:(%d+)"))
            if id==100 then return id,"Recipe","Leatherworking",nil,123,9,1
            elseif id==200 then return id,"Recipe","Cooking",nil,124,9,5
            elseif id==300 then return id,"Cloth","",nil,125,7,0 end
        end
        e.GetItemInfo=function(value)
            local id=tonumber(tostring(value):match("item:(%d+)")) or value
            return ({[100]="Pattern: Leather Hood",[200]="Recipe: Soup",[300]="Cloth"})[id] or "Item"
        end
        e.C_MerchantFrame={GetItemInfo=function() return {price=500,hasExtendedCost=false,numAvailable=2,stackCount=1,isUsable=false} end}
        e.BuyMerchantItem=function() m.purchases=m.purchases+1; error("Must never buy") end
        if custom then custom(m,e,chars) end
        local AC=m:Load()
        return m,e,AC,AC.Exchange
    end

    T.test("Adventure: valid position captures normalized map coordinates",function()
        local _,_,AC=setup()
        local p=assert(AC.Destinations.Capture(false)); T.equal(p.mapID,1454); T.equal(p.x,.42)
        T.equal(p.method,"player"); T.equal(p.name,"Valley of Honor")
    end)
    T.test("Adventure: NPC bookmark uses only observed nearby player position",function()
        local _,_,AC=setup()
        local p=assert(AC.Destinations.Capture(true)); T.equal(p.npcID,54321)
        T.equal(p.method,"nearby"); T.equal(p.x,.42)
        assert(AC.Destinations.Describe(p):find("Last seen near Weapon Master",1,true))
    end)
    T.test("Adventure: no NPC bookmark for player target or invalid location",function()
        local _,e,AC=setup()
        e.UnitGUID=function() return "Player-123-456" end
        T.equal(AC.Destinations.Capture(true),nil)
        e.C_Map.GetPlayerMapPosition=function() return {GetXY=function() return 0,0 end} end
        T.equal(AC.Destinations.Capture(false),nil)
        e.C_Map.GetPlayerMapPosition=function() return 123 end
        T.equal(AC.Destinations.Capture(false),nil)
    end)
    T.test("Adventure: invalid coordinate, NaN, zero and unsafe name rejected",function()
        local _,_,AC=setup()
        local D=AC.Destinations
        T.equal(D.Valid(point(0)),false)
        T.equal(D.Valid(point(1454,0/0)),false)
        T.equal(D.Valid(point(1454,1.1)),false)
        T.equal(D.Valid(point(1454,.4,.5,"bad|command")),false)
    end)
    T.test("Navigation: Polestar preferred; TomTom and native remain untouched",function()
        local _,e,AC=setup()
        local calls,tt,owner=0,0,nil
        e.Polestar={Nav={API={version=1,Navigate=function(o,map,x,y,title)
            calls=calls+1; owner=o; T.equal(map,1454); T.equal(x,.4); T.equal(title,"Market"); return true end,
            Cancel=function(o) T.equal(o,owner); return true end}}}
        e.TomTom={AddWaypoint=function() tt=tt+1 end,RemoveWaypoint=function() end}
        T.equal(AC.Navigation.Go(point()),"Polestar"); T.equal(calls,1); T.equal(tt,0)
        T.equal(owner,"AdventurerCompanion"); assert(AC.Navigation.Cancel())
    end)
    T.test("Navigation: Polestar refusal uses TomTom, removes only returned AC UID",function()
        local _,e,AC=setup()
        local uid,removed={},nil
        e.Polestar={Nav={API={version=1,Navigate=function() return false end,Cancel=function() return true end}}}
        e.TomTom={AddWaypoint=function(_,map,x,y,opts)
            T.equal(opts.persistent,false); T.equal(opts.from,"AdventurerCompanion"); return uid end,
            RemoveWaypoint=function(_,v) removed=v end}
        T.equal(AC.Navigation.Go(point()),"TomTom"); assert(AC.Navigation.Cancel()); T.equal(removed,uid)
    end)
    T.test("Navigation: uncertain Polestar response does not start second route",function()
        local _,e,AC=setup()
        local calls=0
        e.Polestar={Nav={API={version=1,Navigate=function() error("uncertain") end,Cancel=function() return true end}}}
        e.TomTom={AddWaypoint=function() calls=calls+1 end,RemoveWaypoint=function() end}
        T.equal(AC.Navigation.Go(point()),nil); T.equal(calls,0)
    end)
    T.test("Navigation: unsupported Polestar version, no providers, returns coordinates",function()
        local _,e,AC=setup()
        e.Polestar={Nav={API={version=999,Navigate=function() error("Must not call") end}}}
        T.equal(AC.Navigation.Go(point()),"Coordinates")
    end)
    T.test("Navigation: native pin created only when pin slot proven empty",function()
        local _,e,AC=setup()
        local existing,pins=nil,0
        e.UiMapPoint={CreateFromCoordinates=function(map,x,y) return {uiMapID=map,position={GetXY=function() return x,y end}} end}
        e.C_Map.GetUserWaypoint=function() return existing end
        e.C_Map.CanSetUserWaypointOnMap=function() return true end
        e.C_Map.SetUserWaypoint=function(p) existing=p; pins=pins+1; return true end
        e.C_Map.ClearUserWaypoint=function() error("Must not clear native pin") end
        T.equal(AC.Navigation.Go(point()),"Map pin"); T.equal(pins,1)
        T.equal(AC.Navigation.Go(point(1454,.1,.2)),"Coordinates"); T.equal(pins,1)
        assert(AC.Navigation.Cancel()); T.equal(existing.uiMapID,1454)
    end)
    T.test("Navigation: invalid maps and combat prevent navigation",function()
        local m,e,AC=setup()
        e.C_Map.GetMapInfo=function() return nil end
        T.equal(AC.Navigation.Go(point()),nil)
        m.combat=true; T.equal(AC.Navigation.Go(point()),nil)
    end)
    T.test("Training: class eligibility, learned, explicit unlearned and level states",function()
        local _,_,AC=setup()
        local rows=AC.WeaponTrainers.Rows(AC.Syndicator.GetCharacters()[ALT],AC.Metadata.Get(ALT),true)
        local by={}; for _,r in ipairs(rows) do by[r.id]=r end
        T.equal(by[44].state,"Learned"); T.equal(by[45].state,"Not learned")
        T.equal(by[229].state,"Level 20"); T.equal(by[228].state,"Unlearnable")
        T.equal(by[46].state,"Unknown")
        T.equal(by[229].trainers[1].name,"Archibald"); T.equal(by[229].trainers[1].mapID,1458)
    end)
    T.test("Training: Druid polearms included; absent observation not unlearned",function()
        local _,_,AC=setup()
        local rows=AC.WeaponTrainers.Rows(AC.Syndicator.GetCharacters()[THIRD],AC.Metadata.Get(THIRD))
        local by={}; for _,r in ipairs(rows) do by[r.id]=r end
        T.equal(by[229].state,"Unknown"); T.equal(by[229].trainers[1].mapID,1453)
        T.equal(by[45],nil); T.equal(by[136].state,"Learned")
    end)
    T.test("Training: rank zero observation differs from unknown, legacy positive only stays valid",function()
        local _,e,AC=setup()
        e.C_SkillInfo={GetSkillLineInfoByID=function(id)
            if id==43 then return {skillID=id,rank=1} elseif id==173 then return {skillID=id,rank=0} end
        end}
        AC.Metadata.Collect()
        local m=AC.Metadata.Get(SELF)
        T.equal(m.skills[43],true); T.equal(m.skills[173],nil)
        T.equal(m.skillObservations[173],false); T.equal(m.skillObservations[45],nil)
    end)
    T.test("Training: below uncertain ordinary training level shown as check, not forbidden",function()
        local _,_,AC=setup()
        local rows=AC.WeaponTrainers.Rows(AC.Syndicator.GetCharacters()[ALT],{level=5,faction="Horde",skillObservations={[45]=false}})
        T.equal(rows[1].state,"Check level")
    end)
    T.test("Training: optional UI opens under professions, switches selected alt",function()
        local m,e,AC=setup()
        e.SlashCmdList.AC("training")
        T.equal(AC.App.Frame:IsShown(),true); T.equal(AC.App.Training.Frame:IsShown(),true)
        T.equal(assert(m:FindText(AC.App.Training.Frame,"1H Swords")):IsShown(),true)
        m:Dropdown()[1].func()
        T.equal(AC.App.Training.Frame:IsShown(),true)
        assert(m:FindText(AC.App.Training.Frame,"2H Axes"))
        e.SlashCmdList.AC("training"); T.equal(AC.App.Training.Frame:IsShown(),false)
    end)
    T.test("Notes: old note shape preserved; typed bookmark edits retain text",function()
        local _,_,AC,E=setup()
        local n=assert(E.AddNote("Old text")); T.equal(n.attachments,nil)
        assert(E.AddNoteAttachment(n.id,mark())); T.equal(n.attachments[1].discoveredBy,SELF)
        assert(E.EditNote(n.id,"New text")); T.equal(n.attachments[1].destination.mapID,1454)
        local saved=n.attachments[1]; assert(E.RemoveNoteAttachment(n.id,1,saved))
        T.equal(n.text,"New text"); T.equal(#n.attachments,0)
    end)
    T.test("Notes: bookmark validation rejects malformed and arbitrary action",function()
        local _,_,AC,E=setup()
        local n=assert(E.AddNote("Hello"))
        T.equal(E.AddNoteAttachment(n.id,{kind="command",name="/run code"}),nil)
        local a=mark(); a.destination.x=5
        T.equal(E.AddNoteAttachment(n.id,a),nil); T.equal(n.attachments,nil)
    end)
    T.test("Notes: new note with populated bookmark atomic and copied",function()
        local _,_,AC,E=setup()
        local a=mark(); a.destination.callback=function() error("Never persist") end
        local n=assert(E.AddNote("Bookmark",ALT,a))
        T.equal(n.context,ALT); T.equal(n.attachments[1].destination.callback,nil)
        T.equal(n.attachments[1].destination==a.destination,false)
        a.destination.x=.9; T.equal(n.attachments[1].destination.x,.4)
        T.equal(E.AddNote("bad",ALT,{kind="invalid"}),nil); T.equal(#E.List("notes"),1)
    end)
    T.test("Notes: maximum six and stale remove protected",function()
        local _,_,_,E=setup()
        local n=assert(E.AddNote("note"))
        for i=1,6 do assert(E.AddNoteAttachment(n.id,mark())) end
        T.equal(E.AddNoteAttachment(n.id,mark()),nil)
        local old=n.attachments[1]; assert(E.RemoveNoteAttachment(n.id,1,old))
        T.equal(E.RemoveNoteAttachment(n.id,1,old),nil); T.equal(#n.attachments,5)
    end)
    T.test("Notes: legacy notes and attachments persist across reload; no route at login",function()
        local _,e,_,E=setup()
        assert(E.AddNote("old")); local n=assert(E.AddNote("marked",ALT,mark()))
        local called=0
        local _,e2,AC2,E2=setup(function(_,env)
            env.AC_EXCHANGE=e.AC_EXCHANGE
            env.Polestar={Nav={API={version=1,Navigate=function() called=called+1; return true end,Cancel=function() return true end}}}
        end)
        T.equal(E2.Get("notes",n.id).attachments[1].destination.x,.4)
        T.equal(#E2.List("notes"),2); T.equal(called,0)
        assert(AC2.ExchangeStore.Get()); T.equal(e2.AC_EXCHANGE,e.AC_EXCHANGE)
    end)
    T.test("Notes: malformed saved attachment preserves database and disables writes",function()
        local saved
        local _,e,_,E=setup()
        local n=assert(E.AddNote("old",nil,mark())); n.attachments[1].destination.x=99
        saved=e.AC_EXCHANGE
        local _,e2,AC2=setup(function(_,env) env.AC_EXCHANGE=saved end)
        T.equal(AC2.ExchangeStore.Get(),nil); T.equal(e2.AC_EXCHANGE,saved)
        T.equal(n.attachments[1].destination.x,99)
    end)
    T.test("Recipes: bookmark verified own learned recipe only, no crafting",function()
        local m,_,AC=setup()
        local list=AC.AdventureRecipes.Known()
        T.equal(#list,1); T.equal(list[1].recipeID,101)
        local a=assert(AC.AdventureRecipes.Bookmark(101))
        T.equal(a.professionID,197); T.equal(AC.AdventureRecipes.Bookmark(102),nil)
        assert(AC.AdventureRecipes.Open(a)); T.equal(m.recipesOpened,1); T.equal(m.crafts,0)
        m.linked=true; T.equal(#AC.AdventureRecipes.Known(),0)
        m.linked=false; m.guild=true; T.equal(#AC.AdventureRecipes.Known(),0)
    end)
    T.test("Recipes: opens profession then selects only after own data ready",function()
        local m,_,AC=setup()
        local a=assert(AC.AdventureRecipes.Bookmark(101)); m.professionOpen=false
        assert(AC.AdventureRecipes.Open(a)); T.equal(m.opens,1); T.equal(m.recipesOpened,0)
        m.professionOpen=true; m:Event("TRADE_SKILL_LIST_UPDATE")
        T.equal(m.recipesOpened,1); m:Event("TRADE_SKILL_LIST_UPDATE"); T.equal(m.recipesOpened,1)
    end)
    T.test("Recipes: delayed request cancels on alt switch or close",function()
        local m,_,AC=setup()
        local a=assert(AC.AdventureRecipes.Bookmark(101)); m.professionOpen=false
        assert(AC.AdventureRecipes.Open(a)); m.name="Alternate"; m.professionOpen=true
        m:Event("TRADE_SKILL_LIST_UPDATE"); T.equal(m.recipesOpened,0)
        m.name="Example"; m.professionOpen=false; assert(AC.AdventureRecipes.Open(a))
        m:Event("TRADE_SKILL_CLOSE"); m.professionOpen=true; m:Event("TRADE_SKILL_LIST_UPDATE")
        T.equal(m.recipesOpened,0)
    end)
    T.test("Recipes: unlearned or another profession cannot open recipe",function()
        local m,e,AC=setup()
        local a=assert(AC.AdventureRecipes.Bookmark(101)); m.recipeLearned=false
        T.equal(AC.AdventureRecipes.Open(a),nil)
        m.professionOpen=false; e.GetProfessionInfo=function() return "Leatherworking",1,50,75,0,0,165 end
        T.equal(AC.AdventureRecipes.Open(a),nil); T.equal(m.opens,0); T.equal(m.recipesOpened,0)
    end)
    T.test("Recipes: timeout cancels pending selection",function()
        local m,_,AC=setup()
        local a=assert(AC.AdventureRecipes.Bookmark(101)); m.professionOpen=false
        assert(AC.AdventureRecipes.Open(a))
        m.timers[#m.timers][2](); m.professionOpen=true; m:Event("TRADE_SKILL_LIST_UPDATE")
        T.equal(m.recipesOpened,0)
    end)
    T.test("Vendor: tailor can discover Leatherworking and Cooking items regardless of usability",function()
        local m,e,AC,E=setup()
        e.MerchantFrame:Show()
        local items=AC.AdventureRecipes.MerchantItems(); T.equal(#items,2)
        T.equal(items[1].profession,"Leatherworking"); T.equal(items[2].profession,"Cooking")
        local a=assert(AC.AdventureRecipes.VendorBookmark(1,items[1].itemKey))
        T.equal(a.destination.name,"Recipe Vendor"); T.equal(a.destination.npcID,12345)
        T.equal(a.destination.method,"nearby"); T.equal(a.price,500); T.equal(a.stock,2)
        T.equal(a.recipeID,nil); T.equal(a.itemID,100); T.equal(a.state,"outstanding")
        local n=assert(E.AddNote("Buy this",ALT,a)); T.equal(n.attachments[1].discoveredBy,SELF)
        assert(AC.AdventureRecipes.Suggest(a,ALT):find("profession match",1,true))
        T.equal(AC.NoteAttachments.PendingFor(ALT),1); T.equal(AC.NoteAttachments.PendingFor(SELF),0)
        T.equal(m.purchases,0); T.equal(m.crafts,0)
    end)
    T.test("Vendor: stale merchant slot and closed window rejected",function()
        local m,e,AC=setup()
        e.MerchantFrame:Show()
        local a=AC.AdventureRecipes.MerchantItems()[1]
        m.items[1]="item:200"
        T.equal(AC.AdventureRecipes.VendorBookmark(1,a.itemKey),nil)
        e.MerchantFrame:Hide(); T.equal(AC.AdventureRecipes.VendorBookmark(1,"item:200"),nil)
    end)
    T.test("Vendor: unknown NPC or invalid item handled manually, never guesses vendor identity",function()
        local _,e,AC=setup()
        e.MerchantFrame:Show(); e.UnitGUID=function() return nil end
        T.equal(AC.AdventureRecipes.VendorBookmark(1,"item:100"),nil)
        local a=assert(AC.AdventureRecipes.RecipeItem(100)); T.equal(a.destination,nil)
        T.equal(AC.AdventureRecipes.RecipeItem(300),nil)
    end)
    T.test("Vendor: extended cost not recorded as coins",function()
        local _,e,AC=setup()
        e.MerchantFrame:Show()
        e.C_MerchantFrame.GetItemInfo=function() return {price=500,hasExtendedCost=true,numAvailable=-1} end
        local a=assert(AC.AdventureRecipes.VendorBookmark(1,"item:100"))
        T.equal(a.price,nil); T.equal(a.stock,-1)
    end)
    T.test("Vendor: explicit dismiss, completion, reopening and context changes",function()
        local _,_,AC,E=setup()
        local a=assert(AC.AdventureRecipes.RecipeItem(100))
        local n=assert(E.AddNote("recipe",ALT,a))
        local v=n.attachments[1]
        assert(E.SetVendorState(n.id,1,v,"completed")); T.equal(AC.NoteAttachments.PendingFor(ALT),0)
        assert(E.SetVendorState(n.id,1,v,"outstanding")); T.equal(AC.NoteAttachments.PendingFor(ALT),1)
        assert(E.SetNoteContext(n.id,nil)); T.equal(AC.NoteAttachments.PendingFor(SELF),1)
        assert(E.SetVendorState(n.id,1,v,"dismissed")); T.equal(AC.NoteAttachments.PendingFor(SELF),0)
    end)
    T.test("Notes UI: merchant shortcut, explicit save, no purchase and scoped reminder",function()
        local m,e,AC,E=setup()
        e.MerchantFrame:Show(); m:Event("MERCHANT_SHOW")
        local b=assert(m:FindText(e.MerchantFrame,"AC: Save vendor recipe"))
        T.equal(#E.List("notes"),0); b:Fire("OnClick")
        T.equal(AC.App.Notes.Frame:IsShown(),true)
        local pane=AC.App.Notes.Frame
        -- Select intended alt exclusively using the main viewer.
        m:Dropdown()[1].func()
        T.equal(AC.App.GetSelectedKey(),ALT)
        assert(m:FindVisibleText(pane,"Pattern: Leather Hood\nLeatherworking")):Fire("OnClick")
        T.equal(#E.List("notes"),0)
        assert(m:FindVisibleText(pane,"Add to current note")):Fire("OnClick")
        local n=E.List("notes")[1]; assert(n)
        T.equal(n.context,ALT); T.equal(n.attachments[1].itemID,100); T.equal(m.purchases,0)
        T.equal(assert(m:FindText(pane,"Vendor")):IsShown(),true)
    end)
    T.test("Notes UI: current recipe filter excludes other-alt reminders; global included",function()
        local m,e,AC,E=setup()
        local a=assert(AC.AdventureRecipes.RecipeItem(100))
        assert(E.AddNote("Other alt",ALT,a)); assert(E.AddNote("Global recipe",nil,a))
        assert(E.AddNote("Plain text"))
        e.SlashCmdList.AC("notes")
        local pane=AC.App.Notes.Frame
        assert(m:FindVisibleText(pane,"Display Notes")):Fire("OnClick")
        for _,caption in ipairs({"Relevant notes","Account overview"}) do
            assert(m:FindVisibleText(pane,caption)):Fire("OnClick")
        end
        T.equal(assert(m:FindVisibleText(pane,"Recipe notes")):IsVisible(),true)
        T.equal(assert(m:FindVisibleText(pane,"Global recipe")):IsVisible(),true)
        T.equal(m:FindVisibleText(pane,"Other alt"),nil)
        T.equal(m:FindVisibleText(pane,"Plain text"),nil)
    end)
    T.test("Notes: invalid false scope does not corrupt saved records",function()
        local _,_,_,E=setup()
        T.equal(E.AddNote("bad",false),nil)
        local n=assert(E.AddNote("good",ALT))
        T.equal(E.SetNoteContext(n.id,false),nil); T.equal(n.context,ALT)
    end)
    T.test("Batch 7d: Adventure Notes blank area focuses; typed multiline text saves",function()
        local m,e,AC,E=setup()
        AC.App.Notes.Open()
        local pane=AC.App.Notes.Frame
        local scroll=e.ACAdventureNotesScroll
        local input=scroll.scrollChild
        T.equal(input:IsMouseEnabled(),true)
        T.equal(input:HasFocus(),false)
        T.equal(m:ClickInput(scroll),true)
        T.equal(input:HasFocus(),true)
        T.equal(m:TypeText("Meet at the inn\nBring bread"),true)
        T.equal(#E.List("notes"),0)
        assert(m:FindText(pane,"Save note")):Fire("OnClick")
        T.equal(E.List("notes")[1].text,"Meet at the inn\nBring bread")
        T.equal(input:HasFocus(),false)
        T.equal(e.ACFrame.moving,nil)
    end)
    T.test("Batch 7d: Adventure note retains unsaved edit when reopening same bookmark",function()
        local m,e,AC,E=setup()
        local n=assert(E.AddNote("Saved text",ALT,mark()))
        AC.App.Notes.Open(); m:Dropdown()[1].func(); AC.App.Notes.Open(n.id)
        local pane=AC.App.Notes.Frame
        local input=e.ACAdventureNotesScroll.scrollChild
        T.equal(m:ClickInput(input),true)
        T.equal(m:TypeText(" plus draft"),true)
        AC.App.Notes.Open(n.id)
        T.equal(input:GetText(),"Saved text plus draft")
        pane:Hide()
        T.equal(input:HasFocus(),false)
        AC.App.Notes.Open(n.id)
        T.equal(input:GetText(),"Saved text plus draft")
        T.equal(n.text,"Saved text")
        assert(m:FindText(pane,"Save note")):Fire("OnClick")
        T.equal(n.text,"Saved text plus draft")
        T.equal(#n.attachments,1)
    end)
    T.test("Batch 7d: Adventure New note focuses; invalid save remains editable",function()
        local m,e,AC,E=setup()
        AC.App.Notes.Open()
        local pane=AC.App.Notes.Frame
        local input=e.ACAdventureNotesScroll.scrollChild
        -- The pane also contains a context label with the same text.
        local newButton
        for _,child in ipairs(e.ACExchangeFrame.children) do
            if child.kind=="Button" and child.text=="New Note" then newButton=child; break end
        end
        assert(newButton):Fire("OnClick")
        T.equal(input:HasFocus(),true)
        T.equal(m:TypeText("   "),true)
        assert(m:FindText(pane,"Save note")):Fire("OnClick")
        T.equal(#E.List("notes"),0)
        T.equal(input:GetText(),"   ")
        T.equal(input:HasFocus(),true)
        input:Fire("OnEscapePressed")
        T.equal(input:HasFocus(),false)
    end)
    T.test("Batch 7d: Adventure rejects stale edit and preserves the saved bookmark",function()
        local m,e,AC,E=setup()
        local n=assert(E.AddNote("Original",ALT,mark()))
        AC.App.Notes.Open(); m:Dropdown()[1].func(); AC.App.Notes.Open(n.id)
        local input=e.ACAdventureNotesScroll.scrollChild
        T.equal(m:ClickInput(input),true)
        T.equal(m:TypeText(" draft"),true)
        assert(E.EditNote(n.id,"Other editor saved"))
        T.equal(input:GetText(),"Original draft")
        assert(m:FindText(AC.App.Notes.Frame,"Save note")):Fire("OnClick")
        T.equal(n.text,"Other editor saved")
        T.equal(input:GetText(),"Original draft")
        T.equal(#n.attachments,1)
        assert(m:FindVisibleText(AC.App.Notes.Frame,"Display Notes")):Fire("OnClick")
        local row=assert(m:FindVisibleText(AC.App.Notes.Frame,"Other editor saved"))
        row:Fire("OnClick"); row:Fire("OnClick")
        T.equal(input:GetText(),n.text)
        T.equal(m:ClickInput(input),true)
        T.equal(m:TypeText(" and revised"),true)
        assert(m:FindText(AC.App.Notes.Frame,"Save note")):Fire("OnClick")
        T.equal(n.text,"Other editor saved and revised")
        T.equal(#n.attachments,1)
    end)
    T.test("Notes UI: mark standing location only on click; reopen saved bookmark",function()
        local m,e,AC,E=setup()
        e.SlashCmdList.AC("notes"); local pane=AC.App.Notes.Frame
        T.equal(pane:IsShown(),true); T.equal(#E.List("notes"),0)
        assert(m:FindText(pane,"Mark my location")):Fire("OnClick")
        local n=E.List("notes")[1]; assert(n); T.equal(n.attachments[1].destination.mapID,1454)
        e.SlashCmdList.AC("notes"); T.equal(pane:IsShown(),false)
        AC.App.Notes.Open(n.id); T.equal(pane:IsShown(),true)
        T.equal(#E.List("notes"),1)
    end)
    T.test("AC-006: single Add item action classifies vendor recipes and ordinary items",function()
        local m,e,AC,E=setup()
        AC.App.Notes.Open()
        local pane=e.ACExchangeFrame
        e.MerchantFrame:Show()
        e.ACNoteBookmarkItem:SetText("item:100")
        assert(m:FindVisibleText(pane,"Add item / recipe")):Fire("OnClick")
        local n=assert(E.List("notes")[1]); local a=n.attachments[1]
        T.equal(a.kind,"vendor"); T.equal(a.profession,"Leatherworking")
        T.equal(a.destination.npcID,12345); T.equal(a.price,500)
        e.ACNoteBookmarkItem:SetText("item:300")
        assert(m:FindVisibleText(pane,"Add item / recipe")):Fire("OnClick")
        T.equal(n.attachments[2].kind,"item")
        T.equal(n.attachments[2].destination,nil)
    end)
    T.test("AC-006: edit saved location without routing or changing note body or other bookmark",function()
        local m,e,AC,E=setup()
        local p=assert(AC.Destinations.Capture(true))
        local n=assert(E.AddNote("Keep me",SELF,{kind="location",name=p.name,destination=p}))
        assert(E.AddNoteAttachment(n.id,{kind="item",name="Cloth",itemID=300,itemKey="item:300",itemLink="item:300"}))
        local pane=e.ACExchangeFrame
        AC.App.Notes.Open(n.id)
        assert(m:FindVisibleText(pane,"NPC")):Fire("OnClick","RightButton")
        assert(m:FindVisibleText(pane,"Edit mark")):Fire("OnClick")
        e.ACWaypointX:SetText("200")
        assert(m:FindVisibleText(pane,"Save waypoint")):Fire("OnClick")
        T.equal(n.attachments[1].destination.method,"nearby")
        e.ACWaypointName:SetText("Meeting spot"); e.ACWaypointX:SetText("12.5"); e.ACWaypointY:SetText("75")
        assert(m:FindVisibleText(pane,"Save waypoint")):Fire("OnClick")
        T.equal(n.attachments[1].destination.method,"manual"); T.equal(n.attachments[1].destination.npcID,nil)
        T.equal(n.attachments[1].destination.x,.125); T.equal(n.attachments[1].destination.name,"Meeting spot")
        T.equal(n.attachments[2].kind,"item"); T.equal(n.text,"Keep me")
    end)
    T.test("AC-006: Warlock learns 1H swords only; All skills shows 2H unlearnable",function()
        local _,_,AC=setup()
        local c={details={className="WARLOCK"}}
        local meta={level=20,faction="Horde",skillObservations={[43]=false}}
        local by={}
        for _,r in ipairs(AC.WeaponTrainers.Rows(c,meta)) do by[r.id]=r end
        T.equal(by[43].trainers[1].name,"Archibald"); T.equal(by[55],nil)
        for _,r in ipairs(AC.WeaponTrainers.Rows(c,meta,true)) do by[r.id]=r end
        T.equal(by[55].state,"Unlearnable"); T.equal(#by[55].trainers,0)
    end)

end
