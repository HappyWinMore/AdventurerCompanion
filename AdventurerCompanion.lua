-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Unauthorised copying, modification, redistribution,
-- or republication of this software is prohibited
-- without prior written permission from the copyright owner.

local addonName, AC = ...

-- Persistent addon settings
local function initialiseSettings()
    if type(AC_SETTINGS) ~= "table" then
        AC_SETTINGS = {}
    end

    if type(AC_SETTINGS.minimap) ~= "table" then
        AC_SETTINGS.minimap = {}
    end

    if AC_SETTINGS.minimap.hide == nil then
        AC_SETTINGS.minimap.hide = false
    end
end

local settingsLoader = CreateFrame("Frame")
settingsLoader:RegisterEvent("ADDON_LOADED")

settingsLoader:SetScript("OnEvent", function(self, event, addonName)
    if addonName == "AdventurerCompanion" then
        initialiseSettings()
        self:UnregisterEvent("ADDON_LOADED")
    end
end)

-- Main window and native character dropdown
local f = CreateFrame('Frame','ACFrame',UIParent,'BasicFrameTemplateWithInset')
f:SetSize(490,490); f:SetPoint('CENTER'); f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag('LeftButton'); f:SetScript('OnDragStart',f.StartMoving); f:SetScript('OnDragStop',f.StopMovingOrSizing); f:Hide()
local title=f:CreateFontString(nil,'OVERLAY','GameFontHighlight'); title:SetPoint('TOP',0,-7); title:SetText('Adventurer Companion')
tinsert(UISpecialFrames,'ACFrame')
-- Settings window
local settings = CreateFrame(
    "Frame",
    "ACSettingsFrame",
    UIParent,
    "BasicFrameTemplateWithInset"
)

settings:SetSize(380, 260)
settings:SetPoint("CENTER")
settings:SetMovable(true)
settings:SetClampedToScreen(true)
settings:EnableMouse(true)
settings:RegisterForDrag("LeftButton")
settings:SetScript("OnDragStart", settings.StartMoving)
settings:SetScript("OnDragStop", settings.StopMovingOrSizing)
settings:Hide()

tinsert(UISpecialFrames, "ACSettingsFrame")

local settingsTitle = settings:CreateFontString(
    nil, "OVERLAY", "GameFontHighlight"
)

settingsTitle:SetPoint("TOP", 0, -7)
settingsTitle:SetText("Adventurer Companion - Settings")

-- General settings heading
local generalHeading = settings:CreateFontString(
    nil, "OVERLAY", "GameFontNormalLarge"
)

generalHeading:SetPoint("TOPLEFT", 20, -40)
generalHeading:SetText("General")

-- Minimap visibility
local minimapCheckbox = CreateFrame(
    "CheckButton",
    "ACMinimapCheckbox",
    settings,
    "UICheckButtonTemplate"
)

minimapCheckbox:SetPoint("TOPLEFT", 20, -65)
minimapCheckbox.Text:SetText("Show minimap button")

minimapCheckbox:SetScript("OnClick", function(self)
    AC_SETTINGS.minimap.hide = not self:GetChecked()

    local dbIcon = LibStub and
        LibStub:GetLibrary("LibDBIcon-1.0", true)

    if dbIcon and dbIcon:IsRegistered("Adventurer Companion") then
        if AC_SETTINGS.minimap.hide then
            dbIcon:Hide("Adventurer Companion")
        else
            dbIcon:Show("Adventurer Companion")
        end
    end
end)

settings:SetScript("OnShow", function()
    minimapCheckbox:SetChecked(
        not AC_SETTINGS.minimap.hide
    )
end)

-- Keybindings heading
local keybindHeading = settings:CreateFontString(
    nil, "OVERLAY", "GameFontNormalLarge"
)

keybindHeading:SetPoint("TOPLEFT", 20, -115)
keybindHeading:SetText("Keybindings")

-- Keybinding controls
local bindingLabel = settings:CreateFontString(
    nil, "OVERLAY", "GameFontHighlight"
)

bindingLabel:SetPoint("TOPLEFT", 20, -150)
bindingLabel:SetText("Toggle Window")

local bindingButton = CreateFrame(
    "Button", nil, settings, "UIPanelButtonTemplate"
)

