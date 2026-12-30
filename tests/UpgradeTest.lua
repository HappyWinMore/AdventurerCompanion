-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
return function(T)
    local createMock = dofile("tests/WowMock.lua")
    local SELF, ALT, THIRD = "Example-Realm", "Alternate-Realm", "Third-Realm"
    local function gear(loc, sub, stats, options)
        local item = options or {}
        item.loc, item.sub, item.stats = loc, sub, stats or {}
        item.class = item.class or 4
        item.required = item.required or 1
        item.bind = item.bind == nil and 2 or item.bind
        return item
    end
    local function slot(id, link, bound, count)
        return { itemID=id, hyperlink=link or "item:"..id, isBound=bound, stackCount=count or 1 }
    end
    local function setup(custom)
        local m = createMock()
        local e = m.env
        local alt = { details={character="Alternate", realm="Realm", className="WARRIOR"}, equipped={} }
        e.SYNDICATOR_DATA = { Characters={
            [SELF]={details={character="Example", realm="Realm", className="ROGUE"}, equipped={}},
            [ALT]=alt,
            [THIRD]={details={character="Third", realm="Realm", className="MAGE"}, equipped={}},
        } }
        local meta = { level=20, spec="Protection", skills={[43]=true,[118]=true,[55]=true} }
        e.AC_DATA = { [ALT]=meta, [THIRD]={level=20, spec="Frost"} }
        m.itemData = {
            [100]=gear("INVTYPE_HEAD",3,{ITEM_MOD_STAMINA_SHORT=2,RESISTANCE0_NAME=20}),
            [101]=gear("INVTYPE_HEAD",3,{ITEM_MOD_STAMINA_SHORT=5,RESISTANCE0_NAME=30}),
            [102]=gear("INVTYPE_HEAD",4,{ITEM_MOD_STAMINA_SHORT=10,RESISTANCE0_NAME=60}),
            [103]=gear("INVTYPE_HEAD",3,{ITEM_MOD_STAMINA_SHORT=1}, {ilvl=200}),
            [104]=gear("INVTYPE_HEAD",3,{ITEM_MOD_STAMINA_SHORT=20},{required=40}),
            [105]=gear("INVTYPE_FINGER",0,{ITEM_MOD_STAMINA_SHORT=3}),
            [106]=gear("INVTYPE_FINGER",0,{ITEM_MOD_STAMINA_SHORT=5}),
            [107]=gear("INVTYPE_WEAPON",7,{ITEM_MOD_STRENGTH_SHORT=1},{class=2,dps=5}),
            [108]=gear("INVTYPE_WEAPON",7,{ITEM_MOD_STRENGTH_SHORT=2},{class=2,dps=10}),
            [109]=gear("INVTYPE_2HWEAPON",8,{ITEM_MOD_STRENGTH_SHORT=9},{class=2,dps=50}),
            [110]=gear("INVTYPE_SHIELD",6,{ITEM_MOD_STAMINA_SHORT=6,RESISTANCE0_NAME=50}),
            [111]=gear("INVTYPE_HEAD",1,{ITEM_MOD_INTELLECT_SHORT=8}),
            [112]=gear("INVTYPE_ROBE",1,{ITEM_MOD_INTELLECT_SHORT=3}),
            [113]=gear("INVTYPE_HEAD",2,{ITEM_MOD_AGILITY_SHORT=5}),
        }
        m.bags[0]={slot(101,nil,false)}
        alt.equipped[2]={itemID=100}
        local function lookup(value)
            local id=type(value)=="number" and value or tonumber(tostring(value):match("item:(%d+)"))
            return m.itemData[value] or m.itemData[id], id
        end
        e.C_Item={
            GetItemInfo=function(value)
                local item,id=lookup(value)
                if not item then return nil end
                return "Gear "..id, "|Hitem:"..id.."|h[Gear "..id.."]|h", 2,
                    item.ilvl or 15,item.required,"Armor","Mail",1,item.loc,1000+id,0,item.class,item.sub,item.bind
            end,
            GetItemStats=function(value)
                local item=lookup(value)
                return item and item.stats
            end,
            GetItemIconByID=function(id) return id+1000 end,
        }
        e.GetLocale=function() return "enUS" end
        e.C_TooltipInfo={GetHyperlink=function(value)
            local item,id=lookup(value)
            if not item or item.noTooltip then return nil end
            local lines={{leftText="Gear "..id}}
            if item.dps then lines[#lines+1]={leftText="("..item.dps.." damage per second)"} end
            for _, line in ipairs(item.lines or {}) do lines[#lines+1]={leftText=line} end
            return {lines=lines}
        end}
        m.learnedSkills={[173]=10}
        e.C_SkillInfo={GetSkillLineInfoByID=function(id)
            if m.learnedSkills[id] then return {skillID=id,rank=m.learnedSkills[id]} end
        end}
        m.profession={professionID=164,professionName="Blacksmithing",skillLevel=80}
        m.recipeIDs={300}
        m.recipeInfo={[300]={learned=true,name="New Helm"}}
        m.schematics={[300]={outputItemID=101,quantityMin=1,quantityMax=1,
            reagentSlotSchematics={{required=true,reagentType=1,quantityRequired=3,reagents={{itemID=500}}}}}}
        m.ready=true
        e.C_TradeSkillUI={
            IsTradeSkillReady=function() return m.ready end,
            IsTradeSkillLinked=function() return m.linked == true end,
            IsTradeSkillGuild=function() return m.guild == true end,
            GetBaseProfessionInfo=function() return m.profession end,
            GetAllRecipeIDs=function() return m.recipeIDs end,
            GetRecipeInfo=function(id) return m.recipeInfo[id] end,
            GetRecipeSchematic=function(id,recraft) T.equal(recraft,false); return m.schematics[id] end,
        }
        if custom then custom(m,e,alt,meta) end
        local AC=m:Load()
        return m,AC,e,alt,meta
    end
    local function find(AC,mode) return (AC.Upgrades.Find(ALT, mode or "bag")) end
    local function show(m,e)
        e.SlashCmdList.AC()
        m:Dropdown()[1].func()
    end
    local function contains(lines,needle)
        for _, line in ipairs(lines) do if line:find(needle,1,true) then return true end end
        return false
    end

    T.test("Training: read numeric skill lines; collect only logged-in character",function()
        local m,AC,e,_,meta=setup()
        T.equal(e.AC_DATA[SELF].skills[173],true)
        T.equal(e.AC_DATA[SELF].skills[43],nil)
        T.equal(meta.skills[43],true)
        m.learnedSkills[43]=1
        m:Event("SKILL_LINES_CHANGED")
        T.equal(e.AC_DATA[SELF].skills[43],true)
        T.equal(meta.skills[173],nil)
    end)
    T.test("Training: missing/failed skill API preserves previous collection",function()
        local _,AC,e=setup()
        e.C_SkillInfo.GetSkillLineInfoByID=function() error("unavailable") end
        AC.Metadata.Collect()
        T.equal(e.AC_DATA[SELF].skills[173],true)
    end)
    T.test("Gear: correct equipped slot and weighted stat improvement",function()
        local _,AC=setup()
        local row=find(AC)[1]
        T.equal(row.item.itemID,101)
        T.equal(row.old.itemID,100)
        T.equal(row.profile,"tank")
        assert(row.gain>0)
    end)
    T.test("Gear: higher item level alone does not indicate an upgrade",function()
        local _,AC=setup(function(m) m.bags[0]={slot(103,nil,false)} end)
        T.equal(next(find(AC)),nil)
    end)
    T.test("Gear: negative stats are counted, not discarded",function()
        local _,AC=setup(function(m) m.itemData[101].stats={ITEM_MOD_STAMINA_SHORT=-10,ITEM_MOD_STRENGTH_SHORT=1} end)
        T.equal(next(find(AC)),nil)
    end)
    T.test("Gear: class, known level and required level gate plate",function()
        local _,AC,_,_,meta=setup(function(m) m.bags[0]={slot(102,nil,false),slot(104,nil,false)} end)
        T.equal(next(find(AC)),nil)
        meta.level=40
        -- Higher-level mail is usable; plate must also be learned.
        T.equal(find(AC)[1].item.itemID,104)
        local _,AC2,_,_,meta2=setup(function(m) m.bags[0]={slot(102,nil,false)} end)
        meta2.level=40
        T.equal(next(find(AC2)),nil)
        meta2.skills[293]=true
        T.equal(find(AC2)[1].item.itemID,102)
    end)
    T.test("Gear: hunters learn mail at 40, not before",function()
        local _,AC,_,alt,meta=setup(function(m) m.bags[0]={slot(101,nil,false)} end)
        alt.details.className="HUNTER"; alt.equipped={}
        meta.spec="Beast Mastery"; meta.skills[413]=true; meta.level=39
        T.equal(next(find(AC)),nil)
        meta.level=40; meta.skills[413]=nil
        T.equal(next(find(AC)),nil)
        meta.skills[413]=true
        T.equal(find(AC)[1].item.itemID,101)
    end)
    T.test("Gear: caster cannot use mail but can wear cloth robe",function()
        local _,AC,_,alt,meta=setup(function(m) m.bags[0]={slot(101,nil,false),slot(112,nil,false)} end)
        alt.details.className="MAGE"; alt.equipped={}; meta.spec="Frost"
        local rows=find(AC)
        T.equal(rows[1],nil); T.equal(rows[5].item.itemID,112)
    end)
    T.test("Gear: priest healing profile is a string",function()
        local _,AC,_,alt,meta=setup(function(m) m.bags[0]={slot(111,nil,false)} end)
        alt.details.className="PRIEST"; alt.equipped={}; meta.spec="Holy"
        T.equal(find(AC)[1].profile,"healer")
        meta.spec="Discipline"; T.equal(find(AC)[1].profile,"healer")
        meta.spec="Shadow"; T.equal(find(AC)[1].profile,"caster")
    end)
    T.test("Gear: unknown target or missing equipment snapshot is not an empty set",function()
        local _,AC,e,alt,meta=setup()
        alt.equipped=nil; T.equal(next(find(AC)),nil)
        alt.equipped={}; meta.level=nil; T.equal(next(find(AC)),nil)
        meta.level=20; alt.details.className="UNKNOWN"; T.equal(next(find(AC)),nil)
        T.equal(next((AC.Upgrades.Find(SELF,"bag"))),nil)
    end)
    T.test("Gear: occupied unknown item prevents comparing against empty",function()
        local _,AC,_,alt=setup()
        alt.equipped[2]={itemID=999}
        T.equal(next(find(AC)),nil)
        alt.equipped[2]={}
        T.equal(find(AC)[1].reason,"Empty equipment slot")
    end)
    T.test("Gear: uncached metadata or incomplete tooltip is not recommended",function()
        local m,AC,e=setup()
        m.itemData[101].noTooltip=true; T.equal(next(find(AC)),nil)
        m.itemData[101].noTooltip=false
        e.C_TooltipInfo.GetHyperlink=function() return {lines={{}}} end
        T.equal(next(find(AC)),nil)
        e.C_Item.GetItemInfo=function() return nil end
        T.equal(next(find(AC)),nil)
    end)
    T.test("Gear: localized restriction text is not guessed",function()
        local _,AC=setup(function(_,e) e.GetLocale=function() return "frFR" end end)
        T.equal(next(find(AC)),nil)
    end)
    T.test("Gear: restricted, unique and bind-on-pickup items rejected",function()
        local m,AC=setup()
        for _, line in ipairs({"Classes: Warrior", "Races: Orc", "Requires Blacksmithing (80)", "Unique-Equipped", "Horde Only", "Requires Level 50"}) do
            m.itemData[101].lines={line}
            T.equal(next(find(AC)),nil)
        end
        m.itemData[101].lines={}
        m.itemData[101].bind=1; T.equal(next(find(AC)),nil)
        m.itemData[101].bind=7; T.equal(next(find(AC)),nil)
        m.itemData[101].bind=2; assert(find(AC)[1])
    end)
    T.test("Gear: preserve existing equip effects not covered by stat scoring",function()
        local m,AC=setup()
        m.itemData[100].lines={"Equip: Special effect"}
        T.equal(next(find(AC)),nil)
    end)
    T.test("Gear: random item suffix uses exact bag variant",function()
        local m,AC=setup(function(m)
            m.itemData["item:101:1"]=gear("INVTYPE_HEAD",3,{ITEM_MOD_STAMINA_SHORT=1})
            m.itemData["item:101:2"]=gear("INVTYPE_HEAD",3,{ITEM_MOD_STAMINA_SHORT=15})
            m.bags[0]={slot(101,"item:101:1",false),slot(101,"item:101:2",false)}
        end)
        T.equal(find(AC)[1].item.itemKey,"item:101:2")
        assert(AC.Upgrades.Queue(ALT,1,"item:101:2"))
        T.equal(AC.Exchange.List("outgoing")[1].itemKey,"item:101:2")
        T.equal(next(find(AC)),nil)
    end)
    T.test("Gear: higher-stat random variant of currently worn base item can replace it",function()
        local m,AC,_,alt=setup(function(m)
            m.itemData["item:101:1"]=gear("INVTYPE_HEAD",3,{ITEM_MOD_STAMINA_SHORT=1})
            m.itemData["item:101:2"]=gear("INVTYPE_HEAD",3,{ITEM_MOD_STAMINA_SHORT=15})
            m.bags[0]={slot(101,"item:101:2",false)}
        end)
        alt.equipped[2]={itemID=101,itemLink="item:101:1"}
        T.equal(find(AC)[1].item.itemKey,"item:101:2")
        alt.equipped[2]={itemID=101,itemLink="item:101:2"}
        T.equal(next(find(AC)),nil)
    end)
    T.test("Gear: bound, unknown, reserved and protected stock is excluded",function()
        local m,AC=setup()
        m.bags[0]={slot(101,nil,true)}; T.equal(next(find(AC)),nil)
        m.bags[0]={slot(101)}; T.equal(next(find(AC)),nil)
        m.bags[0]={slot(101,nil,false)}
        assert(AC.Exchange.AddOutgoing(THIRD,101,1))
        T.equal(next(find(AC)),nil)
        assert(AC.Exchange.Remove("outgoing",AC.Exchange.List("outgoing")[1].id))
        assert(AC.Exchange.AddProtection(ALT,101,1,"quest"))
        T.equal(next(find(AC)),nil)
    end)
    T.test("Gear: unknown exchange schema fails closed",function()
        local _,AC,e=setup(function(_,e) e.AC_EXCHANGE={version=99} end)
        T.equal(next(find(AC)),nil)
    end)
    T.test("Gear: paired slots allocate once per item ID to the weaker slot",function()
        local _,AC,_,alt=setup(function(m) m.bags[0]={slot(106,nil,false)} end)
        alt.equipped[12]={itemID=105}
        local rows=find(AC)
        T.equal(rows[11],nil); T.equal(rows[12].item.itemID,106)
    end)
    T.test("Gear: two separate rings can be suggested, no existing duplicate",function()
        local _,AC,_,alt=setup(function(m) m.bags[0]={slot(105,nil,false),slot(106,nil,false)} end)
        local rows=find(AC)
        T.equal(rows[11].item.itemID,106); T.equal(rows[12].item.itemID,105)
        alt.equipped[12]={itemID=106}
        T.equal(find(AC)[12].item.itemID,105)
    end)
    T.test("Gear: learned weapon required, existing weapon proves proficiency",function()
        local _,AC,_,alt,meta=setup(function(m) m.bags[0]={slot(108,nil,false)} end)
        meta.skills={}
        T.equal(next(find(AC)),nil)
        alt.equipped[17]={itemID=107}
        T.equal(find(AC)[16].item.itemID,108)
    end)
    T.test("Gear: weapon DPS comparison refuses unknown existing DPS",function()
        local m,AC,_,alt=setup(function(m) m.bags[0]={slot(108,nil,false)} end)
        alt.equipped[17]={itemID=107}
        m.itemData[107].dps=nil
        T.equal(find(AC)[16],nil)
    end)
    T.test("Gear: off-hand skill and occupied two-hand weapon rules",function()
        local _,AC,_,alt,meta=setup(function(m) m.bags[0]={slot(108,nil,false),slot(110,nil,false)} end)
        alt.equipped[17]={itemID=109}
        local rows=find(AC)
        T.equal(rows[16],nil); T.equal(rows[17],nil)
        alt.equipped[17]={itemID=107}; meta.skills[118]=nil
        rows=find(AC); T.equal(rows[17].item.itemID,110)
        local item=AC.Gear.Read(108)
        T.equal(AC.Gear.Eligible(item,AC.Gear.Target(ALT),17),false)
        meta.skills[118]=true
        T.equal(AC.Gear.Eligible(item,AC.Gear.Target(ALT),17),true)
    end)
    T.test("Gear: do not replace occupied offhand with a two-handed proposal",function()
        local _,AC,_,alt=setup(function(m) m.bags[0]={slot(109,nil,false)} end)
        alt.equipped[18]={itemID=110}
        T.equal(next(find(AC)),nil)
    end)
    T.test("Gear: queue click revalidates recipient and current stock",function()
        local m,AC=setup()
        assert(find(AC)[1])
        m.bags[0]={}
        T.equal(AC.Upgrades.Queue(ALT,1,"item:101"),nil)
        m.bags[0]={slot(101,nil,false)}
        assert(AC.Upgrades.Queue(ALT,1,"item:101"))
        T.equal(#AC.Exchange.List("outgoing",ALT,SELF),1)
        T.equal(AC.Upgrades.Queue(ALT,1,"item:101"),nil)
        T.equal(AC.Upgrades.Queue(SELF,1,"item:101"),nil)
    end)

    T.test("Recipes: opening profession discovers learned output and material shortfall",function()
        local m,AC=setup()
        T.equal(next(find(AC,"craft")),nil)
        assert(AC.Recipes.ScanOpenProfession())
        local row=find(AC,"craft")[1]
        T.equal(row.recipe.recipeID,300); T.equal(row.ready,false)
        T.equal(row.materials[1].missing,3)
        m.bags[0][2]=slot(500,nil,true,3)
        row=find(AC,"craft")[1]
        T.equal(row.ready,true); T.equal(row.materials[1].available,3)
    end)
    T.test("Recipes: linked, guild, loading and unreadable APIs not scanned",function()
        local m,AC,e=setup()
        m.ready=false; T.equal(AC.Recipes.ScanOpenProfession(),false)
        m.ready=true; m.linked=true; T.equal(AC.Recipes.ScanOpenProfession(),false)
        m.linked=false; m.guild=true; T.equal(AC.Recipes.ScanOpenProfession(),false)
        m.guild=false; e.C_TradeSkillUI.IsTradeSkillLinked=nil
        T.equal(AC.Recipes.ScanOpenProfession(),false)
        T.equal(#AC.Recipes.List(),0)
    end)
    T.test("Recipes: unlearned, non-deterministic and complex recipes omitted",function()
        local m,AC=setup()
        m.recipeInfo[300].learned=false
        assert(AC.Recipes.ScanOpenProfession()); T.equal(#AC.Recipes.List(),0)
        m.recipeInfo[300].learned=true; m.schematics[300].quantityMax=2
        assert(AC.Recipes.ScanOpenProfession()); T.equal(#AC.Recipes.List(),0)
        m.schematics[300].quantityMax=1
        m.schematics[300].reagentSlotSchematics[1].reagents[2]={itemID=501}
        assert(AC.Recipes.ScanOpenProfession()); T.equal(#AC.Recipes.List(),0)
        m.schematics[300].reagentSlotSchematics[1].reagents[2]=nil
        m.schematics[300].reagentSlotSchematics[1].reagentType=2
        assert(AC.Recipes.ScanOpenProfession()); T.equal(#AC.Recipes.List(),0)
    end)
    T.test("Recipes: scan each profession and retain only session data",function()
        local m,AC,e=setup()
        assert(AC.Recipes.ScanOpenProfession())
        m.profession={professionID=197,professionName="Tailoring",skillLevel=50}
        m.recipeIDs={301}; m.recipeInfo[301]={learned=true,name="Robe"}
        m.schematics[301]={outputItemID=112,quantityMin=1,quantityMax=1,reagentSlotSchematics={}}
        assert(AC.Recipes.ScanOpenProfession())
        local recipes,count=AC.Recipes.List()
        T.equal(#recipes,2); T.equal(count,2)
        T.equal(e.AC_DATA[SELF].recipes,nil)
        m.name="Alternate"
        T.equal(#AC.Recipes.List(),0)
    end)
    T.test("Recipes: list refresh replaces stale learned recipe and skill change clears cache",function()
        local m,AC=setup()
        assert(AC.Recipes.ScanOpenProfession()); T.equal(#AC.Recipes.List(),1)
        m.recipeInfo[300].learned=false
        assert(AC.Recipes.ScanOpenProfession()); T.equal(#AC.Recipes.List(),0)
        m.recipeInfo[300].learned=true
        assert(AC.Recipes.ScanOpenProfession()); T.equal(#AC.Recipes.List(),1)
        m.ready=false; m:Event("SKILL_LINES_CHANGED")
        T.equal(#AC.Recipes.List(),0)
    end)
    T.test("Recipes: repeated identical reagents aggregate correctly",function()
        local m,AC=setup()
        m.schematics[300].reagentSlotSchematics[2]={required=true,reagentType=1,quantityRequired=2,reagents={{itemID=500}}}
        assert(AC.Recipes.ScanOpenProfession())
        T.equal(find(AC,"craft")[1].materials[1].required,5)
    end)
    T.test("Recipes: protected output and protected/reserved reagents excluded",function()
        local m,AC=setup()
        m.bags[0][2]=slot(500,nil,false,3)
        assert(AC.Recipes.ScanOpenProfession())
        assert(AC.Exchange.AddOutgoing(THIRD,500,1))
        T.equal(find(AC,"craft")[1].materials[1].available,2)
        assert(AC.Exchange.AddProtection(THIRD,500,1,"quest"))
        local row=find(AC,"craft")[1]
        T.equal(row.materials[1].available,0)
        T.equal(row.materials[1].protected,true)
        T.equal(AC.Upgrades.RequestMaterials(ALT,1,"item:101",300),0)
        T.equal(#AC.Exchange.List("requests"),0)
        assert(AC.Exchange.AddProtection(ALT,101,1,"quest"))
        T.equal(next(find(AC,"craft")),nil)
    end)
    T.test("Recipes: request missing materials for crafter without duplicate requests",function()
        local m,AC=setup()
        m.bags[0][2]=slot(500,nil,true,1)
        assert(AC.Recipes.ScanOpenProfession())
        assert(AC.Exchange.AddRequest(500,1))
        T.equal(AC.Upgrades.RequestMaterials(ALT,1,"item:101",300),1)
        local r=AC.Exchange.List("requests",SELF)[1]
        T.equal(r.quantity,2)
        T.equal(#AC.Exchange.List("requests",ALT),0)
        T.equal(AC.Upgrades.RequestMaterials(ALT,1,"item:101",300),0)
        T.equal(r.quantity,2)
        T.equal(#AC.Exchange.List("outgoing"),0)
    end)
    T.test("Recipes: stale craft suggestion cannot create material requests",function()
        local m,AC=setup()
        assert(AC.Recipes.ScanOpenProfession()); assert(find(AC,"craft")[1])
        AC.Recipes.Clear()
        T.equal(AC.Upgrades.RequestMaterials(ALT,1,"item:101",300),nil)
        T.equal(#AC.Exchange.List("requests"),0)
    end)

    T.test("Recipes: trade-skill events scan while the viewer is closed",function()
        local m,AC,e=setup()
        T.equal(e.ACFrame:IsShown(),false)
        m:Event("TRADE_SKILL_LIST_UPDATE")
        T.equal(#AC.Recipes.List(),1)
        T.equal(#m.timers,0)
        T.equal(find(AC,"craft")[1].recipe.recipeID,300)
    end)
    T.test("Upgrade UI: selection shows adjacent candidate, no current-self upgrades",function()
        local m,AC,e=setup()
        e.SlashCmdList.AC()
        local b=AC.App.Upgrades.Buttons[1]
        T.equal(b:IsShown(),false)
        m:Dropdown()[1].func()
        T.equal(b:IsShown(),true)
        T.equal(b.candidate.item.itemID,101)
        T.equal(b.point[2],AC.App.Skin.EquipmentButtons[1])
        T.equal(AC.App.Skin.EquipmentButtons[1].link,"item:100")
        b:Fire("OnEnter")
        assert(contains(e.GameTooltip.lines,"Possible upgrade"))
        assert(contains(e.GameTooltip.lines,"Click: queue one"))
    end)
    T.test("Upgrade UI: ordinary click queues one and opens selected recipient's outgoing list",function()
        local m,AC,e=setup(function(m) m.bags[0]={slot(101,nil,false,2)} end)
        show(m,e)
        local b=AC.App.Upgrades.Buttons[1]
        m.shift=true; b:Fire("OnClick"); assert(m.chatLink:find("item:101",1,true))
        T.equal(#AC.Exchange.List("outgoing"),0)
        m.shift=false; b:Fire("OnClick")
        local records=AC.Exchange.List("outgoing",ALT,SELF)
        T.equal(#records,1); T.equal(records[1].quantity,1)
        T.equal(records[1].upgradeSlot,1)
        T.equal(AC.App.Exchange.Frame:IsShown(),true)
        T.equal(AC.App.Exchange.GetMode(),"outgoing")
        T.equal(AC.App.Exchange.GetVisibleRecords()[1].id,records[1].id)
        T.equal(b:IsShown(),false)
        b:Fire("OnClick")
        T.equal(records[1].quantity,1)
    end)
    T.test("Upgrade UI: queue click preserves an unsaved note",function()
        local m,AC,e=setup()
        show(m,e)
        AC.App.Exchange.Toggle()
        assert(m:FindText(e.ACExchangeFrame,"Notes")):Fire("OnClick")
        local draft=e.ACAdventureNotesScroll.scrollChild
        draft:SetText("Unsaved note draft")
        AC.App.Upgrades.Buttons[1]:Fire("OnClick")
        T.equal(#AC.Exchange.List("outgoing",ALT,SELF),1)
        T.equal(AC.App.Exchange.GetMode(),"notes")
        T.equal(draft:GetText(),"Unsaved note draft")
        T.equal(#AC.Exchange.List("notes"),0)
    end)
    T.test("Upgrade UI: legacy ctrl-click still queues one bag upgrade",function()
        local m,AC,e=setup()
        show(m,e); m.control=true
        AC.App.Upgrades.Buttons[1]:Fire("OnClick")
        T.equal(#AC.Exchange.List("outgoing",ALT,SELF),1)
    end)
    local function multipleGear(m)
        m.itemData[120]=gear("INVTYPE_CHEST",3,{ITEM_MOD_STAMINA_SHORT=7})
        m.itemData[121]=gear("INVTYPE_HEAD",3,{ITEM_MOD_STAMINA_SHORT=3,RESISTANCE0_NAME=28})
        m.bags[0]={slot(101,nil,false,2), slot(120,nil,false), slot(121,nil,false)}
    end
    T.test("Gear: bulk queues exact displayed suggestions once and retains per-slot reservations",function()
        local _,AC=setup(multipleGear)
        local displayed=find(AC)
        T.equal(displayed[1].item.itemID,101); T.equal(displayed[5].item.itemID,120)
        local added,skipped=AC.Upgrades.QueueSuggested(ALT,displayed)
        T.equal(added,2); T.equal(skipped,0)
        local records=AC.Exchange.List("outgoing",ALT,SELF)
        T.equal(#records,2)
        T.equal(records[1].upgradeSlot,1); T.equal(records[2].upgradeSlot,5)
        T.equal(records[1].quantity,1); T.equal(records[2].quantity,1)
        T.equal(next(find(AC)),nil)
        added,skipped=AC.Upgrades.QueueSuggested(ALT,displayed)
        T.equal(added,0); T.equal(skipped,2)
        T.equal(records[1].quantity,1)
        assert(AC.ExchangeStore.Initialize())
        assert(AC.Exchange.Remove("outgoing",records[1].id))
        T.equal(find(AC)[1].item.itemID,101)
        T.equal(find(AC)[5],nil)
    end)
    T.test("Gear: bulk skips stale protected candidate and does not substitute unseen alternative",function()
        local _,AC=setup(multipleGear)
        local displayed=find(AC)
        assert(AC.Exchange.AddProtection(ALT,101,1,"quest"))
        T.equal(find(AC)[1].item.itemID,121)
        local added,skipped=AC.Upgrades.QueueSuggested(ALT,displayed)
        T.equal(added,1); T.equal(skipped,1)
        local records=AC.Exchange.List("outgoing",ALT,SELF)
        T.equal(#records,1); T.equal(records[1].itemID,120)
        T.equal(AC.Exchange.IsProtected(101),true)
    end)
    T.test("Gear: bulk rejects stale recipient and changed bag stock",function()
        local m,AC=setup(multipleGear)
        local displayed=find(AC)
        local added,skipped=AC.Upgrades.QueueSuggested(THIRD,displayed)
        T.equal(added,0); T.equal(skipped,2)
        m.bags[0]={slot(121,nil,false)}
        added,skipped=AC.Upgrades.QueueSuggested(ALT,displayed)
        T.equal(added,0); T.equal(skipped,2)
        T.equal(#AC.Exchange.List("outgoing"),0)
    end)
    T.test("Gear: previously queued same item is not suggested again for recipient",function()
        local _,AC=setup(multipleGear)
        assert(AC.Exchange.AddOutgoing(ALT,101,1))
        T.equal(find(AC)[1].item.itemID,121)
        T.equal(AC.Upgrades.Queue(ALT,1,"item:101"),nil)
        T.equal(AC.Exchange.List("outgoing",ALT,SELF)[1].quantity,1)
        -- A different recipient's duplicate request may still receive a free copy.
        T.equal(#AC.Exchange.List("outgoing",THIRD,SELF),0)
    end)
    T.test("Gear: bulk reserves distinct ring slots, never duplicates a ring on another click",function()
        local _,AC=setup(function(m)
            m.bags[0]={slot(105,nil,false,2),slot(106,nil,false)}
        end)
        local displayed=find(AC)
        assert(displayed[11] and displayed[12])
        local added,skipped=AC.Upgrades.QueueSuggested(ALT,displayed)
        T.equal(added,2); T.equal(skipped,0)
        local records=AC.Exchange.List("outgoing",ALT,SELF)
        T.equal(#records,2)
        assert(records[1].itemID~=records[2].itemID)
        T.equal(records[1].upgradeSlot,11); T.equal(records[2].upgradeSlot,12)
        T.equal(next(find(AC)),nil)
    end)
    T.test("Gear: outgoing upgrade tags persist and reject conflicting slot markers",function()
        local _,AC=setup(multipleGear)
        assert(AC.Upgrades.Queue(ALT,1,"item:101"))
        T.equal(AC.Exchange.AddOutgoing(ALT,121,1,1),nil)
        T.equal(AC.Exchange.AddOutgoing(ALT,120,2,5),nil)
        T.equal(AC.Exchange.AddOutgoing(ALT,120,1,4),nil)
        T.equal(AC.Exchange.AddOutgoing(ALT,120,1,19),nil)
        assert(AC.ExchangeStore.Initialize())
        T.equal(AC.Exchange.List("outgoing",ALT,SELF)[1].upgradeSlot,1)
        assert(AC.Exchange.AddOutgoing(ALT,120,1))
        T.equal(AC.Exchange.List("outgoing",ALT,SELF)[2].upgradeSlot,nil)
    end)
    T.test("Gear: a pending two-handed suggestion prevents a conflicting off-hand suggestion",function()
        local m,AC,_,alt=setup(function(m)
            m.bags[0]={slot(109,nil,false)}
        end)
        -- The two-hander is eligible for an empty main-hand/off-hand pair.
        alt.equipped={}
        local displayed=find(AC)
        assert(displayed[16] and displayed[16].item.itemID==109)
        assert(AC.Upgrades.Queue(ALT,16,"item:109"))
        m.bags[0][2]=slot(110,nil,false)
        T.equal(find(AC)[17],nil)
    end)
    T.test("Upgrade UI: bulk button only outgoing Bags mode, reviews and removes records",function()
        local m,AC,e=setup(multipleGear)
        show(m,e)
        AC.App.Exchange.Toggle()
        AC.App.Exchange.OpenItems("requests")
        local button=assert(m:FindText(e.ACExchangeFrame,"Add suggested items"))
        T.equal(button:IsShown(),false)
        assert(m:FindText(e.ACExchangeFrame,"Send to alt")):Fire("OnClick")
        T.equal(button:IsShown(),true); T.equal(button.disabled,false)
        AC.App.Upgrades.Switch:Fire("OnClick")
        T.equal(button.disabled,true)
        button:Fire("OnClick")
        T.equal(#AC.Exchange.List("outgoing"),0)
        AC.App.Upgrades.Switch:Fire("OnClick")
        T.equal(button.disabled,false)
        button:Fire("OnClick")
        T.equal(#AC.App.Exchange.GetVisibleRecords(),2)
        button:Fire("OnClick")
        T.equal(#AC.Exchange.List("outgoing",ALT,SELF),2)
        -- Select the first queued icon explicitly for removal.
        local id=AC.App.Exchange.GetVisibleRecords()[1].id
        local function findCell(frame)
            if frame.record and frame.record.id==id then return frame end
            for _,c in ipairs(frame.children) do
                local found=findCell(c); if found then return found end
            end
        end
        assert(findCell(e.ACExchangeFrame)):Fire("OnClick")
        local remove=assert(m:FindText(e.ACExchangeFrame,"Remove"))
        remove:Fire("OnClick"); remove:Fire("OnClick")
        T.equal(#AC.Exchange.List("outgoing",ALT,SELF),1)
        T.equal(AC.App.Upgrades.Buttons[1]:IsShown(),true)
        m:Dropdown()[2].func()
        T.equal(button.disabled,true)
        button:Fire("OnClick")
        T.equal(#AC.Exchange.List("outgoing"),1)
    end)
    T.test("Upgrade UI: protection added while visible clears recommendation",function()
        local m,AC,e=setup()
        show(m,e); local b=AC.App.Upgrades.Buttons[1]; assert(b:IsShown())
        assert(AC.Exchange.AddProtection(ALT,101,1,"quest"))
        T.equal(b:IsShown(),false)
    end)
    T.test("Upgrade UI: mode toggle and recipe tooltip, ctrl-click requests materials",function()
        local m,AC,e=setup()
        show(m,e)
        AC.App.Upgrades.Switch:Fire("OnClick")
        T.equal(AC.App.Upgrades.GetMode(),"craft")
        local b=AC.App.Upgrades.Buttons[1]
        T.equal(b.candidate.source,"craft")
        b:Fire("OnEnter")
        assert(contains(e.GameTooltip.lines,"Blacksmithing")); assert(contains(e.GameTooltip.lines,"Missing available materials"))
        T.equal(b.mark:GetText(),"!")
        b:Fire("OnClick")
        T.equal(#AC.Exchange.List("requests"),0)
        T.equal(#AC.Exchange.List("outgoing"),0)
        m.control=true; b:Fire("OnClick")
        T.equal(AC.Exchange.List("requests",SELF)[1].quantity,3)
        AC.App.Upgrades.Switch:Fire("OnClick")
        T.equal(b.candidate.source,"bag")
    end)
    T.test("Upgrade UI: coalesced bag events refresh stale suggestions",function()
        local m,AC,e=setup()
        show(m,e); assert(AC.App.Upgrades.Buttons[1]:IsShown())
        m.bags[0]={}
        m:Event("BAG_UPDATE_DELAYED"); m:Event("BAG_UPDATE_DELAYED")
        T.equal(#m.timers,1)
        m.timers[1][2]()
        T.equal(AC.App.Upgrades.Buttons[1]:IsShown(),false)
    end)
    T.test("Upgrade UI: switching alt removes previous recipient suggestions",function()
        local m,AC,e=setup()
        show(m,e); assert(AC.App.Upgrades.Buttons[1]:IsShown())
        m:Dropdown()[3].func()
        T.equal(AC.App.GetSelectedKey(),THIRD)
        T.equal(AC.App.Upgrades.Buttons[1]:IsShown(),false)
    end)
    T.test("AC-006: shield upgrade compares armour and stamina rather than item level",function()
        local m,AC,_,alt=setup(function(m) m.bags[0]={slot(110,nil,false)} end)
        alt.equipped[17]={itemID=107}
        m.itemData[114]=gear("INVTYPE_SHIELD",6,{ITEM_MOD_STAMINA_SHORT=1,RESISTANCE0_NAME=5},{ilvl=200})
        alt.equipped[18]={itemID=114}
        T.equal(find(AC)[17].item.itemID,110)
        alt.equipped[17]={itemID=109}; T.equal(find(AC)[17],nil)
    end)

end
