local _, root = ...
local ns = root.WellMet
if not ns.supported then return end
local WM = ns.WM
local strip, chips, dirty, cached = nil, {}, {}, {}
local preview, pending, ticking
local stats = { scans=0, evaluated=0, reused=0 }
ns.stripStats = stats
local art = { self="Interface\\Icons\\INV_Misc_GroupLooking", group="Interface\\Icons\\INV_Misc_GroupNeedMore" }
local colors = { need={.35,.82,1}, refresh={1,.61,.12}, blocked={1,.35,.12}, ok={.33,.85,.4}, unknown={.67,.67,.7}, idle={.5,.5,.5} }
local function new(key)
    return {key=key,label=key=="self" and "Self" or "Group",missingIds={},refreshIds={},missing=0,count=0,rows={},blocked=0,refresh=0,covered=0}
end
local function add(m,name,text)
    m.rows[#m.rows+1]={name,text}
end
local function evaluate(cand,ctx)
    local result = { rows={}, spells={}, icons={} }
    ctx.onHit=function(_,buff,share)
        if root.Observe then root.Observe(result,cand,buff,share and "refresh" or "need") end
        if not result.buff or (result.share and not share) then result.buff,result.share=buff,share end
        if share then result.expiring=true else result.missing=true end
        table.insert(result.spells,buff.name..(share and ("  ·  "..math.floor(share*100).."% left") or "  ·  ready"))
    end
    ctx.onSkip=function(_,reason,buff)
        if reason:find("^already has") or reason=="no learned blessing choice is missing" then
            result.covered=true
            if root.Observe and buff then root.Observe(result,cand,buff,"ok") end
        elseif reason~="excluded for this group" and reason~="asked for no buff (!none)" and reason~="assignment: skip this class"
            and reason~="no buffs are switched on for this class" and reason~="no blessings assigned to this class"
            and reason~="Buff is handled independently" then
            table.insert(result.rows,(buff and buff.name.."  ·  " or "")..reason)
        end
    end
    ns.Select.Pick({cand},ctx)
    result.key=cand.key
    return result
end
function ns.StripModel(partial)
    local db=WM.db
    local showGroup=not WM.caster.selfOnly and db.party.enabled and (IsInRaid() or GetNumGroupMembers()>0)
    local parts={self=new("self"),group=new("group")}
    local model={}
    if db.self.enabled then table.insert(model,parts.self) end
    if showGroup then table.insert(model,parts.group) end
    if #model==0 then cached={} return model end
    if InCombatLockdown() or not ns.AurasReadable() then
        cached={}
        for _,m in ipairs(model) do m.state="unknown" end
        return model
    end
    local started=debugprofilestop and debugprofilestop()
    stats.scans=stats.scans+1
    local list,rejected=ns.Discovery.Discover({groupOnly=true})
    local ctx={now=GetTime(),settings=db,caster=WM.caster,probe=ns.Probe,requests=ns.Requests.Active(),
        unsorted=true,omitSkipped=true,stripCounts={self=0,group=0}}
    if WM.caster.buffs.OATH_OF_LIGHT then ctx.oathFocus,ctx.oathFocusGUID=ns.Discovery.OathFocus(db) end
    if not partial then cached={} end
    for _,c in ipairs(list) do
        local m=parts[c.tier==0 and "self" or "group"]
        m.total=(m.total or 0)+1
        local r=cached[c.unit]
        if not r or r.key~=c.key or dirty[c.unit] then
            r=evaluate(c,ctx)
            cached[c.unit]=r
            stats.evaluated=stats.evaluated+1
        else stats.reused=stats.reused+1 end
        if not r.buff and not r.covered and #r.rows==0 then m.total=m.total-1 end
        if root.Collect then root.Collect(m,r) end
        if r.buff then
            m.count=m.count+1
            if r.missing then m.missing=m.missing+1 m.missingIds[#m.missingIds+1]=c.key end
            if r.expiring then m.refresh=m.refresh+1 m.refreshIds[#m.refreshIds+1]=c.key end
            if not m.buff or (m.firstRefresh and not r.share) then m.buff,m.firstRefresh=r.buff,r.share end
            for _,text in ipairs(r.spells) do add(m,c.name,text) end
        elseif r.covered and #r.rows==0 then m.covered=m.covered+1 end
        if #r.rows>0 then
            m.blocked=m.blocked+1
            for _,text in ipairs(r.rows) do add(m,c.name,text) end
        end
    end
    wipe(dirty)
    for _,r in ipairs(rejected) do
        local m=parts[r.unit=="player" and "self" or "group"]
        local name
        if r.reason~="identity unavailable" then name=UnitName(r.unit) end
        m.total=(m.total or 0)+1
        add(m,not issecretvalue(name) and name or r.unit,r.reason)
        m.blocked=m.blocked+1
        cached[r.unit]=nil
    end
    for _,m in ipairs(model) do
        m.state=m.buff and not m.firstRefresh and "need" or m.refresh>0 and "refresh" or m.blocked>0 and "blocked"
            or m.covered>0 and "ok" or "idle"
    end
    if started then local elapsed=debugprofilestop()-started stats.ms=(stats.ms or 0)+elapsed if root.Budget then root.Budget("Reminders",elapsed) end end
    return model
end
function ns.StripSummary(m)
    local text=m.state=="unknown" and "Aura access restricted" or m.state=="idle" and "No assigned buffs"
        or m.state=="ok" and "Assigned buffs covered" or ""
    if m.count>0 then text=m.count.." ready" end
    if m.refresh>0 then text=text.."  ·  "..m.refresh.." expiring" end
    if m.blocked>0 then text=text..(text~="" and "  ·  " or "")..m.blocked.." unavailable" end
    return text
end
local function tooltip()
    GameTooltip:SetOwner(strip,"ANCHOR_BOTTOM")
    GameTooltip:AddLine(preview and "BAFO  ·  Preview" or "BAFO  ·  Buff reminder")
    for _,m in ipairs(WM.stripModel or {}) do
        GameTooltip:AddLine(m.label.."  ·  "..ns.StripSummary(m),unpack(colors[m.state]))
        for i,row in ipairs(m.rows) do
            if i>10 then GameTooltip:AddLine("+"..(#m.rows-10).." more") break end
            GameTooltip:AddDoubleLine(row[1],row[2],1,1,1,.85,.85,.85)
        end
    end
    if not WM.db.strip.locked then GameTooltip:AddLine("Shift-drag to move.",.7,.7,.7) end
    GameTooltip:Show()
end
local function makeChip()
    local f=CreateFrame("Frame",nil,strip)
    f.edge=f:CreateTexture(nil,"BACKGROUND")
    f.edge:SetAllPoints()
    f.icon=f:CreateTexture(nil,"ARTWORK")
    f.icon:SetPoint("TOPLEFT",2,-2)
    f.icon:SetPoint("BOTTOMRIGHT",-2,2)
    f.icon:SetTexCoord(.07,.93,.07,.93)
    f.mark=f:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    f.mark:SetPoint("BOTTOMRIGHT",-3,3)
    f.mark:SetShadowOffset(1,-1)
    f.label=f:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    f.label:SetPoint("TOPLEFT",3,-3)
    f.detail=f:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    f.detail:SetPoint("LEFT",f,"RIGHT",7,0)
    f.detail:SetWidth(195)
    f.detail:SetJustifyH("LEFT")
    f.detail:SetShadowOffset(1,-1)
    f.pulse=f.edge:CreateAnimationGroup()
    local a=f.pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(.28)
    a:SetDuration(.9)
    f.pulse:SetLooping("BOUNCE")
    return f
end
local function draw(f,m,s)
    local active=m and m.count>0
    local glow=active and (s.effect or "Glow")=="Glow" or false
    if f.glow~=glow and ActionButtonSpellAlertManager then
        if glow then ActionButtonSpellAlertManager:ShowAlert(f)
        elseif f.glow then ActionButtonSpellAlertManager:HideAlert(f) end
    end
    f.glow=glow
    if active and s.effect=="Pulse" then
        if not f.pulse:IsPlaying() then f.pulse:Play() end
    else f.pulse:Stop() end
    f:SetShown(m~=nil)
    if not m then return end
    local color=colors[m.state]
    f.edge:SetColorTexture(unpack(root.Color and root.Color(m.state) or color))
    if root.Shape then root.Shape(f) end
    f.detail:SetShown(s.expanded==true)
    if s.expanded then
        f.detail:SetText(m.label.."  ·  "..ns.StripSummary(m))
        f.detail:SetTextColor(unpack(color))
    end
    f.icon:SetTexture(not s.compact and m.buff and ns.SpellIcon(m.buff) or art[m.key])
    f.icon:SetDesaturated(not active)
    local value=active and 1 or .38
    f.icon:SetVertexColor(value,value,value)
    f.label:SetText(m.key=="self" and "S" or "G")
    f.mark:SetTextColor(unpack(color))
    f.mark:SetText(active and tostring(m.count) or m.state=="ok" and "|TInterface\\RaidFrame\\ReadyCheck-Ready:18|t"
        or m.state=="idle" and "-" or m.state=="blocked" and "!" or "?")
end
local function sample()
    local a,b=new("self"),new("group")
    a.state,b.state=preview or "ok",preview or "ok"
    if preview=="need" or preview=="refresh" then
        a.count,b.count=1,3
        if preview=="refresh" then a.refresh,b.refresh=1,3 end
        a.buff={name="Arcane Intellect",icon=135932}
        b.buff={name="Power Word: Fortitude",icon=135987}
        add(b,"Sample player","Fortitude")
    elseif preview=="blocked" then b.blocked,a.blocked=1,1 end
    return {a,b}
end
function WM:RefreshStrip(partial)
    if not strip then return end
    local s=WM.db.strip
    local size,gap=s.size or 40,s.gap or 6
    local scan=root.NeedsScan and root.NeedsScan()
    local model=root.moving and sample() or preview and sample() or (s.enabled or scan) and ns.StripModel(partial) or {}
    if root.SampleCoverage and not preview and not root.moving and not InCombatLockdown() then root.SampleCoverage(model) end
    if scan and not preview and not root.moving then root.Guard("Alerts",root.CheckNotices,model) end
    if not (s.enabled or root.moving or preview) then model={} end
    WM.stripModel=model
    local visible={}
    for _,m in ipairs(model) do
        if root.moving or preview or (root.Config and root.Config().collapsed and root.Config().monitor and IsInGroup()) or not s.onlyWhenMissing or m.count>0 then table.insert(visible,m) end
    end
    local theme=root.SkinDisplay and root.SkinDisplay(strip,"Reminders")
    if theme then size,gap=theme.size,theme.gap end
    local vertical=s.vertical
    if theme and theme.horizontal~=nil then vertical=not theme.horizontal end
    local width=size+(s.expanded and 210 or 0)
    strip:SetSize(#visible>1 and not vertical and width*2+gap or width,
        #visible>1 and vertical and size*2+gap or size)
    if not root.StyleStrip then strip:SetAlpha((s.opacity or 100)/100) end
    for i,f in ipairs(chips) do
        f:SetSize(size,size)
        f:ClearAllPoints()
        local offset=(i-1)*((vertical and size or width)+gap)
        f:SetPoint("TOPLEFT",strip,"TOPLEFT",vertical and 0 or offset,vertical and -offset or 0)
        draw(f,visible[i],s)
        if theme then root.StyleRow(f,theme) else f.icon:SetTexCoord(.07,.93,.07,.93) end
    end
    if root.Grip then strip.grip:SetShown(root.moving==true) end
    strip:SetShown(#visible>0)
    if root.StyleStrip then root.StyleStrip(strip,model,preview) end
    if root.Split then
        if root.Guard then root.Guard("Spell strips",root.Split,strip,model,preview) else root.Split(strip,model,preview) end
    end
    if GameTooltip:IsOwned(strip) then
        if strip:IsShown() then tooltip() else GameTooltip:Hide() end
    end
end
local function watching() return WM.db.strip.enabled or root.NeedsScan and root.NeedsScan() end
local function schedule()
    if ticking or not watching() or InCombatLockdown() then return end
    ticking=true
    local delay=root.Config and root.Config().lightweight and 6 or 3
    C_Timer.After(root.Delay and root.Delay("Reminders",delay) or delay,function()
        ticking=false
        if not InCombatLockdown() and watching() then WM:RefreshStrip() schedule() end
    end)
end
function WM:ApplyStrip()
    local s=WM.db.strip
    strip:ClearAllPoints()
    strip:SetPoint(s.point,UIParent,s.point,s.x,s.y)
    WM:RefreshStrip()
    schedule()
end
function WM:ToggleStrip()
    WM.db.strip.enabled=not watching()
    WM:ApplyStrip()
    if WM.refreshOptions then WM.refreshOptions() end
    return WM.db.strip.enabled
end
function WM:ResetStripPosition()
    local s=WM.db.strip
    s.point,s.x,s.y="TOP",0,-140
    WM:ApplyStrip()
end
function WM:Preview(state)
    preview=state
    WM:RefreshStrip()
end
function WM:CreateStrip()
    strip=CreateFrame("Frame","WellMetStrip",UIParent,"BackdropTemplate")
    WM.strip=strip
    strip:SetClampedToScreen(true)
    strip:SetMovable(true)
    strip:EnableMouse(true)
    strip:RegisterForDrag("LeftButton")
    strip:SetScript("OnDragStart",function(self)
        if root.moving or IsShiftKeyDown() and not WM.db.strip.locked then self.dragging=true self:StartMoving() end
    end)
    strip:SetScript("OnDragStop",function(self)
        if not self.dragging then return end
        self.dragging=false self:StopMovingOrSizing()
        if root.SaveAnchor then
            root.SaveAnchor(self,"basicBar")
            local pos=root.Config().basicBar
            local s=WM.db.strip
            s.point,s.x,s.y="CENTER",pos.x,pos.y
            return
        end
        local point,_,_,x,y=self:GetPoint()
        local s=WM.db.strip
        if point then s.point,s.x,s.y=point,x,y end
    end)
    strip:SetScript("OnEnter",tooltip)
    strip:SetScript("OnMouseUp",function(_,button)
        if button=="RightButton" and root.Config().collapsed and not InCombatLockdown() then root.Config().collapsed=false root.RefreshHUD() end
    end)
    strip:SetScript("OnLeave",function() if GameTooltip:IsOwned(strip) then GameTooltip:Hide() end end)
    if root.Anchor then root.Anchor(strip,"basicBar") strip.grip=root.Grip(strip) end
    chips={makeChip(),makeChip()}
    for _,event in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","GROUP_ROSTER_UPDATE","UNIT_AURA"}) do
        strip:RegisterEvent(event)
    end
    strip:SetScript("OnEvent",function(_,event,unit)
        if ns.ClearAuraCache then ns.ClearAuraCache() end
        if event=="UNIT_AURA" then
            if preview or not watching() or InCombatLockdown() or issecretvalue(unit) or type(unit)~="string" then return end
            if unit~="player" and not unit:match("^party%d+$") and not unit:match("^raid%d+$") then return end
            dirty[unit]=true
            if pending then return end
            pending=true
            C_Timer.After(.18,function()
                pending=false
                if next(dirty) and not InCombatLockdown() then WM:RefreshStrip(true) end
            end)
        else
            preview=nil
            WM:RefreshStrip()
            schedule()
        end
    end)
    WM:ApplyStrip()
end
