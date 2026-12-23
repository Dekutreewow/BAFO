local _,R=...
local N,W=R.WellMet,R.WellMet.WM
local cfg=R.Config
local palette={Gold={1,.82,.4},Silver={.8,.87,1},Blue={.35,.82,1},Orange={1,.6,.15},Green={.33,.88,.46},Red={1,.32,.24},Violet={.83,.56,1}}
R.Palette=palette
function R.ValidateStyle(c)
    for key,range in pairs({chargeLimit={0,100},stockLimit={0,100},personalAlpha={10,100},pauseAlpha={0,100},hudScale={70,150},hudAlpha={0,100},boardScale={70,130},boardAlpha={40,100},iconFont={9,18},columns={2,6},minMana={0,100},miniSize={65,160},monitorFont={10,18},background={35,100}}) do
        local n=c[key]
        if type(n)~="number" or not (n>=range[1] and n<=range[2]) then c[key]=nil end
    end
    for _,key in ipairs({"hudSolo","hudParty","hudRaid"}) do
        if not ({Minimal=true,Compact=true,Standard=true,Expanded=true,Raid=true})[c[key]] then c[key]=nil end
    end
    if not ({Small=true,Medium=true,Large=true})[c.hudSize] then c.hudSize=nil end
    for _,k in ipairs({"selfBar","groupBar","monitorPos","nextPos","hudPos","personalPos","weaponPos","mainHandPos","offHandPos","foodPos","receivedPos","appliedPos","basicBar"}) do
        local pos=c[k]
        if type(pos)~="table" or type(pos.x)~="number" or type(pos.y)~="number" or not (math.abs(pos.x)<=10000 and math.abs(pos.y)<=10000) then c[k]=nil end
    end
    for _,k in ipairs({"shape","priority","skin","accent","needColor","refreshColor","okColor"}) do
        if type(c[k])~="string" then c[k]=nil end
    end
end
local defaults={need="Blue",refresh="Orange",ok="Green",blocked="Red",unknown="Silver",idle="Silver"}
local legible={need="Orange",refresh="Gold",ok="Blue",blocked="Violet",unknown="Silver",idle="Silver"}
function R.Color(key)
    if cfg().clearStatus12 and legible[key] then return palette[legible[key]] end
    return palette[cfg()[key.."Color"]] or palette[defaults[key]] or palette.Silver
end
function R.Accent()
    local c=cfg()
    if palette[c.accent] then return palette[c.accent] end
    if R.Theme10 then local _,accent=R.Theme10(c) if accent then return accent end end
    if c.skin=="Class" then
        local col=RAID_CLASS_COLORS[select(2,UnitClass("player"))]
        if col then return {col.r,col.g,col.b} end
    end
    return c.skin=="Midnight" and palette.Silver or palette.Gold
end
function R.Recolor()
    for t in pairs(R.Theme.headings) do t:SetTextColor(unpack(R.Accent())) end
end
function R.PaintLive(f,kind)
    local c=cfg()
    local theme=c.skin
    local opacity=(tonumber(c.background) or 100)/100
    local a=R.Accent()
    if theme~="Classic" and f.wasClassic then
        f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=10})
    end
    f.wasClassic=theme=="Classic"
    if theme=="Classic" then
        f:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=14})
        f:SetBackdropColor(1,1,1,opacity)
    else
        local bg=R.Theme10 and R.Theme10(c)
        local base=kind=="window" and .065 or .105
        if kind=="black" or theme=="Black" then base=.02 end
        if bg then f:SetBackdropColor(bg[1],bg[2],bg[3],theme=="Minimal" and .66*opacity or opacity)
        elseif kind=="black" then f:SetBackdropColor(.02,.02,.02,opacity)
        elseif theme=="Modern" or not theme then f:SetBackdropColor(.035,.05,.071,opacity)
        elseif theme=="Gold" then f:SetBackdropColor(.055,.045,.035,opacity)
        elseif theme=="Midnight" then f:SetBackdropColor(.025,.055,.12,opacity)
        else f:SetBackdropColor(base,base+.006,base+.018,opacity) end
    end
    f:SetBackdropBorderColor(a[1]*.76,a[2]*.76,a[3]*.76,(c.noBorder or theme=="Minimal") and 0 or 1)
