-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local addonName, AC = ...

AC.ProtectedTooltips = {}
local WARNING = "Protected Quest Item"
local marked = setmetatable({}, { __mode = "k" })
local hooked = setmetatable({}, { __mode = "k" })
local started = false

local function alreadyShown(tooltip)
    -- Named native tooltips expose their text regions. This also handles
    -- partial rebuilds that do not emit a clear event.
    if tooltip.GetName and tooltip.NumLines then
        local name = tooltip:GetName()
        if name then
            for index = 1, tooltip:NumLines() do
                local region = _G[name .. "TextLeft" .. index]
                if region and region.GetText and region:GetText() == WARNING then
                    return true
                end
            end
            return false
        end
    end
    return marked[tooltip] == true
end

local function decorate(tooltip, data)
    if not tooltip or not tooltip.AddLine or (tooltip.IsForbidden and tooltip:IsForbidden()) then return end
    local item
    if type(data) == "table" and data.id then item = AC.Items.Identity(data.id) end
    if not item and tooltip.GetItem then
        local ok, _, link = pcall(tooltip.GetItem, tooltip)
        if ok then item = AC.Items.Identity(link) end
    end
    if not item or #AC.Exchange.ProtectionRecords(item.itemID) == 0 or alreadyShown(tooltip) then return end
    if not hooked[tooltip] and tooltip.HookScript then
        pcall(tooltip.HookScript, tooltip, "OnTooltipCleared", function(self) marked[self] = nil end)
        hooked[tooltip] = true
    end
    tooltip:AddLine(WARNING, 1, 0.25, 0.15, true)
    marked[tooltip] = true
    return true
end

function AC.ProtectedTooltips.Start()
    if started then return end
    started = true
    -- Modern client item post-call; legacy fallback when that API is absent.
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
        and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item ~= nil then
        local ok = pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, decorate)
        if ok then return end
    end
    for _, tooltip in pairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
        if tooltip and tooltip.HookScript then
            pcall(tooltip.HookScript, tooltip, "OnTooltipSetItem", function(self)
                if decorate(self) and self:IsShown() then self:Show() end
            end)
        end
    end
end
