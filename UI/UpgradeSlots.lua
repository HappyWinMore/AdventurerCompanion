-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local addonName, AC = ...

AC.UpgradeSlots = {}
local function plain(text)
    return tostring(text or ""):gsub("|", "")
end

function AC.UpgradeSlots.Attach(app)
    local frame = app.Frame
    local mode, results, selected = "bag", {}, nil
    local buttons = {}
    local status = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    status:SetPoint("TOP", 0, -415)
    status:SetWidth(300)
    status:SetTextColor(0.8, 0.8, 0.8)

    local switch = CreateFrame("Button", "ACUpgradeModeButton", frame, "UIPanelButtonTemplate")
    switch:SetSize(76, 20)
    switch:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -53, -4)
    switch:SetText("Bags")
    switch:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Equipment recommendations")
        GameTooltip:AddLine("Click to switch between bag upgrades and learned recipes.", 1,1,1,true)
        GameTooltip:AddLine("Open your own professions to discover recipes.", 1,1,1,true)
        GameTooltip:Show()
    end)
    switch:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local statNames = {
        str="Strength", agi="Agility", sta="Stamina", int="Intellect", spi="Spirit",
        ap="Attack power", rap="Ranged attack power", crit="Crit", hit="Hit", armor="Armor",
        sp="Spell power", heal="Healing", def="Defense", dodge="Dodge", parry="Parry",
        block="Block", mp5="Mana regen", dps="Weapon DPS",
    }
    local statOrder = {"str","agi","sta","int","spi","armor","ap","rap","sp","heal","crit","hit","def","dodge","parry","block","mp5","dps"}
    local refresh
    local function tooltip(b)
        local row = b.candidate
        if not row then return end
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(row.item.displayLink or row.item.itemLink)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Possible upgrade: " .. plain(AC.Gear.Labels[row.slot]), 0.2,1,0.35)
        GameTooltip:AddLine("For " .. plain(row.recipient), 1,1,1,true)
        GameTooltip:AddLine(plain(row.reason) .. " (" .. row.profile .. " profile)", 1,1,1,true)
        if row.old then
            GameTooltip:AddLine("Instead of " .. plain(row.old.name), 1,1,1,true)
            GameTooltip:AddLine(string.format("Estimated score gain: +%.1f",row.gain), 0.2,1,0.35)
        end
        for _, stat in ipairs(statOrder) do
            local change = (row.stats[stat] or 0) - (row.oldStats[stat] or 0)
            if change ~= 0 then
                local r,g = change > 0 and 0.2 or 1, change > 0 and 1 or 0.3
                GameTooltip:AddLine(string.format("%+.1f %s",change,statNames[stat]),r,g,0.35)
            end
        end
        if row.source == "craft" then
            GameTooltip:AddLine(plain(row.recipe.profession) .. ": " .. plain(row.recipe.name), 1,0.82,0,true)
            if row.ready == true then
                GameTooltip:AddLine("Materials in carried bags (not reserved/protected).", 0.2,1,0.35,true)
            elseif row.ready == false then
                GameTooltip:AddLine("Missing available materials", 1,0.7,0.25,true)
            else GameTooltip:AddLine("Material availability unknown", 1,0.7,0.25) end
            for _, mat in ipairs(row.materials or {}) do
                GameTooltip:AddLine(string.format("%s: %d / %d%s", plain(AC.Items.Name(mat)),
                    mat.available, mat.required, mat.protected and " (protected)" or ""),
                    mat.missing > 0 and 1 or 0.3, mat.missing > 0 and 0.55 or 1, 0.3, true)
            end
            GameTooltip:AddLine("Ctrl-click: request missing materials for your current character.", 1,1,1,true)
            GameTooltip:AddLine("Craft manually. Tools, cooldowns and other requirements must be checked.", 0.8,0.8,0.8,true)
        else
            GameTooltip:AddLine("Click: queue one for this alt (does not send mail).", 1,1,1,true)
        end
        GameTooltip:AddLine("Shift-click: link item. Stats are estimates; review the item tooltip.", 0.8,0.8,0.8,true)
        GameTooltip:Show()
    end

    for id, equipment in pairs(app.Skin.EquipmentButtons) do
        if id ~= 4 and id ~= 19 then
            local b = CreateFrame("Button", nil, frame)
            b:SetSize(34,34)
            if id == 1 or id == 2 or id == 3 or id == 5 or id == 9 or id == 15
                or id == 16 or id == 17 or id == 18 then
                b:SetPoint("LEFT", equipment, "RIGHT", 4,0)
            else
                b:SetPoint("RIGHT", equipment, "LEFT", -4,0)
            end
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetAllPoints()
            b.border = b:CreateTexture(nil, "OVERLAY")
            b.border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
            b.border:SetBlendMode("ADD")
            b.border:SetPoint("CENTER")
            b.border:SetSize(56,56)
            b.mark = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            b.mark:SetPoint("BOTTOMRIGHT", -2,2)
            b:RegisterForClicks("LeftButtonUp")
            b:SetScript("OnEnter", tooltip)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            b:SetScript("OnClick", function(self)
                local row = self.candidate
                if not row then return end
                if IsShiftKeyDown and IsShiftKeyDown() then
                    if ChatEdit_InsertLink then ChatEdit_InsertLink(row.item.displayLink or row.item.itemLink) end
                elseif row.source == "bag" or (IsControlKeyDown and IsControlKeyDown()) then
                    local current = app.GetSelectedKey()
                    if current ~= row.recipient then refresh(); return end
                    local ok, message
                    if row.source == "craft" then
                        ok,message = AC.Upgrades.RequestMaterials(current, row.slot, row.item.itemKey, row.recipe.recipeID)
                    else
                        ok,message = AC.Upgrades.Queue(current, row.slot, row.item.itemKey)
                        if ok then
                            message = "Queued one upgrade for " .. plain(current) .. "."
                            if app.Exchange then app.Exchange.ReviewOutgoing(ok.id, message) end
                        end
                    end
                    GameTooltip:Hide()
                    refresh()
                    print("AC: " .. tostring(message or "No changes made."))
                else
                    tooltip(self)
                end
            end)
            b:Hide()
            buttons[id] = b
        end
    end

    refresh = function()
        if not frame:IsShown() then return end
        selected = app.GetSelectedKey()
        local message
        results, message = AC.Upgrades.Find(selected,mode)
        status:SetText(message or "")
        for id, b in pairs(buttons) do
            local row = results[id]
            b.candidate = row
            if row then
                b.icon:SetTexture(row.item.icon or AC.Items.Icon(row.item))
                b.border:SetVertexColor(mode == "bag" and 0.15 or 1, mode == "bag" and 1 or 0.7,0.2)
                b.mark:SetText(mode == "bag" and "+" or row.ready == true and "C" or "!")
                b:Show()
            else b:Hide() end
        end
    end
    switch:SetScript("OnClick", function()
        mode = mode == "bag" and "craft" or "bag"
        switch:SetText(mode == "bag" and "Bags" or "Crafts")
        if mode == "craft" then AC.Recipes.ScanOpenProfession() end
        GameTooltip:Hide()
        refresh()
        if app.Exchange and app.Exchange.Frame:IsShown() then app.Exchange.Refresh(false) end
    end)
    -- Coalesce frequent bag and item-cache events instead of rescanning
    -- every equipment slot on every individual item load notification.
    local scheduled
    local function schedule()
        if not frame:IsShown() or scheduled then return end
        if C_Timer and C_Timer.After then
            scheduled = true
            C_Timer.After(0.15, function()
                scheduled = false
                refresh()
            end)
        else refresh() end
    end
    local events = CreateFrame("Frame")
    if not pcall(events.RegisterEvent, events, "BAG_UPDATE_DELAYED") then
        pcall(events.RegisterEvent, events, "BAG_UPDATE")
    end
    for _, event in ipairs({
        "GET_ITEM_INFO_RECEIVED", "UNIT_INVENTORY_CHANGED", "PLAYER_LEVEL_UP",
        "SKILL_LINES_CHANGED", "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE",
        "TRADE_SKILL_DATA_SOURCE_CHANGED", "NEW_RECIPE_LEARNED",
    }) do pcall(events.RegisterEvent, events, event) end
    events:SetScript("OnEvent", function(_, event, unit)
        if event == "UNIT_INVENTORY_CHANGED" and unit ~= "player" then return end
        if event == "SKILL_LINES_CHANGED" then AC.Recipes.Clear() end
        if event == "SKILL_LINES_CHANGED" or event == "NEW_RECIPE_LEARNED"
            or event:match("^TRADE_SKILL_") then
            AC.Recipes.ScanOpenProfession()
        end
        schedule()
    end)
    app.SubscribeSelectionChanged(function() refresh() end)
    AC.Exchange.Subscribe(function() refresh() end)
    frame:HookScript("OnShow", function() refresh() end)
    frame:HookScript("OnHide", function() GameTooltip:Hide() end)
    return { Refresh=refresh, GetMode=function() return mode end,
        GetResults=function() return results end, Buttons=buttons, Status=status, Switch=switch }
end
