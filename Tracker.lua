local _,R=...
local N,cfg=R.WellMet,R.Config
local function plain(v) if not issecretvalue(v) then return v end end
R.PlainValue=plain
local function map(t,k)
    if type(t[k])~="table" then t[k]={} end
    return t[k]
end
R.Map=map
local function book()
    if R.Kit then local kit,name=R.Kit() if name then return kit.effects,name end end
    local p=cfg()
    local mode=p.reminderSet or "Default"
    if p.autoSet then mode=R.Place() end
    return map(map(p,"reminderBooks"),mode),mode
end
R.ReminderBook=book
local base={
    {"Food","Well Fed",134062},{"Flask","Flask of Supreme Power",134821},{"Elixir","Elixir of the Mongoose",134812},
    {"World","Rallying Cry of the Dragonslayer",134153},{"World","Spirit of Zandalar",132107},{"Weapon","Main hand enhancement",135274},{"Weapon","Off hand enhancement",132303}
}
local catalog,customSource,catalogUntil
local presets={
    ROGUE={"Main hand enhancement","Off hand enhancement","Slice and Dice"},
    WARRIOR={"Battle Shout","Commanding Shout","Battle Stance","Defensive Stance","Berserker Stance","Main hand enhancement","Off hand enhancement"},
    HUNTER={"Aspect of the Hawk","Aspect of the Monkey","Aspect of the Cheetah","Aspect of the Wild","Mend Pet","Bestial Wrath"},
    WARLOCK={"Demon Armor","Demon Skin","Fel Armor","Soulstone Resurrection","Blood Pact","Fel Intelligence"},
    SHAMAN={"Main hand enhancement","Off hand enhancement","Lightning Shield","Water Shield","Earth Shield"},
    MAGE={"Ice Armor","Mage Armor","Frost Armor","Arcane Intellect","Ice Barrier","Mana Shield"},
    PRIEST={"Power Word: Fortitude","Divine Spirit","Inner Fire","Power Word: Shield"},
    DRUID={"Mark of the Wild","Thorns","Bear Form","Dire Bear Form","Cat Form","Travel Form","Moonkin Form"},
    PALADIN={"Blessing of Might","Blessing of Kings","Blessing of Wisdom","Devotion Aura","Retribution Aura","Seal of Righteousness","Seal of Command"}
}
local function suggestions()
    return presets[select(2,UnitClass("player"))] or {}
