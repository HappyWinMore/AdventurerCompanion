-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Unauthorised copying, modification, redistribution,
-- or republication of this software is prohibited
-- without prior written permission from the copyright owner.

local addonName, AC = ...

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
local function chars()
    return AC.Syndicator.GetCharacters()
end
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

-- Character identity matching
local function currentKey()
    return AC.Characters.GetCurrentKey()
end

-- Talent collection
local function readTalents()
    return AC.Talents.Read()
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