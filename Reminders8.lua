local _,R=...
local cfg,map=R.Config,R.Map
local function open(id) return function() R.OpenOptionsWindow(id) end end
local function details(name) return map(R.ReminderBook(),name) end
local dismiss=setmetatable({},{__mode="k"})
local selected,selectionBook,focusRequested
function R.Family(v)
    local n=v.name
    if n:find("^Aspect of") then return "Aspect" end
    if n:find("^Seal of") then return "Seal" end
    if n:find(" Stance$") then return "Stance" end
    if n:find(" Form$") then return "Form" end
    if n=="Devotion Aura" or n=="Retribution Aura" then return "Aura" end
    if n=="Mage Armor" or n=="Ice Armor" or n=="Frost Armor" or n=="Molten Armor" then return "Mage armor" end
    if n=="Fel Armor" or n=="Demon Armor" or n=="Demon Skin" then return "Demon armor" end
    if n=="Lightning Shield" or n=="Water Shield" then return "Shaman shield" end
end
function R.EnableEffect(v,on)
    local p=details(v.name)
    if on and R.Family(v) then
        for _,alt in ipairs(R.Catalog()) do
            if alt.name~=v.name and R.Family(alt)==R.Family(v) then
                local other=R.ReminderBook()[alt.name]
                if type(other)=="table" then other.enabled=false end
            end
        end
    end
    p.enabled=on
    if on then R.RememberTracking(v) cfg().personal=true end
end
function R.Dismiss(name,kind)
    if not name or InCombatLockdown() then return end
    local p=details(name)
    dismiss[p]=kind
    if kind=="Resume" then dismiss[p]=nil
    elseif type(kind)=="number" then dismiss[p]=GetTime()+kind*60 end
end
function R.MutedEffect(x)
    local p=details(x.v.name)
    local v=dismiss[p]
    if type(v)=="number" and GetTime()>=v or v=="Until renewed" and x.state=="Active" then
        dismiss[p]=nil return false
    end
    return v~=nil
end
local function group(x)
    if x.v.weapon then return "Weapons" end
    local k=x.v.category
    if k=="Food" or k=="Flask" or k=="Elixir" or k=="World" then return "Consumables" end
    return "Personal"
end
function R.EffectGroup(x)
    local p=details(x.v.name)
    if p.group=="Received" or p.group=="Applied" or p.group=="Consumables" then return p.group end
    if x.v.weapon and cfg().splitWeapons then return "Weapons" end
    if group(x)=="Consumables" and cfg().splitFood then return "Consumables" end
    if cfg().splitSource and x.who then return x.who==R.PlainValue(UnitName("player")) and "Applied" or "Received" end
    return "Personal"
end
function R.AlertStage(x,p)
    if x.combatEffect or x.state=="Unknown" then return end
    if x.state=="Mismatch" then return "Wrong enhancement" end
    if x.state=="Missing" then return "Missing" end
    if x.state=="Low charges" then return "Low charges" end
    if cfg().staged and x.left and (not p.threshold or x.state=="Expiring") then
        if x.left<=60 then return "Within 1 minute" end
        if x.left<=300 then return "Within 5 minutes" end
    end
    return x.state
end
local lastSummary,lastSet
function R.AlertReason(x,p)
    if x.state=="Mismatch" then return "Expected enchant #"..x.w.preferred end
    if x.state=="Missing" then return x.v.weapon and "No temporary enhancement detected" or "No matching aura detected" end
    if x.state=="Low charges" then return "Charges at or below "..(tonumber(R.Kit().chargeLimit) or 5) end
    if x.state=="Expiring" and x.v.weapon and p.unit=="Percent" and not (x.duration and x.duration>0) then return "Weapon duration unknown. Using a 1 minute warning." end
    if x.state=="Expiring" then return "Inside warning threshold of "..(p.threshold or 5).." "..(p.unit or "Minutes") end
    return x.reason or R.AlertStage(x,p) or "Reading unavailable"
