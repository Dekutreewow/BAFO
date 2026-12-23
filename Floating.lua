local _,R=...
local N,W=R.WellMet,R.WellMet.WM
local cfg=R.Config
local float,last
local modes={"Minimal","Compact","Standard","Expanded","Raid"}
local sizes={Small=286,Medium=344,Large=420}
local function font(parent,x,y,w)
    local t=parent:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    t:SetPoint("TOPLEFT",x,-y) t:SetWidth(w) t:SetWordWrap(false) t:SetJustifyH("LEFT")
    return t
end
local function create()
    local f=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
    f:SetMovable(true) f:SetClampedToScreen(true) f:EnableMouse(true) f:RegisterForDrag("LeftButton")
    f:SetSize(344,135)
    R.Theme.paint(f,"panel")
    R.Anchor(f,"hudPos")
    f:SetScript("OnDragStart",function()
        if not InCombatLockdown() and (R.moving or not cfg().hudLocked and IsShiftKeyDown()) then
            f.dragging=true f:StartMoving()
        end
    end)
    f:SetScript("OnDragStop",function()
        if f.dragging then f:StopMovingOrSizing() f.dragging=false R.SaveAnchor(f,"hudPos") end
    end)
    f:SetScript("OnMouseUp",function(_,btn)
        if btn=="RightButton" then R.OpenOptionsWindow("floating") end
    end)
    f:SetScript("OnEnter",function() if cfg().hudHover and last then f.hovered=true R.ShowFloat(last) end end)
    f:SetScript("OnLeave",function() if f.hovered then f.hovered=false if last then R.ShowFloat(last) end end end)
    f:SetScript("OnHide",function() f.hovered=false if f.dragging then f:StopMovingOrSizing() f.dragging=false end end)
    f.hovered=false f.dragging=false f.meter=false f.page=0
    f:SetScript("OnMouseWheel",function(_,delta)
        if last then f.page=math.max(0,f.page-delta) R.ShowFloat(last) end
    end)
    f.title=font(f,12,10,315)
    f.icons={} f.lines={} f.cells={}
    function f.ensureIcons(limit)
    for i=#f.icons+1,limit do
        local icon=CreateFrame("Frame",nil,f)
        icon:SetSize(36,36)
        icon.art=icon:CreateTexture(nil,"ARTWORK") icon.art:SetAllPoints()
        icon.count=font(icon,2,20,35)
        icon.count:SetShadowOffset(1,-1)
        icon:EnableMouseMotion(true)
        icon:SetScript("OnEnter",function()
            if not icon.spell then return end
            GameTooltip:SetOwner(icon,"ANCHOR_TOP")
            local id=N.SpellId(icon.spell)
            if id then GameTooltip:SetSpellByID(id) else GameTooltip:SetText(icon.spell.name) end
            GameTooltip:Show()
        end)
        icon:SetScript("OnLeave",function() GameTooltip:Hide() end)
        f.icons[i]=icon
    end
    end
    for i=1,11 do f.lines[i]=font(f,12,0,320) end
    for i=1,40 do f.cells[i]=font(f,0,0,62) end
    return f
end
function R.HideFloat()
    last=nil
    if float then float:Hide() end
end
local function locate(t,x,y,w)
    t:ClearAllPoints() t:SetPoint("TOPLEFT",x,-y) t:SetWidth(w)
