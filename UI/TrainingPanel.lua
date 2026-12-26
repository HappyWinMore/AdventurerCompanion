-- Adventurer Companion
-- Copyright (c) 2026 HappyWinMore
-- All rights reserved.
local _,AC=...
AC.TrainingPanel={}
local function button(parent,text,w,x,y,click)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetSize(w,23); b:SetPoint("TOPLEFT",x,y); b:SetText(text)
    b:SetScript("OnClick",click)
    return b
end
local function label(parent,x,y,w)
    local l=parent:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    l:SetPoint("TOPLEFT",x,y); l:SetWidth(w); l:SetJustifyH("LEFT")
    return l
end

function AC.TrainingPanel.Attach(app)
    local frame=CreateFrame("Frame","ACTrainingFrame",app.Frame,"BasicFrameTemplateWithInset")
    frame:SetSize(460,490); frame:SetClampedToScreen(true); frame:EnableMouse(true); frame:Hide()
    local title=label(frame,15,-8,425); title:SetText("Skills & Training")
    local context=label(frame,15,-37,425)
    local status=label(frame,15,-447,425); status:SetWordWrap(true)
    local rows,all={},false
    local function position()
        local viewer=app.Frame
        local scale=viewer:GetEffectiveScale()/UIParent:GetEffectiveScale()
        local side=AC.ExchangePanel.ChooseSide(viewer:GetLeft() and viewer:GetLeft()*scale,
            viewer:GetRight() and viewer:GetRight()*scale,UIParent:GetWidth(),460*scale)
        frame:ClearAllPoints()
        if side=="LEFT" then frame:SetPoint("TOPRIGHT",viewer,"TOPLEFT",-4,0)
        else frame:SetPoint("TOPLEFT",viewer,"TOPRIGHT",4,0) end
    end
    local refresh
    local toggle=button(frame,"All skills",95,350,-56,function()
        all=not all; refresh()
    end)
    local function drawRow(index,r)
        local row=rows[index]
        row.name:SetText(r and r.name or "")
        local mark=r and (r.state=="Learned" and "|TInterface\\Buttons\\UI-CheckBox-Check:12:12|t "
            or r.state=="Not learned" and "|TInterface\\Buttons\\UI-CheckBox-Up:12:12|t " or "") or ""
        row.state:SetText(r and ((r.state=="Learned" and "|cff40dd40" or r.state=="Not learned" and "|cffffffff" or "|cffaaaaaa")..mark..r.state.."|r") or "")
        row.record=r
        row.index=1
        if r then
            local t=r.trainers[1]
            row.nav:SetText(t and (t.name.." / "..t.zone) or (r.id==228 and "Innate" or "—"))
            if t then row.nav:Enable() else row.nav:Disable() end
            row.nav:Show()
        else row.nav:Hide() end
    end
    for i=1,15 do
        local y=-84-(i-1)*23
        local row={}
        row.name=label(frame,15,y-6,100)
        row.state=label(frame,116,y-6,110)
        row.nav=button(frame,"",214,231,y,function()
            local r=row.record
            local t=r and r.trainers[row.index]
            if not t then return end
            local provider,message=AC.Navigation.Go(t)
            status:SetText((provider and provider..": " or "")..message)
        end)
        row.nav:RegisterForClicks("LeftButtonUp","RightButtonUp")
        row.nav:SetScript("OnClick",function(_,mouse)
            local r=row.record; if not r then return end
            if mouse=="RightButton" and #r.trainers>1 then
                row.index=row.index%#r.trainers+1
                row.nav:SetText(r.trainers[row.index].name.." / "..r.trainers[row.index].zone)
                status:SetText(r.trainers[row.index].name.." selected. Left-click to navigate.")
                return
            end
            local t=r.trainers[row.index]
            if t then
                local provider,message=AC.Navigation.Go(t)
                status:SetText((provider and provider..": " or "")..message)
            end
        end)
        row.nav:SetScript("OnEnter",function(self)
            local r=row.record; if not r then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetText(r.name.." — "..r.state)
            GameTooltip:AddLine(r.prerequisite,1,1,1,true)
            if r.cost then GameTooltip:AddLine("Base cost: "..r.cost.." (discounts may apply)",1,1,1,true) end
            for j,t in ipairs(r.trainers) do
                GameTooltip:AddLine((j==row.index and "* " or "")..AC.Destinations.Describe(t),1,1,1,true)
            end
            if #r.trainers>1 then GameTooltip:AddLine("Right-click: next trainer; left-click: navigate.",1,0.82,0,true) end
            GameTooltip:Show()
        end)
        row.nav:SetScript("OnLeave",function() GameTooltip:Hide() end)
        rows[i]=row
    end
    refresh=function()
        local key=app.GetSelectedKey()
        local meta=AC.Metadata.Get(key)
        local c=AC.Syndicator.GetCharacters()[key]
        local data,err=AC.WeaponTrainers.Rows(c,meta,all)
        context:SetText((key or "Select a character").." | "..(meta and meta.faction or "Faction unknown"))
        toggle:SetText(all and "Class skills" or "All skills")
        for i,row in ipairs(rows) do drawRow(i,data[i]) end
        status:SetText(err or "Saved skill observations. Unknown is not proof of an unlearned skill. Hover trainer for details.")
    end
    local function showOrHide()
        if frame:IsShown() then frame:Hide() else
            if app.Exchange then app.Exchange.Frame:Hide() end
            position(); refresh(); frame:Show()
        end
    end
    local access=button(app.Frame,"Skills & Training",290,100,-405,showOrHide)
    access:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_BOTTOM"); GameTooltip:SetText("Weapon proficiency and trainer navigation"); GameTooltip:Show()
    end)
    access:SetScript("OnLeave",function() GameTooltip:Hide() end)
    app.SubscribeSelectionChanged(function() if frame:IsShown() then refresh() end end)
    app.Frame:HookScript("OnHide",function() frame:Hide() end)
    return {Frame=frame,Title=title,Refresh=function() if frame:IsShown() then refresh() end end,
        Toggle=showOrHide,Button=access,Reanchor=position}
end
