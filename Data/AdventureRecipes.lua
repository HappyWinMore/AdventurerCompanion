-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local _, AC = ...
local R, D = {}, AC.Destinations
AC.AdventureRecipes = R

local function openProfession()
    local api = _G.C_TradeSkillUI
    if not api or D.Read(api.IsTradeSkillReady) ~= true or D.Read(api.IsTradeSkillLinked) ~= false
        or D.Read(api.IsTradeSkillGuild) ~= false then return nil end
    local p = D.Read(api.GetBaseProfessionInfo)
    if type(p) ~= "table" or not AC.Items.PositiveInteger(p.professionID) or not D.Text(p.professionName)
        or not AC.Items.PositiveInteger(p.skillLevel) then return nil end
    return p,api
end

local function recipe(p, api, id)
    local info = D.Read(api.GetRecipeInfo,id)
    if type(info) ~= "table" or info.learned ~= true or info.recipeID ~= id or not D.Text(info.name) then return nil end
    return {kind="recipe",recipeID=id,professionID=p.professionID,profession=p.professionName,
        name=info.name, icon=type(info.icon)=="number" and info.icon or nil}
end

function R.Known()
    local p,api=openProfession()
    local result={}
    if not p then return result,"Open your own learned crafting profession." end
    local ids=D.Read(api.GetAllRecipeIDs)
    if type(ids)~="table" or #ids>5000 then return result,"Recipe list unavailable." end
    local seen={}
    for _, id in ipairs(ids) do
        if type(id)=="number" and AC.Items.PositiveInteger(id) and not seen[id] then
            seen[id]=true
            local item=recipe(p,api,id)
            if item then result[#result+1]=item end
        end
    end
    table.sort(result,function(a,b) if a.name==b.name then return a.recipeID<b.recipeID end return a.name<b.name end)
    return result
end

function R.Bookmark(id)
    for _, item in ipairs(R.Known()) do
        if item.recipeID==id then return item end
    end
    return nil,"Recipe is not verified learned in your own open profession."
end

local pending
local function sameProfession(a)
    local p, api = openProfession()
    if not p or p.professionID ~= a.professionID then return nil,"Open the bookmarked profession first." end
    local ids = D.Read(api.GetAllRecipeIDs)
    if type(ids)~="table" or #ids==0 or #ids>5000 then return nil,"Recipe list not ready." end
    for _,id in ipairs(ids) do
        if id==a.recipeID then
            if recipe(p,api,id) then return api end
            return false,"Recipe is not currently verified as learned."
        end
    end
    return false,"Recipe not found in your current profession."
end

local function selectRecipe(a, api)
    if type(api.OpenRecipe)~="function" then return nil,"Open the profession and select "..a.name.." manually." end
    local ok=pcall(api.OpenRecipe,a.recipeID)
    if not ok then return nil,"Client refused recipe selection; select it manually." end
    return true,"Recipe selection requested: "..a.name
end

function R.Open(a)
    pending=nil
    if not AC.NoteAttachments.Valid(a) or a.kind~="recipe" then return nil,"Invalid recipe bookmark." end
    if InCombatLockdown and InCombatLockdown() then return nil,"Leave combat first." end
    local key=AC.Characters.GetCurrentKey()
    if not key then return nil,"Current character unavailable." end
    local api,why=sameProfession(a)
    if api then return selectRecipe(a,api) end
    if api==false then return nil,why end
    local owns=false
    local professions=D.Read(AC.Professions.Read)
    for _,p in ipairs(type(professions)=="table" and professions or {}) do
        if p.skillLine==a.professionID and type(p.rank)=="number" and p.rank>0 then owns=true end
    end
    if not owns then return nil,"Profession not verified for this character. Recipe was saved by "..(a.discoveredBy or "another alt").."." end
    api=_G.C_TradeSkillUI
    if not api or type(api.OpenTradeSkill)~="function" then return nil,"Open "..a.profession.." manually, then click the bookmark." end
    local token={a=a,owner=key}
    if _G.C_Timer and C_Timer.After then pending=token end
    local ok, opened=pcall(api.OpenTradeSkill,a.professionID)
    if not ok or opened~=true then pending=nil; return nil,"Profession could not be opened; open it manually." end
    -- Handle synchronous completion, then wait only for the selected
    -- profession/owner and bounded event-driven readiness.
    if pending==token then
        local ready=sameProfession(a)
        if ready then pending=nil; return selectRecipe(a,ready) end
        C_Timer.After(4,function()
            if pending==token then pending=nil; print("AC: Recipe data not ready; click the bookmark again.") end
        end)
        return true,"Opening "..a.profession.."; waiting for verified recipe data."
    end
    return true,"Profession opened; if necessary click the bookmark again."
end

local frame=CreateFrame("Frame")
for _,event in ipairs({"TRADE_SKILL_SHOW","TRADE_SKILL_LIST_UPDATE","TRADE_SKILL_CLOSE","PLAYER_ENTERING_WORLD","PLAYER_LOGOUT"}) do
    pcall(frame.RegisterEvent,frame,event)
end
frame:SetScript("OnEvent",function(_,event)
    local token=pending
    if not token then return end
    if event=="TRADE_SKILL_CLOSE" or event=="PLAYER_ENTERING_WORLD" or event=="PLAYER_LOGOUT"
        or AC.Characters.GetCurrentKey()~=token.owner or (InCombatLockdown and InCombatLockdown()) then
        pending=nil; return
    end
    local api,why=sameProfession(token.a)
    if api then
        pending=nil
        local _,message=selectRecipe(token.a,api)
        print("AC: "..message)
    elseif api==false then
        -- Recipe absence could be temporary during opening; wait for the
        -- next update/timeout, never select an unverified recipe.
    end
end)

-- Recipe items are classified by numeric item class, not usability by the
-- current character. This is what permits cross-profession vendor reminders.
local professions={
    [1]={"Leatherworking",165},[2]={"Tailoring",197},[3]={"Engineering",202},
    [4]={"Blacksmithing",164},[5]={"Cooking",185},[6]={"Alchemy",171},
    [7]={"First Aid",129},[8]={"Enchanting",333},[9]={"Fishing",356},
    [10]={"Jewelcrafting",755},[11]={"Inscription",773},
}
function R.RecipeItem(value)
    local item=AC.Items.Identity(value)
    if not item then return nil,"Enter a recipe item link or ID." end
    local getter=_G.C_Item and C_Item.GetItemInfoInstant or _G.GetItemInfoInstant
    if type(getter)~="function" then return nil,"Recipe item classification unavailable." end
    local ok,id,_,_,_,icon,class,sub=pcall(getter,item.itemLink)
    if not ok or id~=item.itemID or class~=9 then return nil,"Not a verified recipe item (or item information not cached)." end
    local pr=professions[sub]
    local name=AC.Items.Name(item)
    if not D.Text(name) then name="Recipe item "..item.itemID end
    return {kind="vendor",itemID=item.itemID,itemKey=item.itemKey,itemLink=item.itemLink,name=name,
        icon=type(icon)=="number" and icon or nil,profession=pr and pr[1] or "Unknown",
        professionID=pr and pr[2] or nil,state="outstanding"}
end

local function merchantOpen()
    return _G.MerchantFrame and MerchantFrame:IsShown()
end

function R.MerchantItems()
    local result={}
    if not merchantOpen() then return result,"Open the vendor window first." end
    local n=D.Read(_G.GetMerchantNumItems)
    if type(n)~="number" or n<0 or n>5000 or n~=math.floor(n) then return result,"Merchant list unavailable." end
    for i=1,n do
        local item=R.RecipeItem(D.Read(_G.GetMerchantItemLink,i))
        if item then item.index=i; result[#result+1]=item end
    end
    return result,#result==0 and "No verified recipe items found; use a manual item ID/link if necessary." or nil
end

function R.VendorBookmark(index, expected)
    if not merchantOpen() or not AC.Items.PositiveInteger(index,5000) then return nil,"Merchant no longer open." end
    local count=D.Read(_G.GetMerchantNumItems)
    if type(count)~="number" or index>count then return nil,"Merchant list changed; refresh." end
    local a,why=R.RecipeItem(D.Read(_G.GetMerchantItemLink,index))
    if not a or a.itemKey~=expected then return nil,why or "Merchant list changed; refresh." end
    local p,err=D.Capture(true,"npc")
    if not p then return nil,"Vendor identity/location unavailable. Use manual recipe ID and Mark near NPC. "..err end
    a.destination=p
    local api=_G.C_MerchantFrame
    local info=D.Read(api and api.GetItemInfo,index)
    if type(info)=="table" then
        if info.hasExtendedCost==false and info.currencyID==nil and type(info.price)=="number"
            and info.price>=0 and info.price==math.floor(info.price) then a.price=info.price end
        if type(info.numAvailable)=="number" and info.numAvailable>=-1
            and info.numAvailable==math.floor(info.numAvailable) then a.stock=info.numAvailable end
        if type(info.stackCount)=="number" and AC.Items.PositiveInteger(info.stackCount) then a.pack=info.stackCount end
    end
    a.observed=time()
    return a
end

function R.Suggest(a,key)
    local meta=AC.Metadata.Get(key)
    if not meta or type(meta.professions)~="table" then return "profession unknown" end
    for _,p in ipairs(meta.professions) do
        if type(p)=="table" and ((a.professionID and p.skillLine==a.professionID)
            or (not p.skillLine and p.name==a.profession)) then
            return "profession match, skill "..tostring(p.rank or "?").."; learned unknown"
        end
    end
    return "no matching saved profession; learned unknown"
end