end
local function pet(name) return name=="Mend Pet" or name=="Bestial Wrath" end
R.ClassSuggestions=suggestions
local function activeMenu()
    local list,seen={},{}
    if InCombatLockdown() or R.SafeMode() or C_Secrets.ShouldAurasBeSecret() or not C_UnitAuras.GetAuraDataByIndex then return list end
    for i=1,128 do
        local a=C_UnitAuras.GetAuraDataByIndex("player",i,"HELPFUL")
        if issecretvalue(a) or not a or issecrettable(a) then break end
        local name=plain(a.name)
        if name and not seen[name] and not name:find("[|%c]") then
            seen[name]=true
            list[#list+1]={name=name,icon=plain(a.icon)}
        end
    end
    return list
end
R.ActiveList=activeMenu
local function watch(v)
    if InCombatLockdown() or R.SafeMode() then return end
    local set=book()
    local known=false
    for _,b in ipairs(R.Catalog()) do if v.name==b.name then known=true break end end
    if not known then map(R.Kit(),"customAuras")[v.name]={icon=v.icon} catalog=nil end
    R.EnableEffect(v,true)
    cfg().personal=true
    R.RefreshTracker()
end
function R.ToggleTracked(v)
    if InCombatLockdown() or R.SafeMode() then return end
    local p=map(book(),v.name)
    if p.enabled then p.enabled=false R.RefreshTracker() else watch(v) end
end
function R.PersonalHome(f,text,b,y)
    local list,offset={},0
    text(18,y,560,function()
        local seen={}
        list={}
        local set=book()
        local byName={}
        for _,v in ipairs(R.Catalog()) do byName[v.name]=v end
        local function add(name)
            if seen[name] or not byName[name] then return end
            seen[name]=true
            local v=byName[name]
            local status,left,duration,who=R.ReadAura("player",v)
            local on=type(set[name])=="table" and set[name].enabled
            local color=status=="Active" and R.WarnAt(set[name] or {},left,duration,v.weapon) and "|cffffd16a" or status=="Active" and "|cff83e6ad" or status=="Missing" and "|cffff9966" or "|cffcccccc"
            list[#list+1]={v=v,label=(on and "[+] " or "[ ] ")..name,state=color..(left and R.Countdown(left) or status).."|r"..(who and "   "..who or "")}
        end
        for _,name in ipairs(suggestions()) do if byName[name] and R.Learned(byName[name]) then add(name) end end
        for _,v in ipairs(R.Catalog()) do if type(set[v.name])=="table" and set[v.name].enabled then add(v.name) end end
        if offset>=#list then offset=0 end
        return "Class & personal buffs     "..math.floor(offset/5+1).." / "..math.max(1,math.ceil(#list/5)).."     Click to toggle tracking"
    end,"GameFontNormal")
    for i=1,5 do
        local row
        row=b(18,y+29+(i-1)*35,290,function()
            local r=list[offset+i]
            row:SetShown(r~=nil)
            return r and r.label or ""
        end,function() local r=list[offset+i] if r then R.ToggleTracked(r.v) end end)
        text(321,y+36+(i-1)*35,262,function() local r=list[offset+i] return r and r.state or "" end):SetWordWrap(false)
    end
    b(18,y+208,98,"Previous",function() offset=math.max(0,offset-5) end)
    b(123,y+208,98,"Next",function() if offset+5<#list then offset=offset+5 end end)
    b(229,y+208,175,"Buff Tracker",function() R.OpenOptionsWindow("tracker") end)
    b(412,y+208,170,"Readiness",function() R.OpenOptionsWindow("center") end)
end
function R.ClassHome(f,text,b,cycle)
    local portrait=f:CreateTexture(nil,"ARTWORK")
    portrait:SetSize(49,49) portrait:SetPoint("TOPLEFT",18,-48) SetPortraitTexture(portrait,"player")
    text(80,53,500,function()
        return (plain(UnitName("player")) or "Player").."    "..(plain(UnitClass("player")) or "").."    "..(plain(UnitLevel("player")) or "")
    end,"GameFontNormal")
    text(80,77,500,function() return R.TFTB.db:GetCurrentProfile().."    "..R.MuteText() end)
    R.PersonalHome(f,text,b,116)
    text(18,371,565,"Class suggestions include abilities you may learn later. Unreadable effects show as Unknown. Group casting requires a supported buff class.")
    for i,v in ipairs({{"History","history"},{"Practice","practice"},{"Social","social"},{"Diagnostics","modules"}}) do
        b(18+144*(i-1),435,137,v[1],function() R.OpenOptionsWindow(v[2]) end)
    end
    cycle(18,482,274,"Show personal buffs",cfg,"personal",{false,true},false,R.RefreshTracker)
    cycle(303,482,280,"Record buff history",cfg,"history",{false,true},false)
    text(18,536,560,"Recent providers","GameFontNormal")
    for i=1,4 do
        text(18,540+i*30,560,function()
            local r=R.history[i]
            return r and r.clock.."   "..r.name.."   "..r.spell or i==1 and "No buffs recorded this session." or ""
        end)
    end
end
function R.Catalog()
    local src=map(R.Kit(),"customAuras")
    if catalog and customSource==src and GetTime()<catalogUntil then return catalog end
    local list,seen={},{}
    local function add(v)
        if type(v.name)=="string" and v.name~="" and not v.name:find("[|%c]") and not seen[v.name] then
            if type(v.icon)~="string" and type(v.icon)~="number" or v.icon==0 or v.icon=="" then v.icon=134400 v.placeholder=true end
            list[#list+1]=v seen[v.name]=true
        end
    end
    for _,class in ipairs({"PRIEST","DRUID","MAGE","PALADIN","SHAMAN"}) do
        local def=N.CasterData[class]
        for _,k in ipairs(def.all) do
            local b=def.buffs[k]
            if not b.greater and not b.imbueIDs then add({name=b.name,icon=b.icon,alt=b.alt,category=class,id=b.spellID,owner=b.selfOnly and class or nil,classes=b.defaultClasses}) end
        end
    end
    for _,v in ipairs(base) do add({name=v[2],category=v[1],icon=v[3],weapon=v[1]=="Weapon",off=v[2]=="Off hand enhancement"}) end
    for _,name in ipairs(suggestions()) do
        local info=C_Spell.GetSpellInfo(name)
        add({name=name,icon=info and info.iconID or 134400,category="My class",pet=pet(name),owner=select(2,UnitClass("player"))})
    end
    for k,v in pairs(map(R.Kit(),"customAuras")) do
        if type(k)=="string" and type(v)=="table" then add({name=k,icon=v.icon,id=type(v.id)=="number" and v.id>0 and v.id<100000000 and v.id%1==0 and v.id or nil,category="Custom"}) end
    end
    catalog,customSource,catalogUntil=list,src,GetTime()+15
    return list
end
local function read(unit,b)
    if b.pet then
        if unit~="player" or not UnitExists or not plain(UnitExists("pet")) then return "Unknown",nil,nil,nil,"No pet" end
        unit="pet"
    end
    if unit~="player" and ((unit~="pet" and not plain(UnitIsConnected(unit))) or plain(UnitIsDeadOrGhost(unit))~=false or not plain(UnitIsVisible(unit))) then return "Unknown" end
    if b.weapon then
        if unit~="player" then return "Unknown",nil,nil,nil,"Personal only" end
        local w=R.Weapon(b.off)
        return w.state,w.left,nil,nil,w.reason,w
    end
    for i=0,b.alt and #b.alt or 0 do
        local a=C_UnitAuras.GetAuraDataBySpellName(unit,i==0 and b.name or b.alt[i],"HELPFUL")
        if issecretvalue(a) then return "Unknown" end
        if a then
            if issecrettable(a) then return "Unknown" end
            local endTime,duration,source=plain(a.expirationTime),plain(a.duration),plain(a.sourceUnit)
            return "Active",endTime and endTime>0 and math.max(0,endTime-GetTime()) or nil,duration,source and plain(UnitName(source)),nil,nil,plain(a.applications),endTime==0 and duration==0
        end
    end
    return "Missing"
end
local cache,stamp={},nil
local reads,hits=0,0
function R.ResetAuraCache() wipe(cache) stamp=GetTime() end
function R.AuraStats() return ("Aura reads   %d     Reused   %d"):format(reads,hits) end
function R.ReadAura(unit,b)
    if InCombatLockdown() or R.SafeMode() or C_Secrets.ShouldAurasBeSecret() then R.restricted8=(R.restricted8 or 0)+1 return "Unknown",nil,nil,nil,"Restricted" end
    if stamp~=GetTime() then R.ResetAuraCache() end
    local group=map(cache,unit)
    local cacheKey=b.weapon and (b.off and "off" or "main") or b
    if group[cacheKey] then hits=hits+1 return unpack(group[cacheKey],1,8) end
    local result={read(unit,b)}
    reads=reads+1
    group[cacheKey]=result
    return unpack(result,1,8)
end
local invalidate=CreateFrame("Frame")
for _,event in ipairs({"UNIT_AURA","UNIT_INVENTORY_CHANGED","PLAYER_EQUIPMENT_CHANGED","SPELLS_CHANGED","UNIT_PET","GROUP_ROSTER_UPDATE","PLAYER_REGEN_DISABLED","PLAYER_ENTERING_WORLD"}) do invalidate:RegisterEvent(event) end
local swaps={}
function R.Swapping(slot) return (swaps[slot] or 0)>GetTime() end
local queued
invalidate:SetScript("OnEvent",function(_,event,unit)
    if event=="UNIT_AURA" or event=="UNIT_INVENTORY_CHANGED" then
        if issecretvalue(unit) then stamp=nil return end
        if unit~="player" and unit~="pet" then cache[unit]=nil return end
    end
    stamp=nil
    if event=="SPELLS_CHANGED" then catalog=nil end
    if event=="PLAYER_EQUIPMENT_CHANGED" then
        R.ClearReady()
        if not issecretvalue(unit) and (unit==16 or unit==17) then
            local untilTime=GetTime()+.45 swaps[unit]=untilTime
            C_Timer.After(.5,function() if swaps[unit]==untilTime then swaps[unit]=nil R.ResetAuraCache() R.RefreshTracker() end end)
        end
    end
    if event~="UNIT_AURA" and event~="UNIT_INVENTORY_CHANGED" and event~="PLAYER_EQUIPMENT_CHANGED" and event~="UNIT_PET" then return end
    if queued or InCombatLockdown() or not cfg().personal or not R.AnyTracked() then return end
    queued=true
    C_Timer.After(cfg().lightweight and .6 or .2,function() queued=false R.RefreshTracker() end)
end)
function R.Context()
    if InCombatLockdown() or R.SafeMode() or plain(UnitIsDeadOrGhost("player"))~=false then return "Hidden" end
    if not cfg().adaptive then return "Normal" end
    if plain(UnitOnTaxi("player")) or plain(IsFlying()) then return "Hidden" end
    if plain(IsMounted()) then return "Dim" end
    if plain(IsResting()) and cfg().quietTown then return "Reduced" end
    return "Normal"
end
function R.Silent()
    return R.Quiet11() or R.Quiet() or R.mutedUntil>GetTime() or cfg().adaptive and (plain(UnitIsAFK("player")) or R.Context()~="Normal")
end
local function alert(sound,message)
    if sound=="Chat" then print("|cffffd16aBAFO|r  "..message)
    elseif sound=="Speech" then
        local voices=C_VoiceChat and C_VoiceChat.GetTtsVoices and C_VoiceChat.GetTtsVoices()
        if voices and voices[1] and TextToSpeech_Speak then TextToSpeech_Speak(message,voices[1]) else print("BAFO",message) end
    elseif sound=="Buff" or sound=="Thunder" then
        PlaySoundFile("Interface\\AddOns\\BAFO\\Modules\\TFTB\\Includes\\Sounds\\"..sound..".ogg","SFX")
    end
end
local normalUnits={"Minutes","Seconds","Percent"}
local timedUnits={"Minutes","Seconds"}
local legacyUnits={"Percent","Minutes","Seconds",Percent="1 min fallback"}
function R.WarningUnits(weapon,p)
    if not weapon then return normalUnits end
    return p and p.unit=="Percent" and legacyUnits or timedUnits
end
function R.WarnAt(p,left,duration,weapon)
    if not left then return false end
    local limit=tonumber(p.threshold) or 5
    if weapon and p.unit=="Percent" and not (duration and duration>0) then return left<=60 end
    if p.unit=="Percent" then return duration and duration>0 and left*100<=duration*limit or false end
    return left<=limit*(p.unit=="Seconds" and 1 or 60)
end
R.PlayPersonal=alert
local handKeys={mainHandPos="Main hand",offHandPos="Off hand"}
local dragName
local function startDrag(f)
    if InCombatLockdown() or R.Panel11(f.positionKey).locked or f.dragging then return end
    f.dragOwner=cfg() f.dragging=true f:StartMoving()
end
local function finishDrag(f,cancel)
    if not f.dragging then return end
    f:StopMovingOrSizing() f.dragging=false
    local owner=f.dragOwner f.dragOwner=nil
    if not cancel and owner==cfg() and not InCombatLockdown() and not R.Panel11(f.positionKey).locked then
        R.SaveAnchor(f,f.positionKey)
    end
end
local function makeRow(f)
    local h=CreateFrame("Frame",nil,f)
    h.icon=h:CreateTexture(nil,"ARTWORK") h.icon:SetPoint("LEFT")
    h.rim=h:CreateTexture(nil,"BACKGROUND")
    h.rim:SetPoint("TOPLEFT",h.icon,-1,1) h.rim:SetPoint("BOTTOMRIGHT",h.icon,1,-1)
    h.badge=h:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    h.badge:SetPoint("BOTTOM",h.icon,0,1) h.badge:SetShadowOffset(1,-1)
    h.bar=CreateFrame("StatusBar",nil,h)
    h.bar:SetPoint("BOTTOMLEFT",h.icon,"BOTTOMRIGHT",5,0) h.bar:SetPoint("BOTTOMRIGHT") h.bar:SetHeight(3)
    h.bar:SetMinMaxValues(0,1)
    h.pulse=h.icon:CreateAnimationGroup()
    local a=h.pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(1) a:SetToAlpha(.32) a:SetDuration(.75) h.pulse:SetLooping("BOUNCE")
    h.cd=CreateFrame("Cooldown",nil,h,"CooldownFrameTemplate") h.cd:SetAllPoints(h.icon) h.cd:SetHideCountdownNumbers(true)
    h.label=h:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    h.label:SetPoint("LEFT",h.icon,"RIGHT",5,2) h.label:SetJustifyH("LEFT") h.label:SetWordWrap(false)
    h.time=h:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall") h.time:SetPoint("RIGHT",-1,2)
    h:EnableMouseMotion(true)
    h:EnableMouse(true) h:RegisterForDrag("LeftButton")
    local dragging
    h:SetScript("OnMouseDown",function() dragging=false end)
    h:SetScript("OnMouseUp",function(_,button)
        if cfg().effectClicks~=false and not dragging and not dragName and h.data and not f.dragging and not R.moving then R.EffectClick(h.data,button) end
    end)
    h:SetScript("OnDragStart",function()
        if InCombatLockdown() then return end
        dragging=true
        if R.Panel11(f.positionKey).locked then return end
        if handKeys[f.positionKey] or R.moving or IsShiftKeyDown() then startDrag(f)
        else dragName=h.name end
    end)
    h:SetScript("OnDragStop",function()
        finishDrag(f)
        local name=dragName dragName=nil
        if name and f.positionKey then
            for _,row in ipairs(f.rows) do if row:IsShown() and row:IsMouseOver() then R.MoveEffect(name,row.name) break end end
        end
    end)
    h:SetScript("OnEnter",function()
        GameTooltip:SetOwner(h,"ANCHOR_RIGHT")
        GameTooltip:SetText(h.name) GameTooltip:AddLine(h.status,1,.8,.4)
        if h.data and not R.moving then
            GameTooltip:AddLine(R.AlertReason(h.data,book()[h.name] or {}),1,.85,.5,true)
            if h.data.v.weapon then
                GameTooltip:AddLine(handKeys[f.positionKey] and (R.Panel11(f.positionKey).locked and "Position locked in /bafo hudstyle" or "Drag to move this hand") or "Shift-drag panel or /bafo hands to separate",1,.85,.5,true)
            end
            GameTooltip:AddLine("Right-click for reminder options")
        end
        GameTooltip:Show()
    end)
    h:SetScript("OnLeave",function() GameTooltip:Hide() end)
    return h
end
local panels,states,lastBook,ticking={},{},nil,false
local function create(key)
    local f=CreateFrame("Frame",nil,UIParent,"BackdropTemplate")
    f.positionKey=key f.dragging=false
    f.rows={} f.offset=0 f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel",function(self,delta) self.offset=math.max(0,self.offset-delta*3) R.RefreshTracker() end)
    f:SetClampedToScreen(true) f:SetMovable(true) f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    R.Theme.paint(f,"panel")
    f:SetScript("OnDragStart",function()
        if handKeys[key] or IsShiftKeyDown() or R.moving then startDrag(f) end
    end)
    R.Anchor(f,key)
    f:SetScript("OnDragStop",function()
        finishDrag(f)
    end)
    f:SetScript("OnHide",function() dragName=nil finishDrag(f,true) end)
    f:SetScript("OnMouseUp",function(_,button) if button=="RightButton" then R.OpenOptionsWindow("panels") end end)
    f.title=f:CreateFontString(nil,"OVERLAY","GameFontNormal") f.title:SetPoint("TOPLEFT",10,-9)
    return f
end
local observed={}
local function barDuration(x)
    local w=x.w
    if not w or not w.gear or not w.id or not x.left then return x.duration end
    local slot=x.v.off and 2 or 1
    local old=observed[slot]
    if not old or old.gear~=w.gear or old.id~=w.id or x.left>old.left+1 then
        old={gear=w.gear,id=w.id,max=x.left} observed[slot]=old
    end
    old.left=x.left old.max=math.max(old.max,x.left)
    return old.max
end
local function animate(bar,elapsed)
    bar.elapsed10=bar.elapsed10+elapsed
    if bar.elapsed10<.05 then return end
    bar.elapsed10=0
    local left=bar.ends10-GetTime()
    bar:SetValue(math.max(0,math.min(1,left/bar.length10)))
    if left<=0 then bar:SetScript("OnUpdate",nil) end
end
local function render(key,items,context,c,style,mode)
    local options=R.HUDOptions()
    local panel=R.Panel11(key)
    local scale=style.scale*math.max(.65,math.min(1.5,(tonumber(panel.scale) or 100)/100))
    local layout=options.layout
    if layout=="Inherit" then layout=nil end
    local ready=true
    if (options.hide or panel.fade) and not R.moving then
        for _,x in ipairs(items) do if x.state~="Active" then ready=false break end end
        if ready and options.hide then if panels[key] then panels[key]:Hide() end return end
    end
    local hand=handKeys[key]
    local weapon=hand or key=="weaponPos"
    local group=({foodPos="SUPPLIES",receivedPos="RECEIVED",appliedPos="APPLIED"})[key]
    if #items==0 and (not R.moving or hand or key=="weaponPos" and c.separateHands) then if panels[key] then panels[key]:Hide() end return end
    local f=panels[key] or create(key)
    panels[key]=f
    if f.dragging and f.dragOwner~=c then finishDrag(f,true) end
    if f.dragging then return end
    local size,gap=layout=="Compact" and math.min(24,style.size) or style.size,tonumber(options.gap) or style.gap
    if layout=="Micro" then size=24 elseif layout=="Classic" then size=36 end
    local through=c.personalThrough and not R.moving
    f:EnableMouse(not through) f:EnableMouseWheel(not through)
    local compact=layout=="Micro" or layout=="Radial" or layout=="Classic" or (layout or weapon and (c.weaponLayout or c.personalLayout) or c.personalLayout)=="Icons"
    if compact and c.expandIcons and not through and f:IsShown() and f:IsMouseOver() then compact=false end
    local width=compact and size or math.max(260,size+style.font*17)
    local maxCols=math.max(1,math.floor((UIParent:GetWidth()/scale-22)/(width+gap)))
    local flow=(layout=="Compact" or layout=="Progress" or layout=="Minimal") and "Vertical" or layout or weapon and c.weaponFlow or c.personalFlow
    local cols=flow=="Vertical" and 1 or flow=="Grid" and 3 or flow=="Horizontal" and maxCols or (compact or style.horizontal) and 6 or 1
    cols=math.min(maxCols,cols)
    local maxRows=math.max(1,math.floor((UIParent:GetHeight()/scale-60)/(size+gap)))
    if f.offset>=#items or through then f.offset=0 end
    local slots=math.min(#items-f.offset,cols*maxRows)
    local top=(compact or layout=="Compact") and 10 or 32
    local now=GetTime()
    for i=1,slots do
        local x=items[f.offset+i]
        local v,status,left,duration,who,w=x.v,x.state,x.left,x.duration,x.who,x.w
        local h=f.rows[i] or makeRow(f) f.rows[i]=h
        h.data=x h:EnableMouse(not through and (hand or c.effectClicks~=false or R.moving) and true or false)
        h:EnableMouseMotion(not through)
        h:ClearAllPoints() h:SetSize(width,size)
        h:SetPoint("TOPLEFT",10+(i-1)%cols*(width+gap),-top-math.floor((i-1)/cols)*(size+gap))
        local name=w and w.name and (v.off and "OH " or "MH ")..w.name or v.weapon and (v.off and "Off hand" or "Main hand") or v.name
        local amount=w and w.charges or x.stacks and x.stacks>1 and x.stacks
        local showCount=c.showCount~=false
        if w and c.weaponCharges~=nil then showCount=c.weaponCharges end
        local charges=showCount and amount and " x"..amount or ""
        h.name=v.name h.status=(x.reason or status)..(who and "   "..who or "")..(left and "   "..R.Countdown(left) or "")..charges
        h.icon:SetSize(size,size) h.icon:SetTexture(w and w.icon or v.icon or 134400)
        h.label:SetShown(not compact) h.bar:SetShown(not compact) h.time:SetShown(not compact)
        local space=(amount or status=="Mismatch") and 132 or 95
        h.label:SetWidth(math.max(1,width-size-space)) h.label:SetText(name)
        local color=R.Color(status=="Active" and "ok" or (status=="Expiring" or status=="Low charges") and "refresh" or (status=="Missing" or status=="Mismatch") and "blocked" or "unknown")
        local timed=left and (not w or c.weaponTime~=false)
        local prefix=status=="Mismatch" and "Wrong " or status=="Low charges" and "Low " or status=="Expiring" and "! " or ""
        h.time:SetText((timed and prefix..R.Countdown(left) or status)..charges)
        local p=map(book(),v.name)
        if status=="Active" and R.Palette[p.color] then color=R.Palette[p.color] end
        h.time:SetTextColor(unpack(color))
        h.icon:SetDesaturated(status=="Missing" or status=="Unknown" or status=="Mismatch")
        h.icon:SetVertexColor(1,status=="Missing" and .42 or 1,status=="Expiring" and .35 or status=="Missing" and .42 or 1)
        R.Badge11(h,status,left,layout,compact,panel.border,color)
        h.bar:SetHeight(layout=="Progress" and math.max(5,math.floor(size*.22)) or 3)
        h.bar:SetStatusBarColor(unpack(color)) h.bar:SetStatusBarTexture(style.texture)
        local length=barDuration(x)
        local fraction=left and length and length>0 and math.min(1,left/length) or (status=="Active" or status=="Expiring") and 1 or 0
        h.bar:SetValue(fraction)
        if options.smooth and not compact and left and length and length>0 then
            h.bar.ends10=now+left h.bar.length10=length h.bar.elapsed10=0
            h.bar:SetScript("OnUpdate",animate)
        else h.bar:SetScript("OnUpdate",nil) end
        h.cd:Hide()
        if (layout=="Radial" or c.personalSweep) and left and length and length>0 then h.cd:SetCooldown(math.max(0,now+left-length),length) h.cd:Show() end
        R.StyleRow(h,style)
        if tonumber(p.font) then h.time:SetFont(style.face,math.max(10,math.min(20,tonumber(p.font))),style.outline and "OUTLINE" or "") end
        if c.personalGlow and (status=="Mismatch" or status=="Missing" or status=="Expiring" or status=="Low charges") then
            if not h.pulse:IsPlaying() then h.pulse:Play() end
        else h.pulse:Stop() end
        h:Show()
    end
    for i=slots+1,#f.rows do f.rows[i].pulse:Stop() f.rows[i]:Hide() end
    f.title:SetShown(not compact and layout~="Compact" or slots==0)
    f.title:SetText((hand or group or (weapon and "WEAPONS" or "MY BUFFS")).."   "..mode..(#items>slots and "   Scroll" or ""))
    f:SetSize(slots==0 and 245 or 20+math.max(1,math.min(cols,slots))*(width+gap),slots==0 and 42 or top+10+math.ceil(slots/cols)*(size+gap))
    if not f.dragging then
        local pos=type(c[key])=="table" and c[key] or {}
        f:ClearAllPoints() f:SetPoint("CENTER",UIParent,"CENTER",tonumber(pos.x) or (hand and 0 or group and 310 or -340),tonumber(pos.y) or ({foodPos=190,receivedPos=35,appliedPos=-120,weaponPos=100,mainHandPos=-110,offHandPos=-210})[key] or -70)
    end
    R.SkinDisplay(f,"Personal") f:SetScale(scale)
    if options.class and RAID_CLASS_COLORS then
        local class=RAID_CLASS_COLORS[select(2,UnitClass("player"))]
        if class then f:SetBackdropBorderColor(class.r,class.g,class.b,1) end
    end
    f:Show()
    R.Fade(f,R.moving and 1 or panel.fade and ready and .18 or context=="Dim" and .4 or math.max(.1,math.min(1,(tonumber(options.alpha) or tonumber(c.personalAlpha) or 100)/100)))
end
local function hide()
    for _,f in pairs(panels) do f:Hide() end
end
local function draw()
    local c=cfg()
    if InCombatLockdown() then
        local alpha=tonumber(c.pauseAlpha) or 0
        for _,f in pairs(panels) do
            finishDrag(f,true)
            if alpha>0 and f:IsShown() and c.personal and not R.SafeMode() then
                for _,h in ipairs(f.rows) do h.pulse:Stop() h:Hide() end
                f:EnableMouse(false) f:EnableMouseWheel(false)
                f.title:Show() f.title:SetText("BAFO   Paused in combat")
                f:SetSize(265,40) f:SetScript("OnUpdate",nil) f.goal=nil f:SetAlpha(alpha/100)
            else f:Hide() end
        end
        return
    end
    if R.SafeMode() or not (c.personal or R.moving) then lastBook=nil hide() return end
    if not R.moving and not R.AnyTracked() then lastBook=nil hide() return end
    if not ticking then
        ticking=true C_Timer.After(R.Delay("Personal tracker",c.lightweight and 3 or 1),function() ticking=false R.RefreshTracker() end)
    end
    local context=R.Context()
    if context=="Hidden" then hide() return end
    local set,mode=book()
    if lastBook~=set then wipe(states) lastBook=set end
    local personal,weapons,main,off={},{},{},{}
    local groups={Personal=personal,Weapons=weapons,Consumables={},Applied={},Received={}}
    local list=R.PersonalSummary()
    local minimal=R.HUDOptions().layout=="Minimal"
    local present,batch={},{}
    for _,x in ipairs(list) do
        local name,status=x.v.name,x.state
        present[name]=true
        if R.ObserveUptime then R.ObserveUptime(name,status) end
        if x.paused then states[name]=nil else R.CheckStage(x,set[name],states,batch) end
        if R.moving or not (x.paused or R.MutedEffect(x) or x.v.weapon and c.weaponMissing==false and status=="Missing" or c.onlyMissing and status~="Missing" and status~="Mismatch" or c.hidePermanent and x.permanent or (minimal or c.personalMissing or context=="Reduced") and status=="Active") then
            if c.separateHands and x.v.weapon then
                local slot=x.v.off and off or main
                slot[1]=x
            else table.insert(groups[R.EffectGroup(x)],x) end
        end
    end
    R.FlushStages(batch)
    for name in pairs(states) do if not present[name] then states[name]=nil end end
    if R.moving then
        mode="Preview"
        if #personal==0 then personal[1]={v={name="Well Fed",icon=134062},state="Expiring",left=90,duration=600} end
        if c.separateHands then
            main[1]=main[1] or {v={name="Main hand enhancement",weapon=true,icon=135274},state="Active",left=910,duration=1800}
            off[1]=off[1] or {v={name="Off hand enhancement",weapon=true,off=true,icon=132303},state="Active",left=750,duration=1800}
        elseif c.splitWeapons and #weapons==0 then weapons[1]={v={name="Main hand",icon=135274},state="Active",left=910,duration=1800} end
    end
    local style=R.DisplayStyle("Personal")
    render("personalPos",personal,context,c,style,mode)
    render("weaponPos",weapons,context,c,style,mode)
    if c.separateHands or panels.mainHandPos or panels.offHandPos then
        render("mainHandPos",main,context,c,style,mode)
        render("offHandPos",off,context,c,style,mode)
    end
    for k,key in pairs({Consumables="foodPos",Applied="appliedPos",Received="receivedPos"}) do
        if #groups[k]>0 or panels[key] then render(key,groups[k],context,c,style,mode) end
    end
end
function R.RefreshTracker()
    if R.SyncLoadout and not InCombatLockdown() then R.Guard("Active loadout",R.SyncLoadout) end
    if not R.Guard("Personal tracker",draw) then hide() end
end
R.ExtraKeywords.tracker="personal tracker food flask consumable weapon world buffs custom alerts"
R.SuitePage("tracker","Personal Buff Tracker",1.08,941,function(f,text,b,cycle)
    local selected="Well Fed"
    local function item() return map(book(),selected) end
    local function refresh() R.ClearReady() R.RefreshTracker() end
    cycle(18,58,277,"Show personal buffs",cfg,"personal",{false,true},false,refresh)
    cycle(304,58,277,"Hide active",cfg,"personalMissing",{false,true},false,refresh)
    cycle(18,99,277,"Set",cfg,"reminderSet",{"Default","Solo","Party","Raid","Town","PvP"},"Default",refresh)
    cycle(304,99,277,"Auto set by situation",cfg,"autoSet",{false,true},false,refresh)
    text(18,153,560,function() local _,mode=book() return mode.."    ·    "..selected end,"GameFontNormal")
    local menu=CreateFrame("DropdownButton",nil,f,"WowStyle1DropdownTemplate")
    menu:SetPoint("TOPLEFT",18,-186) menu:SetSize(560,30)
    if R.Theme.dropdown then R.Theme.dropdown(menu) end
    menu:SetupMenu(function(_,root)
        local groups={}
        for _,v in ipairs(R.Catalog()) do
            local k=v.category
            if not groups[k] then groups[k]=root:CreateButton(k) end
            groups[k]:CreateRadio(v.name,function() return selected==v.name end,function() selected=v.name f.refresh() end,v.name)
        end
    end)
    cycle(18,231,277,"Track selected",item,"enabled",{false,true},false,function() R.EnableEffect({name=selected},item().enabled) refresh() end)
    cycle(304,231,277,"Raid check",item,"raid",{false,true},false,R.ClearReady)
    cycle(18,272,277,"Warn at",item,"threshold",{1,2,3,5,10,15,20,30,45,60,90},5,refresh)
    cycle(304,272,277,"Unit",item,"unit",function() return R.WarningUnits(selected=="Main hand enhancement" or selected=="Off hand enhancement",item()) end,"Minutes",refresh)
    cycle(18,313,277,"Alert",item,"sound",{"Off","Chat","Buff","Thunder","Speech"},"Off",refresh)
    b(304,313,277,"Test selected alert",function() alert(item().sound,selected.."   Test") end)
    text(18,370,562,"Add a spell ID or exact helpful aura name. Check the client name for food, elixirs and world buffs. Tracking only reads buffs. Speech uses the client voice when available.")
    local input=CreateFrame("EditBox",nil,f,"InputBoxTemplate")
    input:SetSize(340,28) input:SetPoint("TOPLEFT",26,-446) input:SetAutoFocus(false)
    input:SetScript("OnEscapePressed",function() input:ClearFocus() end)
    b(388,446,189,"Add / select",function()
        local value=input:GetText():match("^%s*(.-)%s*$")
        if value=="" or #value>80 or value:find("[|%c]") then return end
        local info=C_Spell.GetSpellInfo(tonumber(value) or value)
        if tonumber(value) and not info then print("BAFO   Unknown spell ID.") return end
        selected=info and info.name or value
        map(R.Kit(),"customAuras")[selected]={icon=info and info.iconID,id=info and info.spellID}
        catalog=nil input:SetText("") input:ClearFocus() menu:GenerateMenu()
    end)
    cycle(18,507,277,"Adaptive reminders",cfg,"adaptive",{false,true},false,refresh)
    cycle(304,507,277,"Reduce in town",cfg,"quietTown",{false,true},false,refresh)
    cycle(18,548,277,"Circular sweeps",cfg,"personalSweep",{false,true},false,refresh)
    cycle(304,548,277,"Pulse warnings",cfg,"personalGlow",{false,true},false,refresh)
    cycle(18,591,277,"Layout",cfg,"personalLayout",{"Timers","Icons"},"Timers",refresh)
    local active=CreateFrame("DropdownButton",nil,f,"WowStyle1DropdownTemplate")
    active:SetSize(277,30) active:SetPoint("TOPLEFT",304,-591)
    if R.Theme.dropdown then R.Theme.dropdown(active) end
    active:SetDefaultText("Track an active buff")
    active:HookScript("OnMouseDown",function() if not InCombatLockdown() then active:GenerateMenu() end end)
    active:SetupMenu(function(_,root)
        local items=activeMenu()
        if #items==0 then root:CreateTitle("No readable buffs") end
        for _,v in ipairs(items) do
            root:CreateButton(v.name,function()
                if InCombatLockdown() or R.SafeMode() then return end
                if R.Track then R.Track() end
                selected=v.name watch(v) menu:GenerateMenu() f.refresh()
            end)
        end
    end)
    text(18,645,560,"Shift-drag your tracker to move it. Adaptive mode dims mounted reminders, hides them during flights and silences AFK warnings. Choose Raid check for each aura to include in readiness.")
    b(18,729,277,"Readiness Center",function() R.OpenOptionsWindow("center") end)
    b(304,729,277,"Display workshop",function() R.OpenOptionsWindow("workshop") end)
    local sample=CreateFrame("Frame",nil,f,"BackdropTemplate")
    sample:SetPoint("TOPLEFT",18,-813)
    local h=makeRow(sample)
    h:SetPoint("TOPLEFT",8,-8)
    h.cd:Hide()
    h:EnableMouse(false) h:EnableMouseMotion(false)
    h.name,h.status="Well Fed","Preview"
    h.icon:SetTexture(134062)
    h.label:SetText("Well Fed")
    h.time:SetText("04:30")
    h.bar:SetValue(.45)
    text(18,782,560,function()
        local style=R.DisplayStyle("Personal")
        local size,icons=style.size,cfg().personalLayout=="Icons"
        sample:SetSize(icons and size+16 or 365,size+16)
        h:SetSize(icons and size or 349,size)
        h.icon:SetSize(size,size)
        h.label:SetShown(not icons) h.bar:SetShown(not icons) h.time:SetShown(not icons)
        h.bar:SetStatusBarTexture(style.texture)
        h.bar:SetStatusBarColor(.96,.69,.3)
        R.StyleRow(h,style)
        R.SkinDisplay(sample,"Personal")
        return "Preview    "..(icons and "Icons" or "Timers").."    /    "..math.floor(style.scale*100+.5).."%"
    end,"GameFontNormal")
end)

