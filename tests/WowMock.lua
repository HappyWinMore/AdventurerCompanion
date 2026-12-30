-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
-- Minimal, deliberately strict simulation of the APIs used by the addon.
-- This is not a WoW client or a simulation of secure execution/taint.
return function(options)
    options = options or {}
    local mock = { frames = {}, dropdown = {}, timers = {}, messages = {}, bindings = {},
        savedBindings = 0, loggedIn = false, level = 20, name = "Example", realm = "Realm",
        shift = false, control = false, alt = false, combat = false }
    local env = setmetatable({}, { __index = _G })
    env._G = env
    mock.env = env
    local methods = {}
    local function object(kind, name, parent)
        local o = setmetatable({ kind = kind, name = name, parent = parent,
            shown = true, scripts = {}, hooks = {}, events = {}, children = {},
            font = "mock-font", fontSize = 12,
            mouseEnabled = kind == "Button" or kind == "CheckButton" },
            { __index = methods })
        if name then env[name] = o end
        if parent then table.insert(parent.children, o) end
        return o
    end
    function methods:HasScript(event) return event == "OnMouseDown" end
    function methods:GetChildren()
        local frames = {}
        for _, child in ipairs(self.children) do
            if child.kind ~= "FontString" and child.kind ~= "Texture" then
                frames[#frames + 1] = child
            end
        end
        return unpack(frames)
    end
    -- "PARENT" is an XML layout value, not a valid runtime argument in Forever.
    local assignableStrata = {
        BACKGROUND = true, LOW = true, MEDIUM = true, HIGH = true,
        DIALOG = true, FULLSCREEN = true, FULLSCREEN_DIALOG = true, TOOLTIP = true,
    }
    function methods:SetFrameStrata(strata)
        assert(assignableStrata[strata], "SetFrameStrata: invalid runtime strata")
        self.strata = strata
    end
    function methods:GetFrameStrata()
        if not self.strata then
            return self.parent and self.parent:GetFrameStrata() or "MEDIUM"
        end
        return self.strata
    end
    function methods:SetToplevel(value) self.toplevel = value end
    function methods:Raise() self.raises = (self.raises or 0) + 1 end
    -- Mouse scripts can implicitly turn otherwise decorative frames into
    -- mouse targets, even without an explicit EnableMouse(true) call.
    local mouseScripts = {
        OnMouseDown = true, OnMouseUp = true, OnEnter = true, OnLeave = true,
    }
    function methods:EnableMouse(value) self.mouseEnabled = not not value end
    function methods:IsMouseEnabled() return self.mouseEnabled end
    function methods:SetScript(event, callback)
        self.scripts[event] = callback
        if callback and mouseScripts[event] then self:EnableMouse(true) end
    end
    function methods:HookScript(event, callback)
        if mouseScripts[event] then self:EnableMouse(true) end
        self.hooks[event] = self.hooks[event] or {}
        table.insert(self.hooks[event], callback)
    end
    function methods:Fire(event, ...)
        if self.scripts[event] then self.scripts[event](self, ...) end
        for _, hook in ipairs(self.hooks[event] or {}) do hook(self, ...) end
    end
    function methods:RegisterEvent(event) self.events[event] = true end
    function methods:UnregisterEvent(event) self.events[event] = nil end
    function methods:UnregisterAllEvents() self.events = {} end
    function methods:IsShown() return self.shown end
    function methods:IsVisible()
        return self:IsShown() and (not self.parent or self.parent:IsVisible())
    end
    function methods:Show()
        if not self.shown then self.shown = true; self:Fire("OnShow") end
    end
    function methods:Hide()
        if self.shown then self.shown = false; self:Fire("OnHide") end
    end
    function methods:CreateFontString(name) return object("FontString", name, self) end
    function methods:CreateTexture(name) return object("Texture", name, self) end
    function methods:SetText(value)
        self.text = value
        if self.kind == "EditBox" then self:Fire("OnTextChanged") end
    end
    function methods:GetText() return self.text end
    function methods:GetName() return self.name end
    function methods:SetShadowColor(...) self.shadow={...} end
    function methods:GetShadowColor() return unpack(self.shadow or {0,0,0,1}) end
    function methods:SetShadowOffset(...) self.shadowOffset={...} end
    function methods:GetShadowOffset() return unpack(self.shadowOffset or {1,-1}) end
    function methods:SetFont(font, size, flags) self.font, self.fontSize, self.flags = font, size, flags end
    function methods:GetFont() return self.font, self.fontSize, self.flags end
    function methods:SetChecked(value) self.checked = value end
    function methods:GetChecked() return self.checked end
    function methods:EnableKeyboard(value) self.keyboard = value end
    function methods:SetPropagateKeyboardInput(value) self.propagate = value end
    function methods:SetTexture(value) self.texture = value end
    function methods:SetDesaturated(value) self.desaturated = value end
    function methods:SetVertexColor(...) self.color = {...} end
    function methods:SetTextColor(...) self.color = {...} end
    function methods:SetHitRectInsets(...) self.hitInsets = {...} end
    function methods:SetSize(w, h) self.width, self.height = w, h end
    function methods:SetWidth(w) self.width = w end
    function methods:SetPoint(...) self.point = {...} end
    function methods:ClearAllPoints() self.point = nil end
    function methods:GetLeft() return self.left or 550 end
    function methods:GetRight() return self.right or 1040 end
    function methods:GetEffectiveScale() return self.scale or 1 end
    function methods:GetWidth() return self.width or 1920 end
    function methods:SetHeight(value) self.height = value end
    function methods:GetHeight() return self.height or 0 end
    function methods:SetScrollChild(child) self.scrollChild = child end
    function methods:GetVerticalScroll() return self.verticalScroll or 0 end
    function methods:GetVerticalScrollRange()
        return math.max(0, (self.scrollChild and self.scrollChild:GetHeight() or 0) - self:GetHeight())
    end
    function methods:SetVerticalScroll(value) self.verticalScroll = value end
    function methods:Enable() self.disabled = false end
    function methods:Disable() self.disabled = true end
    function methods:HasFocus() return mock.focusedEditBox == self end
    function methods:SetFocus()
        assert(self.kind == "EditBox" and self:IsVisible(), "Only visible edit boxes can receive focus")
        if self:HasFocus() then return end
        if mock.focusedEditBox then mock.focusedEditBox:ClearFocus() end
        mock.focusedEditBox, self.focused = self, true
        self:Fire("OnEditFocusGained")
    end
    function methods:ClearFocus()
        local had = self:HasFocus()
        if had then mock.focusedEditBox = nil end
        self.focused = false
        if had then self:Fire("OnEditFocusLost") end
    end
    function methods:SetTextInsets(...) self.textInsets = {...} end
    function methods:SetColorTexture(...) self.color = {...} end
    function methods:SetNumeric(value) self.numeric = value end
    function methods:SetMaxLetters(value) self.maxLetters = value end
    function methods:SetMultiLine(value) self.multiLine = value end
    function methods:SetAltArrowKeyMode(value) self.altArrow=value end
    function methods:SetBlinkSpeed(value) self.blinkSpeed=value end
    function methods:SetCursorPosition(value) self.cursorPosition=value end
    function methods:SetAutoFocus(value) self.autoFocus = value end
    function methods:SetFontObject(value) self.fontObject = value end
    function methods:SetJustifyV(value) self.justifyV = value end
    function methods:SetWordWrap(value) self.wordWrap = value end
    function methods:SetMovable(value) self.movable = value end
    function methods:RegisterForDrag(...) self.dragButtons = {...} end
    function methods:StartMoving()
        assert(self.movable, "StartMoving requires a movable frame")
        self.moving = true
    end
    function methods:StopMovingOrSizing() self.moving = false end
    -- Visual calls that are not under test; unknown methods still fail.
    for _, method in ipairs({ "SetClampedToScreen",
        "SetAllPoints", "SetBlendMode", "RegisterForClicks", "SetJustifyH",
        "SetNormalTexture", "SetHighlightTexture" }) do
        methods[method] = function() end
    end
    env.UIParent = object("Frame", "UIParent")
    env.CreateFrame = function(kind, name, parent, template)
        local f = object(kind, name, parent)
        table.insert(mock.frames, f)
        if template == "InputBoxTemplate" then
            f:EnableMouse(true)
        elseif template == "BasicFrameTemplateWithInset" then
            f.CloseButton = object("Button", nil, f)
            f.CloseButton:SetScript("OnClick", function() f:Hide() end)
            f.Inset = object("Frame", nil, f)
        elseif template == "UIDropDownMenuTemplate" then
            f.Text = object("FontString", name .. "Text", f)
            f.Button = object("Button", name .. "Button", f)
        elseif template == "UICheckButtonTemplate" then
            f.Text = object("FontString", name .. "Text", f)
        end
        return f
    end
    env.UISpecialFrames = {}
    env.tinsert = table.insert
    env.UIDropDownMenu_SetWidth = function(dd, width) dd.width = width end
    env.UIDropDownMenu_SetText = function(dd, text) dd.Text:SetText(text) end
    env.UIDropDownMenu_Initialize = function(dd, fn) dd.initialize = fn end
    env.UIDropDownMenu_CreateInfo = function() return {} end
    env.UIDropDownMenu_AddButton = function(info) table.insert(mock.dropdown, info) end
    env.GameTooltip = object("Tooltip", "GameTooltip")
    env.GameTooltip:Hide()
    env.GameTooltip.lines = {}
    function env.GameTooltip:SetOwner(owner)
        self.owner = owner
        self.lines = {}
        self:Fire("OnTooltipCleared")
    end
    function env.GameTooltip:GetItem() return nil, self.link end
    function env.GameTooltip:NumLines() return #self.lines end
    function env.GameTooltip:AddLine(text)
        self.lines[#self.lines + 1] = text
        local name="GameTooltipTextLeft"..#self.lines
        local region=env[name] or object("FontString",name,self)
        region:SetText(text)
    end
    function env.GameTooltip:SetHyperlink(link)
        self.link = link
        self.lines = {}
        self:Fire("OnTooltipCleared")
        if mock.itemTooltipCallback then
            mock.itemTooltipCallback(self, { id = tonumber(link:match("item:(%d+)")) })
        else
            self:Fire("OnTooltipSetItem")
        end
    end
    if options.modernTooltip then
        env.Enum = { TooltipDataType = { Item = 0 }, BagIndex = { ReagentBag = 5 } }
        env.TooltipDataProcessor = {
            AddTooltipPostCall = function(kind, callback)
                assert(kind == 0)
                mock.itemTooltipCallback = callback
            end
        }
    end
    mock.bags = { [0] = {} }
    env.NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5
    env.C_Container = {
        GetContainerNumSlots = function(bag)
            return mock.bags[bag] and #mock.bags[bag] or 0
        end,
        GetContainerItemInfo = function(bag, slot)
            return mock.bags[bag] and mock.bags[bag][slot] or nil
        end,
    }
    env.GetCursorInfo = function()
        if mock.cursor then return unpack(mock.cursor) end
    end
    env.ClearCursor = function()
        mock.clearedCursor = (mock.clearedCursor or 0) + 1
        mock.cursor = nil
    end
    env.GetItemIcon = function(id) return id + 1000 end
    env.GetItemInfo = function(id) return "Item " .. tostring(id) end
    env.GetInventorySlotInfo = function(slot) return 1, "empty:" .. slot end
    env.ITEM_QUALITY_COLORS = { [2] = { r = 0, g = 1, b = 0 } }
    env.RAID_CLASS_COLORS = { ROGUE = { r = 1, g = 1, b = 0 }, MAGE = { r = 0, g = 1, b = 1 } }
    env.SlashCmdList = {}
    env.UnitName = function() return mock.name, mock.unitRealm end
    env.GetRealmName = function() return mock.realm end
    env.GetNormalizedRealmName = function() return mock.realm end
    env.UnitLevel = function() return mock.level end
    env.UnitClass = function() return "Rogue", "ROGUE" end
    env.GetNumTalentTabs = function() return 3 end
    env.GetTalentTabInfo = function(i)
        return ({ "Assassination", "Combat", "Subtlety" })[i], nil, ({ 0, 5, 1 })[i]
    end
    env.GetProfessions = function() return 1 end
    env.GetProfessionInfo = function() return "Cooking", nil, 50, 75 end
    env.time = function() return 123456 end
    env.IsLoggedIn = function() return mock.loggedIn end
    env.C_Timer = { After = function(delay, fn) table.insert(mock.timers, { delay, fn }) end }
    env.print = function(...) table.insert(mock.messages, {...}) end
    env.IsMouseButtonDown = function(button) return button == "LeftButton" and mock.leftMouseDown or false end
    env.IsShiftKeyDown = function() return mock.shift end
    env.IsControlKeyDown = function() return mock.control end
    env.IsAltKeyDown = function() return mock.alt end
    env.InCombatLockdown = function() return mock.combat end
    env.ChatEdit_InsertLink = function(link) mock.chatLink = link end
    env.ChatFrameUtil = {InsertLink=function(link) mock.chatLink=link end}
    env.HandleModifiedItemClick = function(link) env.ChatEdit_InsertLink(link) end
    env.hooksecurefunc = function(a,b,c)
        local owner,key,hook = type(a)=="table" and a or env, type(a)=="table" and b or a, type(a)=="table" and c or b
        local original=assert(owner[key])
        owner[key]=function(...)
            local results={original(...)}
            hook(...)
            return unpack(results)
        end
    end
    env.GetBindingKey = function(action)
        local keys = {}
        for key, value in pairs(mock.bindings) do
            if value == action then table.insert(keys, key) end
        end
        table.sort(keys)
        return unpack(keys)
    end
    env.GetBindingAction = function(key) return mock.bindings[key] or "" end
    env.SetBinding = function(key, action)
        if mock.rejectBinding then return false end
        mock.bindings[key] = action
        return true
    end
    env.GetCurrentBindingSet = function() return 1 end
    env.SaveBindings = function() mock.savedBindings = mock.savedBindings + 1 end
    local ldb = { objects = {}, registrations = 0 }
    function ldb:NewDataObject(name, data)
        self.registrations = self.registrations + 1
        self.objects[name] = data
        return data
    end
    function ldb:GetDataObjectByName(name) return self.objects[name] end
    local icon = { registrations = 0 }
    function icon:IsRegistered(name) return self.name == name end
    function icon:Register(name, broker, settings)
        self.name, self.broker, self.settings = name, broker, settings
        self.hidden = settings.hide
        self.registrations = self.registrations + 1
    end
    function icon:Hide() self.hidden = true end
    function icon:Show() self.hidden = false end
    mock.ldb, mock.icon = ldb, icon
    mock.libraries = { ["LibDataBroker-1.1"] = ldb, ["LibDBIcon-1.0"] = icon }
    if not options.noLibraries then
        env.LibStub = { GetLibrary = function(_, name) return mock.libraries[name] end }
    end
    if options.skin then
        env.EllesmereUI = { RegisterSkin = function(name, fn) mock.skinName, mock.skin = name, fn end }
    end
    function mock:Event(event, ...)
        if event == "PLAYER_LOGIN" then self.loggedIn = true end
        for _, f in ipairs(self.frames) do
            if f.events[event] then f:Fire("OnEvent", event, ...) end
        end
    end
    function mock:Update()
        for _, f in ipairs(self.frames) do
            local visible, parent = true, f
            while parent do
                if not parent:IsShown() then visible = false; break end
                parent = parent.parent
            end
            if visible then f:Fire("OnUpdate", 0.016) end
        end
    end
    -- Simulate click-to-type rather than bypassing input with SetText.
    -- A bare edit box requires explicit mouse handling in this fixture.
    function mock:ClickInput(frame)
        if not frame:IsVisible() or not frame:IsMouseEnabled() then return false end
        frame:Fire("OnMouseDown", "LeftButton")
        if frame.kind == "EditBox" and not frame:HasFocus() then frame:SetFocus() end
        return true
    end
    function mock:TypeText(value)
        local editor = self.focusedEditBox
        if not editor or not editor:IsVisible() then return false end
        local text = (editor:GetText() or "") .. value
        if editor.maxLetters then text = text:sub(1, editor.maxLetters) end
        editor:SetText(text)
        return true
    end
    function mock:Dropdown()
        self.dropdown = {}
        env.ACCharacterDropdown.initialize()
        return self.dropdown
    end
    function mock:FindText(parent, value)
        for _, child in ipairs(parent.children) do
            if child.text == value then return child end
            local result = self:FindText(child, value)
            if result then return result end
        end
    end
    function mock:FindVisibleText(parent,value)
        for _,child in ipairs(parent.children) do
            if child:IsVisible() then
                if child.text==value then return child end
                local result=self:FindVisibleText(child,value)
                if result then return result end
            end
        end
    end
    function mock:ChooseDropdown(dd,label)
        self.dropdown={}; dd.initialize()
        for _,entry in ipairs(self.dropdown) do if entry.text==label then entry.func(); return true end end
        error("Dropdown choice missing: "..label)
    end
    function mock:Load(deferEvents)
        local AC = {}
        -- Use the actual TOC ordering, excluding third-party code (mocked above).
        for line in io.lines("AdventurerCompanion.toc") do
            local path = line:gsub("\r$", ""):gsub("\\", "/")
            if path:match("%.lua$") and not path:match("^libs/") then
                local chunk = assert(loadfile(path))
                setfenv(chunk, env)
                chunk("AdventurerCompanion", AC)
            end
        end
        self.AC = AC
        if not deferEvents then
            self:Event("ADDON_LOADED", "AdventurerCompanion")
            self:Event("PLAYER_LOGIN")
        end
        return AC
    end
    return mock
end
