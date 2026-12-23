local _,R=...
local N,W=R.WellMet,R.WellMet.WM
local cfg=R.Config
local frames,guides={},{}
local function map(k)
    local c=cfg()
    if type(c[k])~="table" then c[k]={} end
    return c[k]
end
local function rank(b)
    return tonumber(map("iconOrder")[b.key]) or b.index or 100
end
function R.IconBefore(a,b)
    local x,y=rank(a.buff),rank(b.buff)
    if x==y then return a.buff.name<b.buff.name end
    return x<y
end
function R.IconList()
    local list={}
    for _,k in ipairs(W.caster.all) do list[#list+1]={buff=W.caster.buffs[k]} end
    table.sort(list,R.IconBefore)
    return list
end
function R.MoveIcon(from,to)
    if InCombatLockdown() then return end
    local items=R.IconList()
    if not items[from] or not items[to] then return end
    table.insert(items,to,table.remove(items,from))
    local order=map("iconOrder")
    for i,v in ipairs(items) do order[v.buff.key]=i end
    R.RefreshHUD()
end
function R.Layout(count,s)
    local columns=cfg().wrap and math.min(count,tonumber(cfg().columns) or 3) or s.vertical and 1 or count
    columns=math.max(1,math.floor(columns))
    return columns,math.ceil(count/columns)
end
function R.Countdown(n)
    n=math.max(0,n)
    if cfg().countdown=="Seconds" then return tostring(math.ceil(n)) end
    if cfg().countdown=="Short" then return n>=60 and math.ceil(n/60).."m" or math.ceil(n).."s" end
    return R.Clock(n)
end
function R.Decorate(b,s)
    local c=cfg()
    local col=R.Palette[map("iconColor")[s.buff.key]] or R.Color(s.state)
    b.edge:SetColorTexture(unpack(col))
    local font=GameFontHighlight:GetFont()
    local size=math.min(20,math.max(9,tonumber(c.iconFont) or 11))
    b.time:SetFont(font,size,"OUTLINE")
    b.top:SetFont(font,size,"OUTLINE")
    if c.sweeps and type(b.expiration)=="number" and type(s.duration)=="number" and s.duration>0 then
        if not b.sweep then
            b.sweep=CreateFrame("Cooldown",nil,b,"CooldownFrameTemplate")
            b.sweep:SetAllPoints(b.icon)
            b.sweep:SetHideCountdownNumbers(true)
            b.sweep:SetDrawEdge(false)
            b.sweep:SetDrawBling(false)
        end
        b.sweep:SetCooldown(b.expiration-s.duration,s.duration)
        b.sweep:Show()
    elseif b.sweep then b.sweep:Hide() end
end
local function line(i,offset)
    if not guides[i] then
        local t=UIParent:CreateTexture(nil,"OVERLAY")
        t:SetColorTexture(1,.78,.32,.65)
        guides[i]=t
    end
    local t=guides[i]
    t:ClearAllPoints()
    t:SetPoint("CENTER",UIParent,"CENTER",i==1 and offset or 0,i==2 and offset or 0)
    t:SetSize(i==1 and 1 or UIParent:GetWidth(),i==2 and 1 or UIParent:GetHeight())
    t:Show()
end
local function hideGuides() for _,t in pairs(guides) do t:Hide() end end
local function screenCenter(f)
    local scale=f:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local x,y=f:GetCenter()
    if x and y then return x*scale,y*scale,scale end
end
local function snap(f,preview)
    local x,y,scale=screenCenter(f)
    if not x then return end
    local a,b=UIParent:GetCenter()
    local step=tonumber(cfg().grid11) or 0
    if step>0 and step<=64 then x=a+math.floor((x-a)/step+.5)*step y=b+math.floor((y-b)/step+.5)*step end
    local dx,dy=a-x,b-y
    for _,other in pairs(frames) do
        if other~=f and other:IsVisible() then
            local u,v=screenCenter(other)
            if u and math.abs(u-x)<math.abs(dx) then dx=u-x end
            if v and math.abs(v-y)<math.abs(dy) then dy=v-y end
        end
    end
    hideGuides()
    if cfg().snap==false then return (x-a)/scale,(y-b)/scale end
    if math.abs(dx)<=9 then x=x+dx if preview then line(1,x-a) end end
    if math.abs(dy)<=9 then y=y+dy if preview then line(2,y-b) end end
    return (x-a)/scale,(y-b)/scale
end
function R.Anchor(f,key)
    frames[key]=f
    local tracker=CreateFrame("Frame",nil,f)
    f:HookScript("OnDragStart",function()
        if f.dragging or f.moving then
            tracker:SetScript("OnUpdate",function(self)
                if not (f.dragging or f.moving) or InCombatLockdown() then self:SetScript("OnUpdate",nil) hideGuides() return end
                snap(f,true)
            end)
        end
    end)
    f:HookScript("OnHide",hideGuides)
end
function R.SaveAnchor(f,key)
    local x,y=snap(f,false)
    if not x then return end
    cfg()[key]={x=x,y=y}
    f:ClearAllPoints() f:SetPoint("CENTER",UIParent,"CENTER",x,y)
end
function R.Grip(f)
    local h=CreateFrame("Button",nil,f)
    h:SetSize(19,19) h:SetPoint("BOTTOMRIGHT",8,-8)
    h:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    h:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    h:RegisterForDrag("LeftButton")
    local function finish()
        if not h.start then return end
        h.start=nil h:SetScript("OnUpdate",nil)
        if not InCombatLockdown() then R.RefreshHUD() end
    end
    h:SetScript("OnDragStop",finish)
    h:SetScript("OnHide",function() h.start=nil h:SetScript("OnUpdate",nil) end)
    h:SetScript("OnDragStart",function()
        if not R.moving or InCombatLockdown() then return end
        h.start=GetCursorPosition()
        local size=W.db.strip.size or 40
        h:SetScript("OnUpdate",function()
            if InCombatLockdown() then finish() return end
            local v=math.min(72,math.max(32,math.floor(size+(GetCursorPosition()-h.start)/UIParent:GetEffectiveScale())))
            if W.db.strip.size~=v then W.db.strip.size=v W:RefreshStrip() end
        end)
    end)
    h:SetFrameLevel((f:GetFrameLevel() or 1)+6)
    return h
end
R.ExtraKeywords.designer="resize move snap icon layout cooldown sweep color timer drag"
R.SuitePage("designer","Reminder designer",8.2,680,function(f,text,b,cycle)
    local function strip() return W.db.strip end
    local function opt(i,label,key,values,d,source)
        cycle(18+i%2*288,56+math.floor(i/2)*39,280,label,source or cfg,key,values or {false,true},d or false,R.RefreshHUD)
    end
    opt(0,"Spell strips","separate")
    opt(1,"Wrap into rows","wrap")
    opt(2,"Vertical when unwrapped","vertical",nil,false,strip)
    opt(3,"Columns","columns",{2,3,4,5,6},3)
    local function slider(x,label,source,key,low,high,default)
        local h=CreateFrame("Slider",nil,f,"BackdropTemplate")
        h:SetSize(164,15) h:SetPoint("TOPLEFT",x+110,-140)
        h:SetOrientation("HORIZONTAL")
        h:SetMinMaxValues(low,high) h:SetValueStep(1) h:SetObeyStepOnDrag(true)
        h:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
        local track=h:CreateTexture(nil,"BACKGROUND")
        track:SetColorTexture(.62,.46,.23,.85)
        track:SetHeight(3) track:SetPoint("LEFT") track:SetPoint("RIGHT")
        local sync
        text(x,140,109,function()
            local v=source()[key] or default
            sync=true h:SetValue(v) sync=false
            return label.."  "..v
        end)
        h:SetScript("OnValueChanged",function(_,value)
            if sync or InCombatLockdown() then return end
            source()[key]=math.floor(value+.5)
            f.refresh()
        end)
        h:EnableMouseWheel(true)
        h:SetScript("OnMouseWheel",function(_,delta)
            if InCombatLockdown() then return end
            h:SetValue(math.max(low,math.min(high,(source()[key] or default)+delta)))
            R.RefreshHUD()
        end)
        h:SetScript("OnMouseDown",function(_,which)
            if which=="RightButton" and not InCombatLockdown() then h:SetValue(default) R.RefreshHUD() end
        end)
        h:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT") GameTooltip:SetText(label)
            GameTooltip:AddLine("Scroll for fine adjustments. Right-click to reset.") GameTooltip:Show()
        end)
        h:SetScript("OnLeave",function() GameTooltip:Hide() end)
        h:SetScript("OnMouseUp",function() if not InCombatLockdown() then R.RefreshHUD() end end)
    end
    slider(18,"Icon size",strip,"size",32,72,40)
    slider(306,"Text size",cfg,"iconFont",9,18,11)
    opt(6,"Countdown","countdown",{"Clock","Short","Seconds"},"Clock")
    opt(7,"Cooldown sweeps","sweeps")
    opt(8,"Snap to centers","snap",nil,true)
    opt(9,"Show reminders","enabled",nil,true,strip)
    b(18,258,280,"Move / resize displays",R.Position)
    b(306,258,280,"Reset colors and order",function() cfg().iconOrder=nil cfg().iconColor=nil R.RefreshHUD() end)
    text(18,310,560,"Enable Spell strips for per-spell styling. Drag a spell onto another to reorder. Click to select its border color. In move mode drag a lower corner to resize icons. Use /bafo move to finish.")
    local selected=W.caster.all[1]
    local buttons={}
    local function refresh()
        for i,v in ipairs(R.IconList()) do
            local h=buttons[i]
            h.key=v.buff.key
            h:SetNormalTexture(N.SpellIcon(v.buff))
            h:SetAlpha(h.key==selected and 1 or .68)
        end
    end
    for i=1,#W.caster.all do
        local index=i
        local h=CreateFrame("Button",nil,f)
        buttons[i]=h
        h:SetSize(38,38) h:SetPoint("TOPLEFT",18+(i-1)%12*47,-388-math.floor((i-1)/12)*44)
        h:RegisterForDrag("LeftButton")
        h:SetScript("OnClick",function() selected=h.key f.refresh() end)
        h:SetScript("OnDragStart",function() h:SetAlpha(.25) end)
        h:SetScript("OnDragStop",function()
            for j,target in ipairs(buttons) do if target:IsMouseOver() then R.MoveIcon(index,j) break end end
            f.refresh()
        end)
        h:SetScript("OnEnter",function()
            GameTooltip:SetOwner(h,"ANCHOR_TOP") local spell=W.caster.buffs[h.key]
            local id=N.SpellId(spell)
            if id then GameTooltip:SetSpellByID(id) else GameTooltip:SetText(spell.name) end
            GameTooltip:Show()
        end)
        h:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    text(18,498,560,function()
        refresh()
        return W.caster.buffs[selected].name.."   ·   "..(map("iconColor")[selected] or "Status")
    end,"GameFontNormal")
    for i,k in ipairs({"Status","Gold","Silver","Blue","Green","Orange","Red","Violet"}) do
        b(18+(i-1)%4*144,535+math.floor((i-1)/4)*38,138,k,function()
            local colors=map("iconColor")
            colors[selected]=k
            if k=="Status" then colors[selected]=nil end
            R.RefreshHUD()
        end)
    end
end,function() return W~=nil end)
function R.InlinePreview(id,f,text,updates)
    if not W or not W.caster or (id~="designer" and id~="visual" and id~="reminders") then return end
    local y=f.height-10
    f.height=y+315
    text(18,y,560,"Preview   ·   Sample spell strip","GameFontNormal")
    local chips={}
    for i=1,3 do chips[i]=R.Chip(f) end
    table.insert(updates,function()
        local s=W.db.strip
        local size=s.size or 40
        local step=size+(s.gap or 6)
        local cols=R.Layout(3,s)
        local list=R.IconList()
        for i,h in ipairs(chips) do
            local v=list[i] or list[1]
            h:ClearAllPoints()
            h:SetSize(size,size)
            h:SetPoint("TOPLEFT",18+(i-1)%cols*step,-y-32-math.floor((i-1)/cols)*step)
            h.icon:SetTexture(N.SpellIcon(v.buff))
            h.top:SetText(i==1 and "S" or "G")
            h.expiration=i>1 and GetTime()+i*24 or nil
            h.time:SetText(i==1 and "!" or R.Countdown(i*24))
            R.Decorate(h,{buff=v.buff,state=({"need","refresh","ok"})[i],duration=120})
            R.Shape(h)
        end
    end)
end

