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