end
function R.Shape(f)
    local style=cfg().shape or "Square"
    if f.shape==style then return end
    f.shape=style
    f.edge:SetShown(style~="Borderless")
    if style=="Rounded" then
        if not f.roundMask then
            f.roundMask=f:CreateMaskTexture()
            f.roundMask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            f.roundMask:SetAllPoints()
        end
        f.icon:AddMaskTexture(f.roundMask)
        f.edge:AddMaskTexture(f.roundMask)
    elseif f.roundMask then
        f.icon:RemoveMaskTexture(f.roundMask)
        f.edge:RemoveMaskTexture(f.roundMask)
    end
end
local function fade(f,to)
    if f.goal==to then return end
    f.goal=to
    local start,elapsed=f:GetAlpha(),0
    f:SetScript("OnUpdate",function(self,dt)
        elapsed=math.min(.3,elapsed+dt)
        self:SetAlpha(start+(to-start)*elapsed/.3)
        if elapsed>=.3 then self:SetScript("OnUpdate",nil) end
    end)
end
R.Fade=fade
function R.Observe(r,c,b,state)
    if R.SafeMode and R.SafeMode() then return end
    if not cfg().separate and not cfg().expireTone then return end
    local times=state~="need" and N.AuraTimes(c.unit,b)
    local left=times and type(times.left)=="number" and times.left or nil
    r.icons[#r.icons+1]={buff=b,state=state,duration=times and type(times.duration)=="number" and times.duration or nil,untilTime=left and GetTime()+left,name=c.name,key=c.key}
end
local weights={need=1,refresh=2,ok=3}
function R.Collect(m,r)
    if #r.icons==0 then return end
    m.spells=m.spells or {}
    for _,v in ipairs(r.icons) do
        local k=v.buff.key
        local s=m.spells[k]
        if not s then s={buff=v.buff,state=v.state,units={},count=0} m.spells[k]=s end
        if weights[v.state]<weights[s.state] then s.state=v.state end
        if v.untilTime and (not s.untilTime or v.untilTime<s.untilTime) then s.untilTime=v.untilTime s.duration=v.duration end
        if v.state~="ok" then s.count=s.count+1 end
        s.units[#s.units+1]=v
    end
end
local strips,expiry={},{}
local function createBar(key)
    local f=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
    f.icons={}
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",function(self)
        if R.moving or IsShiftKeyDown() and not W.db.strip.locked then self.dragging=true self:StartMoving() end
    end)
    f:SetScript("OnDragStop",function(self)
        if not self.dragging then return end
        self:StopMovingOrSizing()
        self.dragging=nil
        if R.SaveAnchor then R.SaveAnchor(self,key.."Bar") return end
        local x,y=self:GetCenter()
        local cx,cy=UIParent:GetCenter()
        cfg()[key.."Bar"]={x=x-cx,y=y-cy}
    end)
    f:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_BOTTOM")
        GameTooltip:AddLine(key=="self" and "Self" or "Party / Raid")
        for _,s in ipairs(self.list) do
            GameTooltip:AddLine(s.buff.name,1,.84,.4)
            for i,u in ipairs(s.units) do
                if i>8 then GameTooltip:AddLine("+"..(#s.units-8)) break end
                GameTooltip:AddDoubleLine(u.name,u.state=="need" and "Missing" or u.untilTime and R.Clock(u.untilTime-GetTime()) or "Active")
            end
        end
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave",function() if GameTooltip:IsOwned(f) then GameTooltip:Hide() end end)
    f:SetScript("OnMouseUp",function(_,button)
        if button=="RightButton" and cfg().collapsed and not InCombatLockdown() then cfg().collapsed=false R.RefreshHUD() end
    end)
    if R.Anchor then R.Anchor(f,key.."Bar") f.grip=R.Grip(f) end
    strips[key]=f
    return f
end
local function label(f,x,y,width)
    local t=f:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    t:SetPoint("TOPLEFT",x,-y)
    t:SetJustifyH("LEFT")
    t:SetWidth(width)
    t:SetWordWrap(false)
    return t
end
local function chip(f)
    local b=CreateFrame("Frame",nil,f)
    b.edge=b:CreateTexture(nil,"BACKGROUND")
    b.edge:SetAllPoints()
    b.icon=b:CreateTexture(nil,"ARTWORK")
    b.icon:SetPoint("TOPLEFT",2,-2)
    b.icon:SetPoint("BOTTOMRIGHT",-2,2)
    b.top=label(b,3,3,80)
    b.time=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    b.time:SetPoint("BOTTOM",0,3)
    b.time:SetShadowOffset(1,-1)
    return b
end
R.Chip=chip
local function showBar(key,list)
    local c,s=cfg(),W.db.strip
    local f=strips[key] or createBar(key)
    f.list=list
    local style=R.SkinDisplay and R.SkinDisplay(f,key=="self" and "Self strip" or "Party strip")
    local size=style and style.size or math.max(32,s.size or 40)
    local step=size+(style and style.gap or s.gap or 6)
    local cols,rows
    if style and style.horizontal~=nil then cols=style.horizontal and #list or 1 rows=math.ceil(#list/cols)
    elseif R.Layout then cols,rows=R.Layout(#list,s)
    else cols=s.vertical and 1 or #list rows=math.ceil(#list/cols) end
    f:SetSize((cols-1)*step+size,(rows-1)*step+size)
    if f.grip then f.grip:SetShown(R.moving==true) end
    if not f.dragging then
        local pos=c[key.."Bar"]
        f:ClearAllPoints()
        f:SetPoint("CENTER",UIParent,"CENTER",pos and pos.x or (key=="self" and -135 or 135),pos and pos.y or 220)
    end
    f:EnableMouse(R.moving or not c.through)
    local active=false
    for i,spec in ipairs(list) do
        local b=f.icons[i] or chip(f)
        f.icons[i]=b
        b:SetSize(size,size)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT",(i-1)%cols*step,-math.floor((i-1)/cols)*step)
        b.edge:SetColorTexture(unpack(R.Color(spec.state)))
        b.icon:SetTexture(N.SpellIcon(spec.buff))
        b.top:SetText((key=="self" and "S" or "G")..(spec.count>0 and " "..spec.count or ""))
        b.expiration=spec.state~="need" and spec.untilTime or nil
        b.time:SetText(spec.state=="need" and "!" or b.expiration and (R.Countdown or R.Clock)(b.expiration-GetTime()) or "OK")
        if b.expiration and not b.timer then
            b.timer=true
            local function updateTime()
                if not b:IsVisible() or not b.expiration then b.timer=nil return end
                b.time:SetText((R.Countdown or R.Clock)(b.expiration-GetTime()))
                C_Timer.After(1,updateTime)
            end
            C_Timer.After(1,updateTime)
        end
        if R.Decorate then R.Decorate(b,spec) end
        if style then R.StyleRow(b,style) else b.icon:SetTexCoord(0,1,0,1) end
        R.Shape(b)
        b:Show()
        active=active or spec.count>0
    end
    for i=#list+1,#f.icons do f.icons[i]:Hide() end
    local context=c.adaptive and R.Context and R.Context()
    f:SetShown(context~="Hidden" and not (context=="Reduced" and not active))
    fade(f,context=="Dim" and .35 or R.moving and 1 or c.fade and not active and .28 or (s.opacity or 100)/100)
end
function R.Split(strip,model,preview)
    local c=cfg()
    if R.SafeMode and R.SafeMode() then
        for _,f in pairs(strips) do f:Hide() end
        expiry={} return
    end
    local shown,now,nextExpiry={},GetTime(),{}
    local sound=false
    if not preview and not R.moving and not InCombatLockdown() and (c.separate or c.expireTone) then
        for _,m in ipairs(model) do
            local list={}
            for _,s in pairs(m.spells or {}) do
                for _,v in ipairs(s.units) do
                    local id=v.key.."|"..v.buff.key
                    if v.untilTime then nextExpiry[id]=v.untilTime
                    elseif v.state=="need" and expiry[id] and math.abs(now-expiry[id])<5 then sound=true end
                end
                if s.count>0 or not W.db.strip.onlyWhenMissing or c.collapsed then list[#list+1]=s end
            end
            if c.separate and #list>0 then
                table.sort(list,R.IconBefore or function(a,b) return a.buff.name<b.buff.name end)
                showBar(m.key,list)
                shown[m.key]=true
            end
        end
    end
    if R.moving and c.separate and not InCombatLockdown() then
        for _,k in ipairs({"self","group"}) do
            showBar(k,{{buff={name="Fortitude",icon=135987},state="need",count=1,units={}}})
            shown[k]=true
        end
    end
    if next(shown) then strip:Hide() end
    for k,f in pairs(strips) do if not shown[k] then f:Hide() end end
    expiry=nextExpiry
    if sound and c.expireTone and not R.Quiet() and not (R.Silent and R.Silent()) then PlaySoundFile("Interface\\AddOns\\BAFO\\Modules\\TFTB\\Includes\\Sounds\\Buff.ogg","SFX") end
end
local function matrixRow(parent)
    local f=CreateFrame("Frame",nil,parent)
    f:SetSize(448,18)
    f.bar=f:CreateTexture(nil,"BACKGROUND")
    f.bar:SetPoint("TOPLEFT")
    f.bar:SetColorTexture(.15,.65,.28,.28)
    f.name=label(f,3,1,140)
    f.spells={}
    for i=1,7 do f.spells[i]=label(f,144+(i-1)*32,1,32) end
    f.status=label(f,373,1,75)
    f:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:AddLine(self.data.c.name or self.data.c.unit)
        for _,row in ipairs(self.data.rows) do
            GameTooltip:AddDoubleLine(row.b and row.b.name or "Status",row.state..(row.left and "  "..R.Clock(row.left) or ""))
        end
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave",function() if GameTooltip:IsOwned(f) then GameTooltip:Hide() end end)
    return f
end
function R.Matrix(board,rows,c)
    R.PaintLive(board)
    local style=R.SkinDisplay and not board.demo and R.SkinDisplay(board,"Monitor")
    if not board.matrix then
        board.matrix=CreateFrame("Frame",nil,board)
        board.matrix:SetAllPoints()
        board.matrix.pool={}
        board.matrix.groupButtons={} board.matrix.folded={} board.matrix.demo=board.demo==true
        if board.demo==true then board.matrix.redraw=board.redraw else board.matrix.redraw=false end
    end
    for _,line in ipairs(board.lines) do for _,l in ipairs(line) do l:SetText("") end end
    local matrix=board.matrix
    matrix:Show()
    local list,byUnit={},{}
    for _,r in ipairs(rows) do
        local key=r.c.unit
        local d=byUnit[key]
        if not d then
            d={c=r.c,rows={},spells={},ok=0,needs=0}
            byUnit[key]=d
            list[#list+1]=d
        end
        table.insert(d.rows,r)
        if r.rank==4 then d.ok=d.ok+1 else d.needs=d.needs+1 end
        if r.b then d.spells[r.b.key]=r end
    end
    local size=style and style.font or c.compactRaid and 11 or tonumber(c.monitorFont) or 13
    local step=size+(c.compactRaid and 4 or 9)
    local headers=0
    if R.GroupHeaders then list,headers=R.GroupHeaders(matrix,list,step) else for _,d in ipairs(list) do d.extra=0 end end
    local scale=math.min(1,(UIParent:GetHeight()-40)/(60+(#list+headers)*step)/((tonumber(c.boardScale) or 100)/100))
    matrix:SetScale(scale)
    for _,h in pairs(matrix.groupButtons) do
        h:ClearAllPoints() h:SetPoint("TOPLEFT",12,-34/scale-h.offset*step)
    end
    board:SetHeight(45+math.max(#list+headers,1)*step*scale)
    board.title:SetText(board.summary or R.L("Group buffs").."   ·   "..#list.."   ·   "..R.L("Covered"))
    local idle=true
    for i,d in ipairs(list) do
        local f=matrix.pool[i] or matrixRow(matrix)
        matrix.pool[i]=f
        f.data=d
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT",12,-34/scale-(i-1+d.extra)*step)
        f:SetHeight(step)
        if matrix.demo then f:EnableMouse(false) elseif R.BindRow then f.hit=R.BindRow(f,f.hit,d.c,d.rows) f:EnableMouse(false) else f:EnableMouse(not c.through and not R.moving) end
        local face=GameFontHighlight:GetFont()
        for _,l in ipairs({f.name,f.status}) do l:SetFont(face,size,"") end
        local col=d.c.class and RAID_CLASS_COLORS[d.c.class]
        if style then R.StyleText(f.name,style) R.StyleText(f.status,style) end
        if col and c.classNames~=false then f.name:SetTextColor(col.r,col.g,col.b) else f.name:SetTextColor(1,1,1) end
        f.name:SetText(R.ClassIcon(d.c.class)..(R.Marker and R.Marker(d.c) or "")..(d.c.name or d.c.unit))
        for j,l in ipairs(f.spells) do
            local k=W.caster.order[j]
            local r=d.spells[k]
            l:SetFont(face,math.min(size,13),"")
            if r then
                local mark=({"|cffff7766!","|cffffba52~","|cffff9364?","|cff75dd87+","-"})[r.rank]
                l:SetText(R.SpellArt(r.b,math.min(16,size))..mark.."|r")
            else l:SetText(k and "·" or "") end
        end
        f.status:SetText(d.ok.."/"..#d.rows)
        if col then f.bar:SetColorTexture(col.r,col.g,col.b,.36) else f.bar:SetColorTexture(.15,.65,.28,.28) end
        f.bar:SetSize(math.max(.01,445*d.ok/#d.rows),step-1)
        f.bar:SetShown(d.ok>0)
        if d.needs>0 then idle=false end
        f:Show()
    end
    for i=#list+1,#matrix.pool do matrix.pool[i]:Hide() end
    fade(board,c.adaptive and R.Context and R.Context()=="Dim" and .35 or c.fade and idle and not R.moving and .35 or (tonumber(c.boardAlpha) or 100)/100)
end
local colors={"Gold","Silver","Blue","Green","Orange","Red","Violet"}
R.SuitePage("visual","Display styles",2.3,656,function(f,text,b,cycle)
    local function refresh()
        R.AppearanceChanged()
        R.RefreshHUD()
    end
    local function opt(i,label,key,values,default)
        cycle(18+i%2*290,58+math.floor(i/2)*39,280,label,cfg,key,values or {false,true},default or false,refresh)
    end
    opt(0,"Theme","skin",{"Gold","Classic","Black","Midnight","Class","Minimal","Shadow","Frost","Custom"},"Black")
    opt(1,"Accent","accent",{"Auto","Gold","Silver","Blue","Green","Orange","Red","Violet"},"Auto")
    opt(2,"Background (%)","background",{40,55,70,85,100},100)
    opt(3,"Hide borders","noBorder")
    if not W then return end
    opt(4,"Spell strips","separate")
    opt(5,"Icon shape","shape",{"Square","Rounded","Borderless"},"Square")
    opt(6,"Missing","needColor",colors,"Blue")
    opt(7,"Expiring","refreshColor",colors,"Orange")
    opt(8,"Active","okColor",colors,"Green")
    opt(9,"Expiry sound","expireTone")
    opt(10,"Monitor grid","matrix")
    opt(11,"Compact raid grid","compactRaid")
    opt(12,"Grid font","monitorFont",{11,12,13,14,15,16},13)
    cycle(308,292,280,"Refresh warning (%)",function() return W.db.refresh end,"percent",{10,20,30,40,50,60,70,80,90},20,refresh)
    b(18,345,280,"Reminder size and spacing",function() R.OpenOptionsWindow("reminders") end)
    b(308,345,280,"Monitor and sorting",function() R.OpenOptionsWindow("displays") end)
    text(18,406,564,"Spell strips split Self and Group into movable rows. Each icon shows one spell, its player count and the shortest readable timer. Turn off Only when actionable to see active buffs.")
    text(18,490,564,"Enable the group monitor under Live displays. Grid marks show missing (!), expiring (~), blocked (?) and covered (+). Hover for details.")
    text(18,560,564,"The refresh warning follows Priority. Expiry sound requires a previously observed timer and a readable missing buff.")
end)