end
function R.FlushStages(batch)
    if #batch==0 or InCombatLockdown() or R.Silent() then return end
    local labels,sound={},nil
    for _,v in ipairs(batch) do
        if #labels<3 then labels[#labels+1]=v.label end
        if v.sound=="Thunder" or v.sound=="Buff" and sound~="Thunder" then sound=v.sound end
    end
    local message=table.concat(labels,"   /   ")..(#batch>3 and "   +"..(#batch-3) or "")
    if sound then R.PlayPersonal(sound,message) end
    if batch.chat or batch.speech then R.PlayPersonal(batch.speech and "Speech" or "Chat",message.."   /bafo alerts") end
end
function R.CategoryQuiet(x)
    local c=cfg()
    return c.quietAFK and R.PlainValue(UnitIsAFK("player")) or c.quietRest and R.PlainValue(IsResting())
        or c.quietPersonal and group(x)=="Personal" or c.quietSupplies and group(x)=="Consumables" or c.quietWeapon and x.v.weapon
end
function R.CheckStage(x,p,states,batch)
    if InCombatLockdown() or x.paused or R.moving or R.Silent() then return end
    if R.MutedEffect(x) then states[x.v.name]=nil return end
    local c=cfg()
    if R.CategoryQuiet(x) then return end
    local stage=R.AlertStage(x,p)
    local n=x.v.name
    if not stage or stage==states[n] then return end
    if stage=="Active" then states[n]=stage return end
    local sound=p.sound
    if c.escalate and (sound=="Buff" or sound=="Thunder") and (stage=="Within 1 minute" or stage=="Missing") then sound="Thunder" end
    if not sound or sound=="Off" then states[n]=stage return end
    if not R.AlertLog(x,p,stage) then return end
    states[n]=stage
    local label=n.."   "..stage
    if not batch or c.combine11==false then R.PlayPersonal(sound,label) return end
    batch[#batch+1]={sound=sound,label=label}
    if sound=="Chat" then batch.chat=true elseif sound=="Speech" then batch.speech=true end
end
local events=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_UNGHOST","PLAYER_ALIVE","GROUP_ROSTER_UPDATE","ZONE_CHANGED_NEW_AREA","PLAYER_REGEN_ENABLED"}) do events:RegisterEvent(e) end
local zone,waiting
events:SetScript("OnEvent",function(_,e)
    if e=="PLAYER_ENTERING_WORLD" or e=="ZONE_CHANGED_NEW_AREA" then
        R.StartQuiet()
        local id=GetInstanceInfo and select(8,GetInstanceInfo())
        if zone~=id then
            for p,k in pairs(dismiss) do if k=="Instance" then dismiss[p]=nil end end
        end
        zone=id
    end
    if not cfg().personal or not cfg().checkEntry or waiting or InCombatLockdown() or e=="PLAYER_REGEN_ENABLED" then return end
    local owner=cfg()
    waiting=true
    C_Timer.After(2,function()
        waiting=nil
        if cfg()==owner and owner.personal and owner.checkEntry and R.Context()~="Hidden" and not R.Silent() then
            R.Guard("Entry check",function()
                local _,_,warnings,_,unknown=R.PersonalSummary()
                local names={}
                for _,x in ipairs(warnings) do
                    if x.state~="Unknown" and not R.CategoryQuiet(x) and not R.MutedEffect(x) then names[#names+1]=x.v.name.." "..x.state end
                end
                table.sort(names)
                local key=table.concat(names,"|")
                if #names>0 and (lastSet~=R.ReminderBook() or lastSummary~=key) then
                    print("BAFO   "..#names.." effects need attention. /bafo alerts")
                end
                lastSet,lastSummary=R.ReminderBook(),key
            end)
        end
    end)
end)
function R.EffectClick(x,button)
    if not x or R.moving or InCombatLockdown() then return end
    selected=x.v.name selectionBook=R.ReminderBook()
    if IsShiftKeyDown() then R.Dismiss(selected,tonumber(cfg().snoozeMinutes) or 5) R.RefreshTracker()
    elseif IsControlKeyDown() then local stars=map(cfg(),"buffStars") stars[selected]=not stars[selected]
    elseif button=="RightButton" and MenuUtil and MenuUtil.CreateContextMenu then
        local name=selected
        MenuUtil.CreateContextMenu(UIParent,function(_,menu)
            menu:CreateTitle(name)
            for _,v in ipairs({"Until renewed","Instance","Login","Resume"}) do
                menu:CreateButton(v=="Login" and "Until next login" or v=="Instance" and "Until instance changes" or v,function() R.Dismiss(name,v) R.RefreshTracker() end)
            end
            menu:CreateButton("Snooze 5 minutes",function() R.Dismiss(name,5) R.RefreshTracker() end)
            menu:CreateButton("Effect settings",function() R.EditEffect(name) end)
        end)
    else R.EditEffect(selected) end
end
R.ExtraKeywords.rules="alerts snooze mute afk combat mounted flight reminders stages one minute"
R.SuitePage("rules","Reminder Center",1.12,1040,function(f,text,b,cycle)
    R.RuleTools(text,b,cycle)
    local opts={{"Adaptive travel","adaptive"},{"Reduce in town","quietTown"},{"Mute while AFK","quietAFK"},{"Mute in resting areas","quietRest"},{"5 min and 1 min alerts","staged"},{"Escalate sounds","escalate"},{"Mute personal","quietPersonal"},{"Mute consumables","quietSupplies"},{"Mute weapons","quietWeapon"},{"Entry and roster summary","checkEntry"},{"Ready check summary","autoReady"},{"Mute group reminders","quietGroup"}}
    for i,v in ipairs(opts) do
        cycle(18+(i-1)%2*288,55+math.floor((i-1)/2)*41,278,v[1],cfg,v[2],{false,true},false,R.RefreshTracker)
    end
    cycle(18,310,278,"Snooze minutes",cfg,"snoozeMinutes",{1,2,5,10,15,30,60},5)
    b(306,310,278,"Resume all dismissed",function() wipe(dismiss) R.RefreshTracker() end)
    text(18,367,563,"Set each sound in Library. Staged alerts respect custom thresholds before warning at five and one minute. Escalation uses Thunder for urgent sound alerts. Off stays silent. Combat pauses readings.")
    text(18,464,563,"Shift-click a timer to snooze. Right-click for dismissal options. Ctrl-click toggles a favorite. Shift-drag to move a panel.")
    b(18,552,278,"View all warnings",open("alerts"))
    b(306,552,278,"Effect settings",open("effects"))
end)
R.SuitePage("alerts","All warnings",1.125,640,function(f,text,b)
    local list,offset={},0
    text(18,58,566,function()
        local all,ok,warnings,known,unknown=R.PersonalSummary()
        R.Prioritize(warnings)
        list={}
        for _,off in ipairs({false,true}) do
            local stock=R.Weapon(off).eligible and R.SupplyText(off)
            if stock and stock:find("Low stock") then table.insert(list,{title=(off and "Off hand" or "Main hand").."   "..stock,id="weapons"}) end
        end
        if R.StockWarnings then for _,s in ipairs(R.StockWarnings()) do list[#list+1]={title=s,id="supplies"} end end
        for _,x in ipairs(warnings) do
            table.insert(list,{x=x,title=({"Critical   ","High   ","Medium   ","Info   "})[R.CentrePriority(x)]..(R.MutedEffect(x) and "[Muted] " or "")..x.v.name.."    "..R.EffectSummary(x)})
        end
        table.sort(list,function(a,b) local p=a.x and R.CentrePriority(a.x) or 3 local q=b.x and R.CentrePriority(b.x) or 3 if p~=q then return p<q end return a.title<b.title end)
        if offset>=#list then offset=0 end
        return ok.."/"..known.." ready    "..unknown.." unknown    "..(#all-known-unknown).." paused    Page "..(1+offset/10).." / "..math.max(1,math.ceil(#list/10))
    end,"GameFontNormal")
    for i=1,10 do
        local btn
        btn=b(18,101+(i-1)*38,565,function()
            local r=list[offset+i] btn:SetShown(r~=nil) return r and r.title or ""
        end,function() local r=list[offset+i] if r then if r.x then R.EffectClick(r.x,"LeftButton") else R.OpenOptionsWindow(r.id) end end end)
        btn:HookScript("OnEnter",function()
            local r=list[offset+i]
            if r and r.x then
                GameTooltip:SetOwner(btn,"ANCHOR_RIGHT") GameTooltip:SetText(r.x.v.name)
                GameTooltip:AddLine("Why am I seeing this?")
                GameTooltip:AddLine(R.AlertReason(r.x,details(r.x.v.name)),1,.85,.5,true)
                if not cfg().personal or R.CategoryQuiet(r.x) or R.Silent() or R.MutedEffect(r.x) then GameTooltip:AddLine("Notifications are paused.",1,.8,.4) end
                GameTooltip:AddLine("Click to edit. Shift-click to snooze.")
                GameTooltip:Show()
            end
        end)
        btn:HookScript("OnLeave",function() GameTooltip:Hide() end)
    end
    b(18,500,132,"Previous",function() offset=math.max(0,offset-10) end)
    b(157,500,132,"Next",function() if offset+10<#list then offset=offset+10 end end)
    b(300,500,280,"Reminder rules",open("rules"))
    text(18,548,562,function()
        if #list==0 then return R.AnyTracked() and "No current warnings. Paused effects are excluded." or "No tracked effects. Start guided setup to choose your first buffs." end
        return "Hover for the cause. Click to edit or Shift-click a buff to snooze. Unknown and paused effects are excluded from readiness."
    end)
    b(18,599,275,"Check my settings",open("check"))
    b(305,599,275,"Guided setup",open("setup"))
end)
local function order() return map(cfg(),"effectOrder") end
function R.MoveEffect(a,b)
    if not a or not b or a==b or InCombatLockdown() then return end
    local rows=R.PersonalSummary()
    local names={}
    for i,x in ipairs(rows) do names[x.v.name]=i end
    if not names[a] or not names[b] then return end
    names[a],names[b]=names[b],names[a]
    cfg().effectOrder=names cfg().manualOrder=true R.RefreshTracker()
end
function R.EffectRank(name) return cfg().manualOrder and tonumber(order()[name]) or 999 end
function R.EditEffect(name)
    selected=name selectionBook=R.ReminderBook() focusRequested=true
    R.OpenOptionsWindow("effects")
end
local keys={"delay11","threshold","unit","font","color","sound","group"}
function R.ApplyEffectStyle(name,source)
    if InCombatLockdown() or R.SafeMode() then return end
    local set=R.ReminderBook()
    local p=set[name]
    local other=source and set[source]
    if type(p)~="table" or not p.enabled or source and (type(other)~="table" or not other.enabled) then return end
    for _,k in ipairs(keys) do p[k]=other and other[k] or nil end
    R.RefreshTracker()
    return true
end
R.ExtraKeywords.effects="effect settings visual editor preview warning threshold copy reset favorites snooze"
R.SuitePage("effects","Visual Effect Editor",1.126,620,function(f,text,b,cycle)
    local all,offset,owner,current,index,source={},0
    local controls,global,rows={},{},{}
    local function pref()
        if not current or owner~=R.ReminderBook() or current.v.name~=selected then return end
        local p=owner[selected]
        if type(p)=="table" and p.enabled then return p end
    end
    local function keep(control)
        controls[#controls+1]=control
        return control
    end
    local function action(x,y,w,label,fn)
        return keep(b(x,y,w,label,function() local p=pref() if p then fn(p) end end))
    end
    local function option(x,y,label,key,values,default)
        keep(cycle(x,y,165,label,pref,key,values,default,R.RefreshTracker))
    end
    local empty=text(18,108,562,"No effects tracked in this set. Choose an effect to preview its timer and customize alerts.")
    local library=b(18,50,209,"Add from library",open("library"))
    local begin=b(240,50,343,"Choose class suggestions",open("home"))
    local preview=keep(text(241,55,342,"","GameFontNormal"))
    local sample=keep(text(241,87,342,""))
    local face,_,flags=sample:GetFont()
    for i=1,7 do
        local btn=b(18,91+36*(i-1),209,"",function()
            if owner==R.ReminderBook() and all[offset+i] then selected=all[offset+i].v.name end
        end)
        rows[i]=btn
    end
    local back=b(18,345,100,"Previous",function() offset=math.max(0,offset-7) end)
    local nextPage=b(126,345,101,"More",function() if offset+7<#all then offset=offset+7 end end)
    option(240,123,"Warn","threshold",{1,2,3,5,10,15,20,30,45,60,90},5)
    option(418,123,"Unit","unit",function() return R.WarningUnits(current and current.v.weapon,pref()) end,"Minutes")
    option(240,160,"Timer size","font",{10,11,12,13,14,15,16,18,20},13)
    option(418,160,"Color","color",{"Auto","Gold","Blue","Green","Orange","Violet","Silver"},"Auto")
    option(240,197,"Group","group",{"Auto","Consumables","Applied","Received"},"Auto")
    option(418,197,"Alert","sound",{"Off","Chat","Buff","Thunder","Speech"},"Off")
    action(240,234,165,"Test alert",function(p)
        R.PlayPersonal(p.sound and p.sound~="Off" and p.sound or "Chat",selected.."   Test reminder")
    end)
    action(418,234,165,function() return selected and map(cfg(),"buffStars")[selected] and "Unfavorite" or "Favorite" end,function()
        local t=map(cfg(),"buffStars") t[selected]=not t[selected]
    end)
    action(240,271,165,"Copy style",function() source=selected end)
    local paste=action(418,271,165,"Paste style",function() if source then R.ApplyEffectStyle(selected,source) end end)
    action(240,308,165,"Reset style",function() R.ApplyEffectStyle(selected) end)
    action(418,308,165,"Stop tracking",function() R.ToggleTracked(current.v) end)
    for i,d in ipairs({-1,1}) do
        action(240+(i-1)*178,345,165,i==1 and "Move up" or "Move down",function()
            local other=all[index+d]
            if other then R.MoveEffect(selected,other.v.name) offset=math.floor((index+d-1)/7)*7 end
        end)
    end
    for i,v in ipairs({5,"Until renewed","Instance","Login","Resume"}) do
        action(18+(i-1)*114,388,108,({"Snooze 5m","Dismiss","Instance","Session","Resume"})[i],function() R.Dismiss(selected,v) R.RefreshTracker() end)
    end
    option(418,427,"Quiet (s)","delay11",{0,10,30,60,120,300,600},0)
    keep(text(18,430,390,function()
        if not current then return "" end
        return (R.MutedEffect(current) and "Muted    " or "")..(source and "Copied from "..source.."    " or "")..(current.reason or current.state).."    "..(current.who or "") 
    end))
    global[1]=text(18,465,562,"All tracked effects","GameFontNormal")
    global[2]=b(18,494,562,function() return cfg().advancedEffects and "Basic controls" or "Show advanced controls" end,function() cfg().advancedEffects=not cfg().advancedEffects end)
    for i,v in ipairs({{"Hide permanent","hidePermanent"},{"Only missing","onlyMissing"},{"Split consumables","splitFood"},{"Split by caster","splitSource"},{"Manual order","manualOrder"},{"Pulse on expiry","personalGlow"},{"Show counters","showCount"},{"Use mouse shortcuts","effectClicks"}}) do
        global[i+2]=cycle(18+(i-1)%2*288,534+math.floor((i-1)/2)*37,277,v[1],cfg,v[2],{false,true},i>=7,R.RefreshTracker)
    end
    global[11]=b(18,685,277,"Position displays",R.Position)
    global[12]=b(306,685,277,"Display workshop",open("workshop"))
    function f.prepareBAFO()
        local book=R.ReminderBook()
        local changed=owner~=book
        if changed then
            owner=book source=nil offset=0
            if selectionBook~=owner then selected=nil end
        end
        selectionBook=owner
        all=R.PersonalSummary()
        index=1
        for i,x in ipairs(all) do if x.v.name==selected then index=i break end end
        current=all[index]
        selected=current and current.v.name
        if changed or focusRequested or offset>=#all then offset=math.floor((index-1)/7)*7 focusRequested=nil end
        local p=pref()
        empty:SetShown(not p) begin:SetShown(not p)
        for _,v in ipairs(controls) do v:SetShown(p~=nil) end
        back:SetShown(#all>7) nextPage:SetShown(#all>7)
        back:SetEnabled(offset>0) nextPage:SetEnabled(offset+7<#all)
        for i,btn in ipairs(rows) do
            local x=all[offset+i]
            btn:SetShown(x~=nil)
            if x then
                btn:SetText("|T"..(x.v.icon or 134400)..":18:18|t "..x.v.name)
                R.Theme.select(btn,index==offset+i)
            end
        end
        if p then
            paste:SetEnabled(source~=nil and source~=selected and type(book[source])=="table" and book[source].enabled==true)
            preview:SetText(selected)
            if face then sample:SetFont(face,tonumber(p.font) or 13,flags) end
            sample:SetTextColor(unpack(R.Palette[p.color] or R.Color("ok")))
            sample:SetText("|T"..(current.v.icon or 134400)..":22:22|t "..(current.left and R.Countdown(current.left) or "02:30 sample").."   /   "..R.EffectGroup(current))
        end
        local full=cfg().advancedEffects or (R.searchText or "")~=""
        local top=p and 480 or 162
        for i,v in ipairs(global) do
            local y=i==1 and 0 or i==2 and 28 or i>=11 and (full and 218 or 107) or 68+math.floor((i-3)/2)*37
            v:ClearAllPoints() v:SetPoint("TOPLEFT",i>2 and i%2==0 and 306 or 18,-top-y)
            v:SetShown(i<=4 or i>=11 or full==true)
        end
        f.height=top+(full and 265 or 150) f:SetHeight(f.height)
    end
end)