end
local function grid(f,d,width,y)
    local units,list={},{}
    for _,r in ipairs(d.rows) do
        local u=r.c.unit
        if not units[u] then units[u]=r list[#list+1]=u
        elseif units[u].rank>r.rank then units[u]=r end
    end
    local step=(width-20)/5
    for i,u in ipairs(list) do
        if i>40 then break end
        local t,r=f.cells[i],units[u]
        locate(t,10+(i-1)%5*step,y+math.floor((i-1)/5)*21,step-2)
        t:SetText(({"|cffff7766! ","|cffffbd58~ ","|cffff936a? ","|cff78dd86+ ","|cffaaaaaa- "})[r.rank]..(r.c.name or u).."|r")
        t:Show()
    end
    return y+math.ceil(math.min(40,#list)/5)*21
end
function R.ShowFloat(d)
    local p=cfg()
    if not p.floating or R.SafeMode() or InCombatLockdown() or not N.AurasReadable() then R.HideFloat() return end
    last=d
    if not float then float=create() end
    local f=float
    local mode=IsInRaid() and (p.hudRaid or "Raid") or IsInGroup() and (p.hudParty or "Standard") or p.hudSolo or "Compact"
    if f.hovered or R.moving or p.hudExpand and d.n>0 then mode="Expanded"
    elseif p.hudCollapse and d.n==0 and d.counts[3]==0 and not d.why then mode="Minimal" end
    local w=sizes[p.hudSize] or 344
    f:SetWidth(w)
    f:SetScale((tonumber(p.hudScale) or 100)/100)
    R.PaintLive(f)
    local a=(tonumber(p.hudAlpha) or 90)/100
    f:SetBackdropColor(.035,.04,.055,a)
    local col=RAID_CLASS_COLORS[W.classToken]
    if col and p.hudClass then f:SetBackdropBorderColor(col.r,col.g,col.b,1) end
    local context=p.adaptive and R.Context and R.Context()
    if context=="Reduced" then mode="Minimal" end
    f:SetAlpha(context=="Dim" and .4 or 1)
    local style=R.SkinDisplay and R.SkinDisplay(f,"HUD")
    local size=style and style.size or 36
    local stride=size+(style and style.gap or 6)
    local full=mode~="Minimal" and mode~="Compact"
    local y=full and 41 or 9
    if f.meterWidth~=w then
        if not f.meter then
            f.meter=f:CreateTexture(nil,"ARTWORK") f.meter:SetPoint("TOPLEFT",12,-30)
            f.meter:SetColorTexture(.34,.85,.55,.95)
        end
        f.meterWidth=w
    end
    f.meter:SetSize(math.max(.1,(w-24)*d.ok/math.max(1,d.total)),4)
    f.meter:SetShown(full and d.ok>0)
    f.title:SetWidth(w-24)
    f.title:SetText("|cffffd16aBAFO|r    "..(d.total>0 and ("%d/%d covered"):format(d.ok,d.total) or "Self").."    "..(GetBindingKey(N.CLICK_ACTION) or "Unbound"))
    f.title:SetShown(full)
    local cols=math.floor((w-20)/stride)
    local count=math.max(1,#d.spells)
    f.ensureIcons(count)
    for i,h in ipairs(f.icons) do
        local s=d.spells[i]
        if i<=count then
            h:SetSize(size,size) h:ClearAllPoints() h:SetPoint("TOPLEFT",12+(i-1)%cols*stride,-y-math.floor((i-1)/cols)*stride)
            local crop=style and style.crop or 0 h.art:SetTexCoord(crop,1-crop,crop,1-crop)
            if style then R.StyleText(h.count,style) end
            h.spell=s and s.buff
            h.art:SetTexture(s and N.SpellIcon(s.buff) or 135987)
            h.count:SetText(not s and "—" or s.need>0 and "|cffffcc55"..s.need.."|r" or s.blocked>0 and "!" or s.left and R.Countdown(s.left) or "+")
            h:Show()
        else h:Hide() end
    end
    y=y+math.ceil(count/cols)*stride
    local lines={}
    if mode~="Minimal" then
        lines[1]=d.title
        if d.target then lines[#lines+1]=d.target end
    end
    if full then
        lines[#lines+1]=d.n.." casts    "..(d.cost and d.cost.." mana" or "Cost unknown")
    end
    f:EnableMouseWheel(mode=="Expanded")
    if mode=="Expanded" then
        local items={}
        for i,v in ipairs(d.full) do items[#items+1]=i..". "..v.buff.name.."  >  "..(v.cand.name or v.cand.unit) end
        for _,r in ipairs(d.rows) do
            if r.rank==3 then items[#items+1]=(r.c.name or r.c.unit).."   "..(r.b and r.b.name or "").."   "..r.state end
        end
        local pages=math.ceil(#items/7)
        f.page=math.min(f.page,math.max(0,pages-1))
        if pages>1 then lines[#lines+1]="Scroll    "..(f.page+1).." / "..pages end
        for i=f.page*7+1,math.min(#items,f.page*7+7) do lines[#lines+1]=items[i] end
    else f.page=0 end
    for i,t in ipairs(f.lines) do
        if style then R.StyleText(t,style) end
        if lines[i] then locate(t,12,y,w-24) t:SetText(lines[i]) y=y+21 end
        t:SetShown(lines[i]~=nil)
    end
    for _,t in ipairs(f.cells) do t:Hide() end
    if mode=="Raid" then y=grid(f,d,w,y) end
    f:SetHeight(y+8)
    if not f.dragging then
        local pos=p.hudPos or {}
        f:ClearAllPoints() f:SetPoint("CENTER",UIParent,"CENTER",pos.x or -300,pos.y or 60)
    end
    f:Show()
end
R.ExtraKeywords.floating="hud unified floating solo raid expand collapse scaling"
R.SuitePage("floating","Floating assistant",2.14,655,function(f,text,b,cycle)
    local function opt(i,label,k,values,d)
        cycle(18+i%2*290,58+math.floor(i/2)*40,280,label,cfg,k,values or {false,true},d or false,R.RefreshHUD)
    end
    opt(0,"Floating assistant","floating")
    opt(1,"Lock position","hudLocked")
    opt(2,"Solo","hudSolo",modes,"Compact")
    opt(3,"Party / dungeon","hudParty",modes,"Standard")
    opt(4,"Raid","hudRaid",modes,"Raid")
    opt(5,"Width preset","hudSize",{"Small","Medium","Large"},"Medium")
    opt(6,"Expand on hover","hudHover")
    opt(7,"Expand for casts","hudExpand")
    opt(8,"Collapse when covered","hudCollapse")
    opt(9,"Class border","hudClass")
    opt(10,"Background (%)","hudAlpha",{0,25,50,70,80,90,100},90)
    opt(11,"Scale (%)","hudScale",{70,80,90,100,110,120,130,150},100)
    b(18,320,278,"Move and align",R.Position)
    b(308,320,278,"Center on screen",function() cfg().hudPos={x=0,y=0} R.RefreshHUD() end)
    text(18,380,562,"Shift-drag to move. Right-click to open these settings. Hover a spell for details. Minimal shows spell icons. Compact adds your next cast. Standard adds coverage and cost. Expanded adds the queue and outstanding buffs.")
    text(18,484,562,"Raid shows up to 40 players. ! missing    ~ expiring    ? blocked    + covered    – unassigned. Your original displays remain independent.")
    b(18,572,278,"Individual displays",function() R.OpenOptionsWindow("displays") end)
    b(308,572,278,"Save or share layout",function() R.OpenOptionsWindow("archive") end)
end,function() return W~=nil end)