bindingButton:SetSize(125, 26)
bindingButton:SetPoint("TOPRIGHT", -75, -143)

local clearBindingButton = CreateFrame(
    "Button", nil, settings, "UIPanelButtonTemplate"
)

clearBindingButton:SetSize(55, 26)
clearBindingButton:SetPoint(
    "LEFT", bindingButton, "RIGHT", 5, 0
)
clearBindingButton:SetText("Clear")

local bindingStatus = settings:CreateFontString(
    nil, "OVERLAY", "GameFontHighlightSmall"
)

bindingStatus:SetPoint("TOPLEFT", 20, -185)
bindingStatus:SetWidth(340)
bindingStatus:SetJustifyH("LEFT")

local capturingBinding = false
local waitingForKeyRelease = false

local function refreshBinding()
    local key = GetBindingKey("AC_TOGGLE")

    bindingButton:SetText(key or "Not assigned")
end

local function stopBindingCapture()
    capturingBinding = false
    waitingForKeyRelease = false
    bindingButton:EnableKeyboard(false)
    bindingButton:SetPropagateKeyboardInput(true)
    refreshBinding()
end

local function clearExistingBindings()
    local keys = { GetBindingKey("AC_TOGGLE") }

    for _, key in ipairs(keys) do
        SetBinding(key)
    end
end

bindingButton:SetScript("OnClick", function()
    if InCombatLockdown() then
        bindingStatus:SetText(
            "Cannot change bindings during combat."
        )
        return
    end

    capturingBinding = true
    bindingButton:SetText("Press a key...")
    bindingStatus:SetText("Press Escape to cancel.")
    bindingButton:EnableKeyboard(true)
    bindingButton:SetPropagateKeyboardInput(false)
end)

bindingButton:SetScript("OnKeyDown", function(_, key)
    if not capturingBinding then
        return
    end

    if key == "ESCAPE" then
        stopBindingCapture()
        bindingStatus:SetText("Binding cancelled.")
        return
    end

    if key == "LSHIFT" or key == "RSHIFT"
        or key == "LCTRL" or key == "RCTRL"
        or key == "LALT" or key == "RALT" then
        return
    end

    if InCombatLockdown() then
        stopBindingCapture()
        bindingStatus:SetText(
            "Cannot change bindings during combat."
        )
        return
    end

    if IsShiftKeyDown() then
        key = "SHIFT-" .. key
    end

    if IsControlKeyDown() then
        key = "CTRL-" .. key
    end

    if IsAltKeyDown() then
        key = "ALT-" .. key
    end

    local existing = GetBindingAction(key)

    if existing and existing ~= ""
        and existing ~= "AC_TOGGLE" then

        stopBindingCapture()
        bindingStatus:SetText(
            key .. " is already assigned."
        )
        return
    end

    if SetBinding(key, "AC_TOGGLE") then
        local first, second = GetBindingKey("AC_TOGGLE")

        if first and first ~= key then
            SetBinding(first)
        end

        if second and second ~= key then
            SetBinding(second)
        end

        SaveBindings(GetCurrentBindingSet())
        bindingStatus:SetText("Keybinding saved.")
    else
        bindingStatus:SetText("Unable to assign key.")
    end

    capturingBinding = false
    waitingForKeyRelease = true
    refreshBinding()
end)

bindingButton:SetScript("OnKeyUp", function()
    if waitingForKeyRelease then
        stopBindingCapture()
    end
end)

clearBindingButton:SetScript("OnClick", function()
    if InCombatLockdown() then
        bindingStatus:SetText(
            "Cannot change bindings during combat."
        )
        return
    end

    stopBindingCapture()
    clearExistingBindings()
    SaveBindings(GetCurrentBindingSet())
    refreshBinding()
    bindingStatus:SetText("Keybinding cleared.")
end)

settings:HookScript("OnShow", function()
    refreshBinding()
    bindingStatus:SetText("")
end)

settings:HookScript("OnHide", function()
    stopBindingCapture()
end)

-- Return to main viewer
local backButton = CreateFrame(
    "Button", nil, settings, "UIPanelButtonTemplate"
)

backButton:SetSize(130, 26)
backButton:SetPoint("BOTTOMLEFT", 15, 15)
backButton:SetText("Back to Viewer")

backButton:SetScript("OnClick", function()
    settings:Hide()
    f:Show()
end)

