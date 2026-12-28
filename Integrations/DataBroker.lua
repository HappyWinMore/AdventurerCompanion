-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
--
-- Unauthorised copying, modification, redistribution,
-- or republication of this software is prohibited
-- without prior written permission from the copyright owner.

local addonName, AC = ...

AC.DataBroker = {}

local NAME = "Adventurer Companion"
local started = false

local function library(name)
    return LibStub and LibStub:GetLibrary(name, true)
end

function AC.DataBroker.GetObject()
    local ldb = library("LibDataBroker-1.1")
    return ldb and ldb:GetDataObjectByName(NAME) or nil
end

function AC.DataBroker.IsMinimapVisible()
    local minimap = AC.Settings.GetMinimap()
    return not (minimap and minimap.hide)
end

function AC.DataBroker.SetMinimapVisible(visible)
    local minimap = AC.Settings.GetMinimap()
    if not minimap then return false end

    minimap.hide = not visible
    local dbIcon = library("LibDBIcon-1.0")
    if dbIcon and dbIcon:IsRegistered(NAME) then
        if minimap.hide then
            dbIcon:Hide(NAME)
        else
            dbIcon:Show(NAME)
        end
    end
    return true
end

function AC.DataBroker.Start(app)
    if started then return end
    started = true

    -- Standard LDB launcher shared by minimap and compatible data bars.
    local brokerRegistered = false
    local function registerBroker()
        if brokerRegistered then return end
        local ldb = library("LibDataBroker-1.1")
        if not ldb then return end

        ldb:NewDataObject(NAME, {
            type = "launcher",
            label = NAME,
            text = "Gear",
            icon = "Interface\\AddOns\\AdventurerCompanion\\assets\\minimap-icon.tga",
            OnClick = function(_, button)
                if button == "RightButton" then
                    app.ToggleSettings()
                elseif not button or button == "LeftButton" then
                    app.ToggleViewer()
                end
            end,
            OnTooltipShow = function(tip)
                tip:AddLine(NAME)
                tip:AddLine("Left-click: Toggle Adventurer Companion", 1, 1, 1)
                tip:AddLine("Right-click: Settings", 1, 1, 1)
                local pendingRecipes = AC.NoteAttachments.PendingFor(AC.Characters.GetCurrentKey())
                if pendingRecipes > 0 then
                    tip:AddLine("Your vendor recipe reminders: " .. pendingRecipes .. " (/ac notes)", 1, 0.82, 0)
                end
                local summary = AC.Exchange.Summary()
                if summary.requests + summary.outgoing + summary.notes + summary.protected > 0 then
                    tip:AddLine("Character Exchange", 1, 0.82, 0)
                    tip:AddLine("Open requests: " .. summary.requests .. " | Your outgoing: " .. summary.outgoing, 1, 1, 1)
                    tip:AddLine("Shared notes: " .. summary.notes .. " | Protected: " .. summary.protected, 1, 1, 1)
                    if summary.blocked > 0 then tip:AddLine("Blocked outgoing queues: " .. summary.blocked, 1, 0.25, 0.15) end
                    local function clean(value)
                        return tostring(value):gsub("|", "||"):gsub("[\r\n]+", " ")
                    end
                    local shown = 0
                    for _, record in ipairs(AC.Exchange.List("requests")) do
                        if record.fulfilled < record.quantity and shown < 4 then
                            tip:AddLine("Need: " .. clean(AC.Items.Name(record)) .. " x" .. (record.quantity - record.fulfilled)
                                .. " for " .. clean(record.recipient), 1, 1, 1, true)
                            shown = shown + 1
                        end
                    end
                    local current = AC.Characters.GetCurrentKey()
                    if current then
                        for index, record in ipairs(AC.Exchange.List("outgoing", nil, current)) do
                            if index > 4 then break end
                            tip:AddLine("Send: " .. clean(AC.Items.Name(record)) .. " x" .. record.quantity
                                .. " to " .. clean(record.recipient), 1, 1, 1, true)
                        end
                    end
                    local count=0
                    for _, note in ipairs(AC.Exchange.List("notes")) do
                        if AC.NoteScopes.Matches(note,current) then
                            tip:AddLine("Note: " .. clean(AC.Exchange.NoteLabel(note)):sub(1,100),1,1,1,true)
                            count=count+1
                            if count>=4 then break end
                        end
                    end
                    tip:AddLine("Open the Exchange panel for all records.", 1, 0.82, 0)
                end
            end
        })
        brokerRegistered = true
    end

    local function registerMinimap()
        local dbIcon = library("LibDBIcon-1.0")
        local broker = AC.DataBroker.GetObject()
        local minimap = AC.Settings.GetMinimap()
        if not dbIcon or not broker or not minimap then return false end

        if not dbIcon:IsRegistered(NAME) then
            dbIcon:Register(NAME, broker, minimap)
        end
        return true
    end

    registerBroker()

    -- Libraries may become available later; do not register the minimap
    -- until login and the real SavedVariables table are available.
    local loader = CreateFrame("Frame")
    loader:RegisterEvent("ADDON_LOADED")
    loader:RegisterEvent("PLAYER_LOGIN")
    loader:SetScript("OnEvent", function(self, event)
        registerBroker()
        if event == "PLAYER_LOGIN" or IsLoggedIn() then
            if registerMinimap() then self:UnregisterAllEvents() end
        end
    end)
end
