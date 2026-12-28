-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local addonName, AC = ...

AC.ProtectedTooltips = {}
local WARNING = "Protected Quest Item"
local marked = setmetatable({}, { __mode = "k" })
local hooked = setmetatable({}, { __mode = "k" })
local started = false
local styled = setmetatable({}, { __mode = "k" })

local function lineRegion(tooltip,index)
    local name=tooltip.GetName and tooltip:GetName()
    return name and index and _G[name.."TextLeft"..index]
end
local function restore(tooltip)
    local old=styled[tooltip]; styled[tooltip]=nil
    if not old then return end
    -- The line is pooled. Restore the exact pre-warning font and shadow
    -- before it is reused. Do not modify shared font objects.
    local font,size,flags=old.region:GetFont()
    if font==old.font and math.abs((size or 0)-old.appliedSize)<.1 and flags==old.flags then
        pcall(old.region.SetFont,old.region,old.font,old.size,old.flags)
    end
    if old.shadow then pcall(old.region.SetShadowColor,old.region,unpack(old.shadow)) end
    if old.offset then pcall(old.region.SetShadowOffset,old.region,unpack(old.offset)) end
end
local function emphasize(tooltip)
    if not hooked[tooltip] or not tooltip.NumLines then return end
    local region=lineRegion(tooltip,tooltip:NumLines())
    if not region or not region.GetText or region:GetText()~=WARNING or not region.GetFont or not region.SetFont then return end
    local font,size,flags=region:GetFont()
    if type(font)~="string" or type(size)~="number" or size<=0 then return end
    local old={region=region,font=font,size=size,flags=flags,appliedSize=math.max(size+3,size*1.2)}
    if region.GetShadowColor and region.SetShadowColor and region.GetShadowOffset and region.SetShadowOffset then
        old.shadow={region:GetShadowColor()}; old.offset={region:GetShadowOffset()}
    end
    styled[tooltip]=old
    -- Scale with the player's UI, avoid a huge fixed font. Warm shadow
    -- gives a glow-like edge without adding another tooltip frame.
    pcall(region.SetFont,region,font,old.appliedSize,flags)
    if old.shadow and #old.shadow==4 and #old.offset==2 then
        pcall(region.SetShadowColor,region,1,.46,.08,.9)
        pcall(region.SetShadowOffset,region,1,-1)
    end
end
local function clean(v) return tostring(v or ""):gsub("|","||") end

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
    if not item then return end
    local records=AC.Exchange.ProtectionRecords(item.itemID)
    if alreadyShown(tooltip) then return end
    restore(tooltip)
    if #records==0 then return end
    if not hooked[tooltip] and tooltip.HookScript then
        local ok=pcall(tooltip.HookScript,tooltip,"OnTooltipCleared",function(self)
            marked[self]=nil; restore(self)
        end)
        hooked[tooltip]=ok or nil
    end
    tooltip:AddLine(WARNING, 1, 0.56, 0.16, true)
    emphasize(tooltip)
    local seen,count,extra={},0,0
    for _,record in ipairs(records) do
        local note=record.noteID and AC.Exchange.Get("notes",record.noteID)
        local reasons={record.note or "",note and note.title or "",note and note.text or ""}
        for _,reason in ipairs(reasons) do
            if reason~="" and not seen[reason] then
                seen[reason]=true
                if count<4 then
                    tooltip:AddLine("Reason: "..clean(reason),1,.82,.36,true); count=count+1
                else extra=extra+1 end
            end
        end
    end
    if extra>0 then tooltip:AddLine("More protection notes in AC: "..extra,1,.82,.36,true) end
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