-- Settings window navigation
local function openSettings()
    f:Hide()
    settings:Show()
end

local function toggleSettings()
    if settings:IsShown() then
        settings:Hide()
    else
        openSettings()
    end
end

-- Main window settings button
local settingsButton = CreateFrame("Button", nil, f)

settingsButton:SetSize(20, 20)
settingsButton:SetPoint(
    "RIGHT", f.CloseButton, "LEFT", -5, 0
)

settingsButton:SetNormalTexture(
    "Interface\\Buttons\\UI-OptionsButton"
)

settingsButton:SetHighlightTexture(
    "Interface\\Buttons\\ButtonHilight-Square",
    "ADD"
)

settingsButton:SetScript("OnClick", openSettings)

settingsButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText("Settings")
    GameTooltip:Show()
end)

settingsButton:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

local dd=CreateFrame('Frame','ACCharacterDropdown',f,'UIDropDownMenuTemplate'); dd:SetPoint('TOP',0,-35); UIDropDownMenu_SetWidth(dd,300)
local function enlargeDropdown()
 local text=dd.Text or _G['ACCharacterDropdownText']
 if text then local font,_,flags=text:GetFont(); if font then text:SetFont(font,16,flags) end end
end
enlargeDropdown()
-- Extend the existing arrow button's hit area over the dropdown field.
-- Keep its native click handler and artwork (including Ellesmere compatibility).
local dropdownButton=dd.Button or _G['ACCharacterDropdownButton']
if dropdownButton then
 dropdownButton:SetHitRectInsets(-300,0,-2,-2)
end
local status=f:CreateFontString(nil,'OVERLAY','GameFontNormal'); status:SetPoint('TOP',0,-85)

-- Equipment slot definitions and icon rendering
local slots={'HeadSlot','NeckSlot','ShoulderSlot','ShirtSlot','ChestSlot','WaistSlot','LegsSlot','FeetSlot','WristSlot','HandsSlot','Finger0Slot','Finger1Slot','Trinket0Slot','Trinket1Slot','BackSlot','MainHandSlot','SecondaryHandSlot','RangedSlot','TabardSlot'}
local labels={'Head','Neck','Shoulders','Shirt','Chest','Waist','Legs','Feet','Wrists','Hands','Ring 1','Ring 2','Trinket 1','Trinket 2','Back','Main Hand','Off Hand','Ranged','Tabard'}
local left={1,2,3,15,5,4,19,9}; local right={10,6,7,8,11,12,13,14}; local bottom={16,17,18}; local buttons={}; local selected
local function make(id,x,y)
 local b=CreateFrame('Button',nil,f); b:SetSize(38,38); b:SetPoint('TOPLEFT',x,y)
 local icon=b:CreateTexture(nil,'ARTWORK'); icon:SetAllPoints(); b.icon=icon
 local border=b:CreateTexture(nil,'OVERLAY'); border:SetTexture('Interface\\Buttons\\UI-ActionButton-Border'); border:SetBlendMode('ADD'); border:SetPoint('CENTER'); border:SetSize(65,65); border:Hide(); b.border=border
 b:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_RIGHT'); if self.link then GameTooltip:SetHyperlink(self.link) else GameTooltip:SetText(labels[id]) end; GameTooltip:Show() end)
 b:SetScript('OnLeave',function() GameTooltip:Hide() end)
 b:RegisterForClicks('LeftButtonUp'); b:SetScript('OnClick',function(self) if self.link and IsShiftKeyDown() and ChatEdit_InsertLink then ChatEdit_InsertLink(self.link) end end)
 buttons[id]=b
end
for i,id in ipairs(left) do make(id,10,-105-(i-1)*40) end
for i,id in ipairs(right) do make(id,442,-105-(i-1)*40) end
for i,id in ipairs(bottom) do make(id,226+(i-2)*125,-440) end

-- Syndicator data access and supplementary character metadata
local function chars() return type(SYNDICATOR_DATA)=='table' and SYNDICATOR_DATA.Characters or {} end
-- Supplementary metadata only; equipment remains owned by Syndicator.
local function metadata(key)
 return type(AC_DATA)=='table' and type(AC_DATA[key])=='table' and AC_DATA[key] or nil
