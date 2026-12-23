local _,R=...
local N=R.WellMet
local W=N.WM
local board,nextBox,timer,offset,alerted,lastAlert=nil,nil,nil,0,false,-30
local function safe(v) if not issecretvalue(v) then return v end end
local function icon(buff)
    local id=buff and N.SpellIcon(buff)
    return id and ("|T"..id..":16:16|t ") or ""
end
local function name(c)
    local color=c.class and RAID_CLASS_COLORS[c.class]
    local text=c.name or c.unit
    if color and R.Config().classNames~=false then text=("|cff%02x%02x%02x%s|r"):format(color.r*255,color.g*255,color.b*255,text) end
    return (R.Marker and R.Marker(c) or R.Owed(c.guid) and "|cffffd16a+ |r" or "")..text
end
local function timeLeft(c,b)
    if not b then return end
    local a=N.AuraTimes(c.unit,b)
    if a and type(a.left)=="number" then return math.max(0,a.left) end
end
local function rowsFor(cands,skipped,rejected,eligible,cfg)
    local rows,seen={},{}
    local function add(c,b,rank,state,left)
        if c.tier==2 then return end
        seen[c]=true
        if not R.FilterRows and cfg.attention and rank>=4 then return end
        rows[#rows+1]={c=c,b=b,rank=rank,state=state,left=left,seq=#rows+1}
    end
    for _,v in ipairs(eligible) do
        if v.cand.tier~=2 then
            add(v.cand,v.buff,v.refresh and 2 or 1,v.refresh and R.L("Expiring") or R.L("Missing"),v.refresh and timeLeft(v.cand,v.buff))
        end
    end
    for _,v in ipairs(skipped) do
        local c,b,why=v.cand,v.buff,v.reason
        if c.tier~=2 then
            if why:find("^already has") or why=="no learned blessing choice is missing" then
                add(c,b,4,R.L("Covered"),timeLeft(c,b))
            elseif why=="excluded for this group" or why:find("asked for no buff",1,true) or b or why:find("unreadable") or why:find("not readable") then
                local reason=why:gsub("^"..(b and b.name:gsub("(%W)","%%%1") or "").." ","")
                add(c,b,3,reason)
                if why=="excluded for this group" or why:find("asked for no buff",1,true) then rows[#rows].excluded=true end
            end
        end
    end
    for _,c in ipairs(cands) do if not seen[c] then add(c,nil,5,R.L("Unassigned")) end end
    for _,v in ipairs(rejected) do
        local u=v.unit
        if u=="player" or u:match("^raid%d+$") or u:match("^party%d+$") then
            add({unit=u,name=safe(UnitName(u)) or u,order=tonumber(u:match("%d+")) or 0},nil,3,v.reason)
        end
    end
    local byGroup=cfg.sort=="Subgroup" or cfg.autoGrid and IsInRaid()
    if byGroup and R.Subgroup then for _,v in ipairs(rows) do v.subgroup=R.Subgroup(v.c) end end
    table.sort(rows,function(a,b)
        local function value(r)
            if byGroup then return r.subgroup or 99 end
            if cfg.sort=="Class" then return r.c.class or "~" end
            if cfg.sort=="Subgroup" then return r.subgroup or 99 end
            if cfg.sort=="Roster" then return r.c.order or 0 end
            if cfg.sort=="Time" then return r.left or (r.rank==1 and 0 or math.huge) end
            return r.rank
        end
        local x,y=value(a),value(b)
        if x==y then return a.seq<b.seq end
        return x<y
    end)
    return rows
end
R.MonitorRows=rowsFor
local function recommendation(best,skipped,rejected)
    if UnitOnTaxi("player") or IsFlying() then return R.L("Flying") end
    if IsMounted() and not W.db.allowMounted then return R.L("Dismount first") end
    if not best then
        for _,v in ipairs(skipped) do
            if v.reason:find("stronger") or v.reason=="no reagents" then return name(v.cand).."  ·  "..v.reason end
        end
        for _,v in ipairs(skipped) do
            if v.reason:find("range") or v.reason:find("stronger") or v.reason:find("radius") or v.reason:find("unavailable") or v.reason:find("recently") then
                return name(v.cand).."  ·  "..v.reason
            end
        end
        for _,v in ipairs(rejected) do if v.unit:match("^party") or v.unit:match("^raid") or v.unit=="player" then return v.unit.."  ·  "..v.reason end end
        return R.L("No eligible target")
    end
    local c,b=best.cand,best.buff
    local cd=N.CooldownLeft(b)
    local usable,power=C_Spell.IsSpellUsable(b.id or b.name)
    local why=safe(power) and R.L("Low resources") or cd and cd>.4 and ("%.1fs"):format(cd)
        or safe(usable)==false and R.L("Unavailable") or best.refresh and R.L("Expiring") or R.L("Missing")
    local level=safe(UnitLevel(c.unit))
    local class=c.class and LOCALIZED_CLASS_NAMES_MALE[c.class] or ""
    return icon(b)..b.name.."   ·   "..why,name(c).."   "..(level and level>0 and level or "").." "..class
        ..(best.back and "  ·  "..R.L("Buff back") or best.favorite and "  ·  "..R.L("Favorite") or "")
end
R.Recommendation=recommendation
local function label(f,x,y,width)
    local l=f:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    l:SetPoint("TOPLEFT",x,-y)
    l:SetWidth(width)
    l:SetJustifyH("LEFT")
    l:SetWordWrap(false)
    return l
end
local function panel(key,w,h)
    local f=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
    R.Theme.paint(f,"panel")
    f:SetSize(w,h)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f.title=label(f,12,10,w-32)
    R.StyleOptionsText(f.title,true)
    f:SetScript("OnDragStart",function(self)
        if R.moving or not R.Config().lockPanels and IsShiftKeyDown() then self.moving=true self:StartMoving() end
    end)
    f:SetScript("OnDragStop",function(self)
        if not self.moving then return end
        self:StopMovingOrSizing()
        self.moving=false
        if R.SaveAnchor then R.SaveAnchor(self,key) return end
        local x,y=self:GetCenter()
        local a,b=UIParent:GetCenter()
        R.Config()[key]={x=math.floor(x-a+.5),y=math.floor(y-b+.5)}
    end)
    if R.Anchor then R.Anchor(f,key) end
    f:Hide()
    return f
end
local function place(f,pos,x,y)
    if not f.moving then
        f:ClearAllPoints()
        f:SetPoint("CENTER",UIParent,"CENTER",pos and pos.x or x,pos and pos.y or y)
    end
    f:EnableMouse(R.moving or not R.Config().through)
    f:Show()
end
function R.PlayAlert()
    local tone=R.Config().tone
    if tone=="Buff" or tone=="Thunder" then
        PlaySoundFile("Interface\\AddOns\\BAFO\\Modules\\TFTB\\Includes\\Sounds\\"..tone..".ogg","SFX")
    end
end
local function alert(active)
    if active and not R.Config().quietGroup and not alerted and GetTime()-lastAlert>=12 and not R.Quiet() and not (R.Silent and R.Silent()) then
        R.PlayAlert()
        lastAlert=GetTime()
    end
    alerted=active
end
function R.StyleStrip(f,model,preview)
    local cfg=R.Config()
    local active=false
    for _,m in ipairs(model) do if m.count>0 then active=true end end
    f:EnableMouse(R.moving or not cfg.through)
    local alpha=R.moving and 1 or (W.db.strip.opacity or 100)/100
    if not R.moving and not preview and cfg.fade and not active then alpha=.28 end
    if cfg.adaptive and R.Context and not preview and not R.moving then
        local state=R.Context()
        if state=="Hidden" or state=="Reduced" and not active then f:Hide() end
        if state=="Dim" then alpha=.35 end
    end
    if R.Fade then R.Fade(f,alpha) else f:SetAlpha(alpha) end
    if not R.moving and not preview then
        if W.db.strip.enabled and not InCombatLockdown() then alert(active) end
    end
end
local idle=false
local function update()
    if not board then return end
    if R.HideFloat and (not R.Config().floating or InCombatLockdown() or R.SafeMode() or not N.AurasReadable()) then R.HideFloat() end
    if InCombatLockdown() or R.SafeMode and R.SafeMode() then board:Hide() nextBox:Hide() return end
    local cfg=R.Config()
    local monitor=R.moving or cfg.monitor and IsInGroup() and not cfg.collapsed
    local predict=R.moving or cfg.nextBuff
    if not W.caster then board:Hide() nextBox:Hide() return end
    if not monitor then board:Hide() end
    if not predict then nextBox:Hide() end
    if not cfg.floating and not monitor and not predict and (W.db.strip.enabled or not cfg.tone or cfg.tone=="Off") then return end
    if not timer then
        timer=true
        local delay=idle and (cfg.lightweight and 6 or 3) or cfg.lightweight and 3 or 1.5
        C_Timer.After(R.Delay and R.Delay("HUD",delay) or delay,function() timer=nil R.UpdateDisplays() end)
    end
    local context=cfg.adaptive and R.Context and R.Context()
    if context=="Hidden" then if R.HideFloat then R.HideFloat() end board:Hide() nextBox:Hide() return end
    if not N.AurasReadable() then board:Hide() nextBox:Hide() return end
    local best,skipped,cands,rejected,_,eligible,reason=N.Predict(GetTime(),not predict and not cfg.floating)
    if not W.db.strip.enabled and not R.moving then alert(best~=nil) end
    local rows=(monitor or R.DrawQueue) and rowsFor(cands,skipped,rejected,eligible,cfg)
    idle=not best and not reason and not R.moving
    local brief
    if R.Brief and (predict or cfg.floating) then
        brief=R.Brief(best,eligible,rows,reason,skipped,rejected)
        if cfg.floating then R.ShowFloat(brief) end
    end
    if context=="Reduced" and not best then board:Hide() nextBox:Hide() return end
    if predict then
        place(nextBox,cfg.nextPos,0,145)
        nextBox.title:SetText(R.L("Next Buff").."     "..(GetBindingKey(N.CLICK_ACTION) or R.L("Unbound")))
        local spell,who=recommendation(best,skipped,rejected)
        nextBox.line:SetText(reason or spell)
        nextBox.who:SetText(who or "")
        if R.DrawQueue then R.DrawQueue(nextBox,best,eligible,reason,rows,brief) end
        if R.PaintLive then R.PaintLive(nextBox) end
        local skin=R.SkinDisplay and R.SkinDisplay(nextBox,"Next Buff")
        if skin then
            R.StyleText(nextBox.line,skin) R.StyleText(nextBox.who,skin)
            for _,v in ipairs(nextBox.detail) do R.StyleText(v,skin) end
        end
        local opacity=context=="Dim" and .35 or cfg.fade and not best and not R.moving and .35 or 1
        if R.Fade then R.Fade(nextBox,opacity) else nextBox:SetAlpha(opacity) end
    end
    if monitor then
        if R.FilterRows then rows=R.FilterRows(rows,cfg,board) end
        board:SetScale((tonumber(cfg.boardScale) or 100)/100)
        if R.Matrix then
            if cfg.autoGrid and IsInRaid() or not cfg.autoGrid and cfg.matrix then
                place(board,cfg.monitorPos,350,0)
                board:EnableMouseWheel(false)
                board.collapse:SetShown(not cfg.through and not R.moving)
                for _,h in pairs(board.hits) do h:Hide() end
                R.Matrix(board,rows,cfg)
                return
            elseif board.matrix then board.matrix:Hide() end
            R.PaintLive(board)
        end
        local skin=R.SkinDisplay and R.SkinDisplay(board,"Monitor")
        offset=math.min(offset,math.max(0,#rows-10))
        local count=math.min(10,#rows-offset)
        board:SetHeight(48+math.max(1,count)*23)
        place(board,cfg.monitorPos,350,0)
        board.collapse:SetShown(not cfg.through and not R.moving)
        board:EnableMouseWheel(not cfg.through or R.moving)
        board.title:SetText(board.summary or R.L("Group buffs").."   ·   "..(#rows>0 and ((offset+1).."-"..(offset+count).."/"..#rows) or "0").."     + "..R.L("Buff back"))
        local opacity=context=="Dim" and .35 or cfg.fade and not best and not R.moving and .35 or (tonumber(cfg.boardAlpha) or 100)/100
        if R.Fade then R.Fade(board,opacity) else board:SetAlpha(opacity) end
        for i,col in ipairs(board.lines) do
            if skin then for _,v in ipairs(col) do R.StyleText(v,skin) end end
            local row=rows[offset+i]
            if R.BindRow then board.hits[i]=R.BindRow(board,board.hits[i],row and row.c,{row},31+(i-1)*23) end
            col[1]:SetText(row and ((R.ClassIcon and R.ClassIcon(row.c.class) or "")..name(row.c)) or i==1 and R.L("No entries") or "")
            col[2]:SetText(row and row.b and icon(row.b)..row.b.name or "")
            col[3]:SetText(row and (({"|cff71d6ff","|cffffba52","|cffff9060","|cff79db83","|cffaaaaaa"})[row.rank]..
                (row.left and (row.rank==2 and "! " or "")..R.Clock(row.left) or row.state).."|r") or "")
        end
    end
end
function R.UpdateDisplays()
    if R.panelError then return end
    local started=R.Budget and debugprofilestop and debugprofilestop()
    local ok,err=pcall(update)
    if started then R.Budget("HUD",math.max(0,debugprofilestop()-started)) end
    if not ok then
        R.panelError=tostring(err)
        if R.LogError then R.LogError("Monitor",err) end
        if board then board:Hide() nextBox:Hide() end
        if R.HideFloat then R.HideFloat() end
        print("BAFO display paused",R.panelError)
    end
end
function R.InitDisplays()
    if not W then return end
    board=panel("monitorPos",476,120)
    board.demo=false board.summary=false
    board.cover=board:CreateTexture(nil,"ARTWORK")
    board.cover:SetPoint("TOPLEFT",12,-28) board.cover:SetHeight(2) board.cover:SetColorTexture(.32,.83,.48,.85)
    board.lines={} board.hits={}
    for i=1,10 do
        local y=34+(i-1)*23
        board.lines[i]={label(board,12,y,124),label(board,140,y,178),label(board,322,y,144)}
    end
    board:SetScript("OnMouseWheel",function(_,delta) offset=math.max(0,offset-delta*4) R.UpdateDisplays() end)
    local collapse=CreateFrame("Button",nil,board,"UIPanelButtonTemplate")
    collapse:SetSize(25,21)
    collapse:SetPoint("TOPRIGHT",-7,-5)
    collapse:SetText("-")
    collapse:SetScript("OnClick",function()
        local cfg=R.Config()
        cfg.collapsed=true
        W.db.strip.enabled=true
        W:ApplyStrip()
        R.UpdateDisplays()
    end)
    board.collapse=collapse
    nextBox=panel("nextPos",350,84)
    nextBox.detail={}
    nextBox.line=label(nextBox,12,33,326)
    nextBox.who=label(nextBox,12,56,326)
    R.UpdateDisplays()
end
function R.RefreshHUD()
    if R.RefreshTracker then R.RefreshTracker() end
    if R.ClearBrief then R.ClearBrief() end
    R.panelError=nil
    if W and W.strip then W:ApplyStrip() end
    if board then board.collapse:SetShown(not R.Config().through and not R.moving) end
    R.UpdateDisplays()
end
function R.Position()
    if InCombatLockdown() then return end
    if not R.moving and R.SaveLayout7 then R.SaveLayout7() end
    R.moving=not R.moving
    if R.moving and BAFOOptionsWindow then BAFOOptionsWindow:Hide() end
    R.RefreshHUD()
end