end
local function characterText(key)
 if not key then return 'No characters' end
 local c=chars()[key]; local d=c and c.details or {}; local m=metadata(key)
 local name=tostring(key)..(m and m.level and (' - Lv '..m.level) or '')
 local color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[d.className]
 if color then return string.format('|cff%02x%02x%02x%s|r',math.floor(color.r*255+0.5),math.floor(color.g*255+0.5),math.floor(color.b*255+0.5),name) end
 return name
end

-- Character information panel
local panel=CreateFrame('Frame',nil,f)
panel:SetSize(300,300); panel:SetPoint('CENTER',f,'CENTER',0,-5)
local fields={}
local function field(x,y,w,align)
 local t=panel:CreateFontString(nil,'OVERLAY','GameFontHighlight')
 t:SetPoint('TOPLEFT',x,y); t:SetWidth(w); t:SetJustifyH(align or 'LEFT')
 fields[#fields+1]=t; return t
end
local function sizeFields()
 for _,t in ipairs(fields) do local font,_,flags=t:GetFont(); if font then t:SetFont(font,14,flags) end end
end
local heading=field(0,0,300,'CENTER')
local specLabel=field(0,-48,300); specLabel:SetText('|cffffd100Specialisation|r')
local specValue=field(0,-74,300)
local profLabel=field(0,-102,300); profLabel:SetText('|cffffd100Professions|r')
local rows={}
for i=1,6 do rows[i]={field(0,-102-i*27,165),field(170,-102-i*27,130)} end
sizeFields()
local function updateDetails(c)
 sizeFields()
 for _,t in ipairs(fields) do t:Hide() end
 if not c then return end
 local d=c.details or {}; local m=metadata(selected)
 local class=tostring(d.className or ''):lower():gsub('^%l',string.upper)
 heading:SetText(tostring(d.race or '')..' '..class)
 local color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[d.className]
 heading:SetTextColor(color and color.r or 1,color and color.g or 1,color and color.b or 1); heading:Show()
 specLabel:Show(); specValue:Show()
 if not m then specValue:SetText('Log into this character to collect details.'); return end
 specValue:SetText((m.spec or 'Not available')..(m.talents and (' ('..table.concat(m.talents,' / ')..')') or ''))
 profLabel:Show()
 if not m.professions or #m.professions==0 then rows[1][1]:SetText(m.professions and 'None recorded' or 'Not available'); rows[1][1]:Show(); return end
 for i,p in ipairs(m.professions) do
  if rows[i] then rows[i][1]:SetText(p.name); rows[i][2]:SetText(p.rank..'/'..p.maxRank); rows[i][1]:Show(); rows[i][2]:Show() end
 end
end

-- Character identity matching (including Forever split names)
local function currentKey()
 local name,unitRealm=UnitName('player')
 if type(name)~='string' or name=='' then return end
 local realm=GetRealmName and GetRealmName()
 local normalized=GetNormalizedRealmName and GetNormalizedRealmName()
 local function valid(r) return type(r)=='string' and r~='' end
 local function matches(candidate,allowUnitRealm)
  local match,preferred,count,preferredCount=nil,nil,0,0
  for k,c in pairs(chars()) do
   local d=type(c)=='table' and c.details
   if d and d.character==candidate then
    count=count+1; match=k
    if (allowUnitRealm and valid(unitRealm) and (d.realm==unitRealm or d.realmNormalized==unitRealm)) or (valid(realm) and d.realm==realm) or (valid(normalized) and d.realmNormalized==normalized) then
     preferredCount=preferredCount+1; preferred=k
    end
   end
  end
  if preferredCount==1 then return preferred,count end
  if count==1 then return match,count end
  return nil,count
 end
 local key,count=matches(name,true)
 if count>0 then return key end
 -- Forever may return the two parts of a character name separately.
 if valid(unitRealm) then return (matches(name..' '..unitRealm,false)) end
end
-- Talent definition data derived from WoWSims Forever (MIT).
-- https://github.com/wowsims/forever/tree/5f4c7691d250b2ad16e04bd00fa068a843f4c6da
-- The following mapping is excluded from the All Rights Reserved notice above.
--[=[
MIT License

Copyright (c) 2022 wowsims team

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
]=]
local talentTrees = {
 DRUID = {
  {name="Balance", ids={134384,134385,134386,134392,134388,134390,134387,134389,134391,134393,134394,142590,134395,134396,134397,134398}},
  {name="Feral Combat", ids={134399,134400,134404,134401,134402,134403,134406,134409,134405,134407,134413,134410,134412,134408,134416,134411,134414,134415,134417,145859}},
  {name="Restoration", ids={134418,134419,134383,134381,134380,134378,134377,134379,134376,134375,134373,134382,134372,134370,134374,134371}},
 },
 HUNTER = {
  {name="Beast Mastery", ids={134422,134438,134437,134436,134434,134435,134432,134431,134430,134429,134428,134427,134426,134425,134424,134423}},
  {name="Marksmanship", ids={134478,134477,134476,142622,134474,134473,134470,134471,134472,134469,134467,134464,134466,134465,134463,134462}},
  {name="Survival", ids={134461,134460,134459,134458,134457,134455,134456,134452,134451,134453,142607,134454,134448,134450,142606,134446,142605,134449}},
 },
 MAGE = {
  {name="Arcane", ids={135345,135343,135332,135342,135341,135340,135339,135338,135337,135336,135335,135334,135333,145958,135331,135330,135329,135328}},
  {name="Fire", ids={135326,135325,135324,135323,135322,135319,135321,135320,135327,135318,135317,135316,135315,135314,135313,135312,135311}},
  {name="Frost", ids={135310,135309,135308,135307,135304,135305,135306,135302,135301,135297,135300,135299,135298,135295,135296,135294,135293,135292}},
 },
 PALADIN = {
  {name="Holy", ids={134830,145961,134828,142623,134829,134822,134820,134824,135234,134819,142625,134825,142624,134818,145962,134816,134815}},
  {name="Protection", ids={134827,135151,135163,135162,135157,135150,135158,142626,135155,142630,135159,135161,135164,135153,135152,142631,142627}},
  {name="Retribution", ids={135237,135236,135235,135233,135231,135232,134826,135226,135229,135228,135230,135227,145960,135224,135223,142634,135222}},
 },
 PRIEST = {
  {name="Discipline", ids={142599,135380,135379,135378,142598,135367,135375,135372,135374,135376,135373,135371,135368,135369,135364,135365,135370,135366}},
  {name="Holy", ids={135397,135396,142601,135394,135393,135392,135391,135390,135389,135388,135387,135386,135385,135384,135383,135382,135381}},
  {name="Shadow", ids={142597,135362,135363,135361,135360,135359,135358,135356,135355,135353,135350,135351,135354,135349,142600,135348,135347}},
 },
 ROGUE = {
  {name="Assassination", ids={135272,135253,135252,135251,135247,135269,135250,135248,135246,135244,135245,135243,145964,135242,135241,135240,135239}},
  {name="Combat", ids={135238,135271,145370,135249,135268,135267,135262,135266,135265,135289,135263,138268,135256,135260,145965,135258,135257,135270,135254}},
  {name="Subtlety", ids={135281,135291,135290,135275,135286,135279,135287,135285,135273,135282,135283,135284,142619,135277,135276,135278,135280,142618}},
 },
 SHAMAN = {
  {name="Elemental", ids={134234,134233,134230,134228,134232,134231,134229,134226,134225,134224,134223,134222,134221,134220,134227,134219}},
  {name="Enhancement", ids={134218,134214,134217,134215,134216,134212,134211,134210,134209,134207,134208,134204,134213,134206,134205,134203,134202,134201}},
  {name="Restoration", ids={134200,134190,134195,134197,134196,134198,134192,134194,134193,134199,134191,134189,134188,134187,134186,134185}},
 },
 WARLOCK = {
  {name="Affliction", ids={135452,135456,135455,135454,135453,135451,135450,135449,135447,135448,142628,135445,135444,135443,135442,135441,135440}},
  {name="Demonology", ids={135436,135439,135438,135437,135433,135435,135434,135430,135432,135431,135429,135428,135426,135427,135425,135423,135424,135422,135421}},
  {name="Destruction", ids={135412,135420,135419,135416,135418,135417,135414,135415,135413,135410,135411,135409,135407,135408,135406,135405}},
 },
 WARRIOR = {
  {name="Arms", ids={135489,135488,135487,135486,135485,135483,135482,135481,135480,135479,135478,141974,135476,135475,142604,135473,135472}},
  {name="Fury", ids={135469,135470,142603,135468,135484,135466,135465,135462,135464,145966,135463,135509,135458,145863,135457,135508,135459,135461}},
  {name="Protection", ids={135505,135507,145864,135506,135500,135503,135501,135502,135498,142602,135499,135497,135494,135495,135496,135492,135493,135490}},
 },
}

-- Talent collection and compatibility fallbacks
local function readForeverTalents()
 if not C_ClassTalents or not C_Traits or not C_ClassTalents.GetActiveConfigID or not C_Traits.GetConfigInfo or not C_Traits.GetTreeNodes or not C_Traits.GetNodeInfo or not C_Traits.GetEntryInfo then return end
 local _,class=UnitClass('player'); local trees=talentTrees[class]
 if not trees then return end
 local config=C_ClassTalents.GetActiveConfigID(); if not config then return end
 local info=C_Traits.GetConfigInfo(config); if not info or not info.treeIDs or #info.treeIDs==0 then return end
 local lookup,points,seen={}, {0,0,0}, {}
 for i,tree in ipairs(trees) do for _,id in ipairs(tree.ids) do lookup[id]=i end end
 local scanned=0
 for _,treeID in ipairs(info.treeIDs) do
  local nodes=C_Traits.GetTreeNodes(treeID); if not nodes or #nodes==0 then return end
  for _,id in ipairs(nodes) do
   if not seen[id] then
    seen[id]=true
    local node=C_Traits.GetNodeInfo(config,id)
    if not node or type(node.activeRank)~='number' then return end
    scanned=scanned+1
    if node.activeRank>0 then
     local entryID=(node.activeEntry and node.activeEntry.entryID) or (node.entryIDs and #node.entryIDs==1 and node.entryIDs[1])
     local entry=entryID and C_Traits.GetEntryInfo(config,entryID)
     local index=entry and lookup[entry.definitionID]
     if not index then return end -- Never publish incomplete point totals.
     points[index]=points[index]+node.activeRank
    end
   end
  end
 end
 if scanned==0 then return end
 local best=math.max(points[1],points[2],points[3]); if best==0 then return 'No talents allocated',points end
 local winner,count=nil,0
 for i,p in ipairs(points) do if p==best then winner=i; count=count+1 end end
 return count>1 and 'Mixed talents' or trees[winner].name,points
end
local function readTalents()
 local spec,points=readForeverTalents()
 if spec then return spec,points end
 if GetNumTalentTabs and GetTalentTabInfo then
  local count=GetNumTalentTabs(); local points={}; local best=0; local spec; local tied=false
  if type(count)=='number' and count>0 then
   for i=1,count do
    local a,b,c,d,e=GetTalentTabInfo(i)
    local name,p
    if type(a)=='string' then name,p=a,c elseif type(b)=='string' then name,p=b,e end
    if type(name)=='string' and type(p)~='number' and GetNumTalents and GetTalentInfo then
     p=0; for j=1,GetNumTalents(i) do local _,_,_,_,rank=GetTalentInfo(i,j); if type(rank)~='number' then return end; p=p+rank end
    end
    if type(name)~='string' or type(p)~='number' then return end
    points[i]=p
    if p>best then best=p; spec=name; tied=false elseif p==best and p>0 then tied=true end
   end
   return tied and 'Mixed talents' or spec or 'No talents allocated',points
  end
 end
 if GetSpecialization and GetSpecializationInfo then
  local index=GetSpecialization(); if index then local _,name=GetSpecializationInfo(index); return name end
 end
end

-- Profession snapshot collection
local function readProfessions()
 if GetProfessions and GetProfessionInfo then
  local result={}; local ids={GetProfessions()}
  for i=1,6 do
   if ids[i] then
    local name,_,rank,maxRank=GetProfessionInfo(ids[i])
    if name and type(rank)=='number' and type(maxRank)=='number' then result[#result+1]={name=name,rank=rank,maxRank=maxRank} end
   end
  end
  return result
 end
end

-- Update the logged-in character only
local function collect()
 local key=currentKey(); local level=UnitLevel('player')
 if not key or not level or level<1 then return end
 if type(AC_DATA)~='table' then AC_DATA={} end
 local m=metadata(key) or {}; AC_DATA[key]=m; m.level=level
 local ok,spec,points=pcall(readTalents)
 if ok and spec then m.spec=spec; m.talents=points end
 local success,professions=pcall(readProfessions)
 if success and professions and (#professions>0 or not m.professions) then m.professions=professions end
 m.updated=time()
end

-- Refresh selected character equipment and information
local function refresh()
 local c=chars()[selected]; local gear=c and c.equipped
 updateDetails(c)
 UIDropDownMenu_SetText(dd,characterText(selected))
 enlargeDropdown()
 status:SetText(not c and 'No character selected' or type(gear)~='table' and 'No saved equipment snapshot' or '')
 for id,b in pairs(buttons) do
  local entry=type(gear)=='table' and gear[id+1]; local link=type(entry)=='table' and (entry.itemLink or entry.hyperlink or entry.link or entry.itemID or entry.itemId) or entry
  if type(link)=='number' then link='item:'..link end
  if type(link)~='string' or not link:find('item:',1,true) then link=nil end
  b.link=link; b.border:Hide()
  local empty; if GetInventorySlotInfo then local ok,_,tex=pcall(GetInventorySlotInfo,slots[id]); if ok then empty=tex end end; local texture=link and type(entry)=='table' and entry.iconTexture
  b.icon:SetTexture(texture or empty or 'Interface\\Icons\\INV_Misc_QuestionMark'); b.icon:SetDesaturated(not link)
  if link then local q=type(entry)=='table' and entry.quality; if q and q>1 then local colors=ITEM_QUALITY_COLORS; local color=colors and colors[q]; if color then b.border:SetVertexColor(color.r,color.g,color.b); b.border:Show() end end end
 end
end

-- Character selection and window lifecycle
local function keys() local t={} for k,v in pairs(chars()) do if type(v)=='table' then t[#t+1]=k end end table.sort(t,function(a,b) return tostring(a)<tostring(b) end); return t end
UIDropDownMenu_Initialize(dd,function() for _,k in ipairs(keys()) do local key=k; local info=UIDropDownMenu_CreateInfo(); info.text=characterText(key); info.checked=selected==key; info.func=function() selected=key; refresh() end; UIDropDownMenu_AddButton(info) end end)
f:SetScript('OnShow',function() collect(); selected=currentKey() or (chars()[selected] and selected) or keys()[1]; refresh() end)
f:RegisterEvent('GET_ITEM_INFO_RECEIVED'); f:SetScript('OnEvent',function() if f:IsShown() then refresh() end end)

-- Event-driven metadata collection
local collector=CreateFrame('Frame')
for _,event in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_LEVEL_UP','PLAYER_TALENT_UPDATE','TRAIT_CONFIG_UPDATED','CHARACTER_POINTS_CHANGED','ACTIVE_TALENT_GROUP_CHANGED','PLAYER_SPECIALIZATION_CHANGED','SKILL_LINES_CHANGED','TRADE_SKILL_LIST_UPDATE','PLAYER_LOGOUT'}) do
 pcall(collector.RegisterEvent,collector,event)
end
collector:SetScript('OnEvent',function(_,event)
 collect()
 if event=='PLAYER_ENTERING_WORLD' and C_Timer and C_Timer.After then
  C_Timer.After(2,function() collect(); if f:IsShown() then refresh() end end)
 end
 if event~='PLAYER_LOGOUT' and f:IsShown() then refresh() end
end)

-- Support diagnostics and slash commands
SLASH_ACDEBUG1='/acdebug'; SlashCmdList.ACDEBUG=function()
 collect()
 local key=currentKey(); local m=key and metadata(key)
 local playerName,playerRealm=UnitName('player')
 print('AC player: ['..tostring(playerName)..'] realm: ['..tostring(playerRealm)..']')
 print('AC matched key:', tostring(key), 'selected:', tostring(selected))
 local count=0; for k,v in pairs(type(AC_DATA)=='table' and AC_DATA or {}) do
  if type(v)=='table' then count=count+1; print('AC record:',k,'level:',tostring(v.level),'professions:',tostring(v.professions and #v.professions)) end
 end
 print('AC total records:',count)
 local sm=metadata(selected); print('AC selected professions:',tostring(sm and sm.professions and #sm.professions))
 print('AC trait APIs:',type(C_Traits),type(C_ClassTalents))
 print('AC talent APIs:',type(GetNumTalentTabs),type(GetTalentTabInfo),type(GetTalentInfo))
 print('AC saved level:', tostring(m and m.level), 'spec:', tostring(m and m.spec), 'professions:', tostring(m and m.professions and #m.professions))
end

-- Native keybinding labels
BINDING_HEADER_AC = "Adventurer Companion"
BINDING_NAME_AC_TOGGLE = "Toggle Adventurer Companion"

SLASH_AC1 = "/ac"

SlashCmdList.AC = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")

    if msg == "settings" then
        toggleSettings()
        return
    end

    settings:Hide()

    if f:IsShown() then
        f:Hide()
    else
        f:Show()
    end
end

-- Optional Ellesmere skin: preserve our own rarity overlays.
if EllesmereUI and EllesmereUI.RegisterSkin then
 EllesmereUI.RegisterSkin("AdventurerCompanion", function(S)
  S.Shell(f)

S.Shell(settings)

if settings.Inset and S.Inset then
    S.Inset(settings.Inset)
end

if settings.CloseButton and S.CloseButton then
    S.CloseButton(settings.CloseButton)
end

if S.Font then
    S.Font(settingsTitle)
    S.Font(generalHeading)
    S.Font(keybindHeading)
    S.Font(minimapCheckbox.Text)
end

  if f.Inset and S.Inset then S.Inset(f.Inset) end
  if f.CloseButton and S.CloseButton then S.CloseButton(f.CloseButton) end
  -- Keep the native dropdown to avoid duplicate arrows with Ellesmere.
  if S.Font then
   S.Font(title); S.Font(status); for _,t in ipairs(fields) do S.Font(t) end; sizeFields()
  end
  if S.SquareIcon then
   for _,b in pairs(buttons) do S.SquareIcon(b.icon) end
  end
 end)
end

-- Publish a standard broker launcher, not a private DataBars modification.
local brokerRegistered = false
local function registerBroker()
 if brokerRegistered then return end
 local ldb = LibStub and LibStub:GetLibrary("LibDataBroker-1.1", true)
 if not ldb then return end
 ldb:NewDataObject("Adventurer Companion", {
  type = "launcher",
  label = "Adventurer Companion",
  text = "Gear",
  icon = "Interface\\AddOns\\AdventurerCompanion\\assets\\minimap-icon.tga",
  OnClick = function(_, button)
      if button == "RightButton" then
          toggleSettings()
      elseif not button or button == "LeftButton" then
          SlashCmdList.AC()
      end
  end,
  OnTooltipShow = function(tip)
      tip:AddLine("Adventurer Companion")
      tip:AddLine("Left-click: Toggle Adventurer Companion", 1, 1, 1)
      tip:AddLine("Right-click: Settings", 1, 1, 1)
  end,
 })
 brokerRegistered = true
end
registerBroker()
if not brokerRegistered then
 local loader = CreateFrame("Frame")
 loader:RegisterEvent("ADDON_LOADED")
 loader:RegisterEvent("PLAYER_LOGIN")
 loader:SetScript("OnEvent", function(self)
  registerBroker()
  if brokerRegistered then self:UnregisterAllEvents() end
 end)
end

-- Minimap button registration
local function registerMinimap()
    local ldb = LibStub and
        LibStub:GetLibrary("LibDataBroker-1.1", true)

    local dbIcon = LibStub and
        LibStub:GetLibrary("LibDBIcon-1.0", true)

    if not ldb or not dbIcon then
        return false
    end

    local broker = ldb:GetDataObjectByName(
        "Adventurer Companion"
    )

    if not broker or not AC_SETTINGS then
        return false
    end

    if not dbIcon:IsRegistered("Adventurer Companion") then
        dbIcon:Register(
            "Adventurer Companion",
            broker,
            AC_SETTINGS.minimap
        )
    end

    return true
end

-- Wait for saved variables and libraries
local minimapLoader = CreateFrame("Frame")

minimapLoader:RegisterEvent("PLAYER_LOGIN")
minimapLoader:RegisterEvent("ADDON_LOADED")

minimapLoader:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_LOGIN" or IsLoggedIn() then
        if registerMinimap() then
            self:UnregisterAllEvents()
        end
    end
end)