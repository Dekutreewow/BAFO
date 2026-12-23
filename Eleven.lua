local _,R=...
local cfg,map,plain=R.Config,R.Map,R.PlainValue
local function open(id) return function() R.OpenOptionsWindow(id) end end
local function refresh()
    R.ResetAuraCache() R.ClearReady() R.DirtyStock() R.RefreshTracker()
end
local session=setmetatable({},{__mode="k"})
local last,profile
function R.SessionKit(c) return session[c] end
function R.SyncLoadout()
    local c=cfg()
    local k,n=R.Kit()
    if profile~=c then profile=c last=nil end
    if last==k then return end
    -- Automatic routes preserve profile visibility.
    if last and c.auto10 and c.notify11 and not R.Silent() then print("BAFO    Loadout    "..(n or "Base profile")) end
    last=k
    R.ResetAuraCache() R.ClearReady() R.DirtyStock()
end
function R.UseKit(name,temporary)
    if InCombatLockdown() or R.SafeMode() or name and not R.Kits()[name] then return end
    local c=cfg()
    session[c]=temporary and name or nil
    if not temporary then c.active10=name c.auto10=false end
    if name and c.personal~=false and R.AnyTracked() then c.personal=true end
    refresh()
end
function R.KitNames()
    local t={}
    for n,k in pairs(R.Kits()) do
        if type(n)=="string" and type(k)=="table" and type(k.effects)=="table" then t[#t+1]=n end
    end
    table.sort(t) return t
end
function R.LoadoutMenu(owner,choose)
    if not MenuUtil or not MenuUtil.CreateContextMenu then R.OpenOptionsWindow("loadouts") return end
    local source=R.Kits()
    MenuUtil.CreateContextMenu(owner,function(_,m)
        m:CreateTitle("Personal loadouts")
        for _,n in ipairs(R.KitNames()) do
            m:CreateButton(n,function()
                if source==R.Kits() and not InCombatLockdown() then choose(n) end
            end)
        end
        m:CreateButton("Manage loadouts",open("loadouts"))
    end)
end
local links={Warnings="alerts",Shopping="shopping",Weapons="poisons",Loadouts="loadouts",Effects="effects",Setup="setup",Library="library",Readiness="pull",Reminders="rules",History="history",Appearance="themes",Tracker="hudstyle",Practice="practice"}
local options={"Warnings","Shopping","Weapons","Loadouts","Effects","Setup","Library","Readiness","Reminders","History","Appearance","Tracker","Practice"}
local function shortcuts() return map(map(R.Character() or cfg(),"dashboard7"),"shortcuts") end
function R.QuickSlots(b)
    for i,d in ipairs({"Warnings","Shopping","Tracker"}) do
        local function label() local s=shortcuts()["slot"..i] return links[s] and s or d end
        b(18+(i-1)*143,157,137,label,function() R.OpenOptionsWindow(links[label()]) end)
    end
    b(447,157,134,"Customize",open("dash"))
end
function R.ShortcutSettings(cycle)
    for i,d in ipairs({"Warnings","Shopping","Tracker"}) do
        cycle(18+(i-1)*190,526,182,"Key "..i,shortcuts,"slot"..i,options,d)
    end
end
function R.CentrePriority(x)
    if x.state=="Missing" then return x.v.weapon and 1 or 2 end
    if x.state=="Mismatch" or x.state=="Low charges" or x.left and x.left<=30 then return 2 end
    return x.state=="Unknown" and 4 or 3
end
function R.Prioritize(t)
    table.sort(t,function(a,b)
        local x,y=R.CentrePriority(a),R.CentrePriority(b)
        if x~=y then return x<y end
        if a.left~=b.left then return (a.left or math.huge)<(b.left or math.huge) end
        return a.v.name<b.v.name
    end)
end

local samples={}
function R.ChargeEstimate(off,w,now)
    local index=off and 2 or 1
    local old=samples[index]
    if not w.id or not w.charges or w.charges<=0 then samples[index]=nil return end
    if not old or w.id~=old.id or w.gear~=old.gear or old.last<w.charges or now<old.start or now-old.seen>180 then
        samples[index]={gear=w.gear,id=w.id,last=w.charges,first=w.charges,start=now,seen=now}
        return
    end
    old.seen=now old.last=w.charges
    local spent=old.first-w.charges
    if spent>=3 and now-old.start>=30 then return (now-old.start)*w.charges/spent end
end
local function supplyKey(off) return off and "offSupply" or "mainSupply" end
function R.BindSupply(off,id,link)
    if InCombatLockdown() or R.SafeMode() or type(id)~="number" or id<=0 then return end
    local k=R.Kit()
    k[supplyKey(off)]=id
    if link then
        local w=R.Weapon(off)
        if w.id and w.gear==link.gear and w.id==link.id then
            map(cfg(),"identified11")[w.id]=id
        end
    end
    refresh()
end
function R.LinkedName(id)
    local item=type(cfg().identified11)=="table" and cfg().identified11[id]
    if type(item)=="number" and C_Item and C_Item.GetItemNameByID then return plain(C_Item.GetItemNameByID(item)) end
end
local function bagPicker(btn,off)
    if not MenuUtil or not MenuUtil.CreateContextMenu then R.OpenOptionsWindow("supplies") return end
    local owner=R.Kit()
    local rows=R.BagMatches("")
    MenuUtil.CreateContextMenu(btn,function(_,m)
        m:CreateTitle(off and "Off-hand supply" or "Main-hand supply")
        local page=m
        for i,r in ipairs(rows) do
            if #rows>14 and i%14==1 then page=m:CreateButton(i.." - "..math.min(i+13,#rows)) end
            page:CreateButton("|T"..r.icon..":16:16|t "..r.name.."   x"..(r.count or "?"),function()
                if owner==R.Kit() then R.BindSupply(off,r.id) end
            end)
        end
        m:CreateButton("Manual item ID",open("weapons"))
    end)
end
function R.PoisonTools(f,text,b)
    local message=""
    text(18,633,562,"Weapon supplies    /    Choose a bag item, then link only a verified enchant ID.","GameFontNormal")
    for i=1,2 do
        local off=i==2
        local y=672+(i-1)*103
        local btn,observed,owner,id
        btn=b(18,y,277,function()
            owner=R.Kit() id=owner[supplyKey(off)] observed=R.Weapon(off)
            local label=id and C_Item and C_Item.GetItemNameByID and plain(C_Item.GetItemNameByID(id))
            return (off and "OH   " or "MH   ")..(label or "Choose from bags")
        end,function() bagPicker(btn,off) end)
        b(305,y,277,function() return observed and observed.id and "Link to enchant #"..observed.id or "No readable enchant" end,function()
            if id and observed and observed.id and owner==R.Kit() and id==owner[supplyKey(off)] then
                R.BindSupply(off,id,observed)
                message=map(cfg(),"identified11")[observed.id]==id and "Linked. Manual labels take priority." or "Weapon changed. Try again."
            else message="Choose an item and apply its effect first." end
        end)
        text(18,y+40,562,function()
            local w=observed or {}
            local secs=w.estimate
            local s=secs and ("Est. charges left   "..R.Countdown(secs)) or "Charge estimate needs 3 uses and 30s"
            local target=id and R.RestockTarget(id)
            return s.."    /    "..(target and "Suggested stock   "..target or "No usage sample")
        end)
    end
    text(18,878,560,function() return message end,"GameFontNormal")
    b(18,912,276,"Known enhancements",function()
        local t={}
        for id,item in pairs(map(cfg(),"identified11")) do
            t[#t+1]="#"..id.."   "..(R.LinkedName(id) or "Item #"..item)
        end
        table.sort(t)
        if #t==0 then message="Link a verified enchant above to start a local library." end
        for _,v in ipairs(t) do print("BAFO   "..v) end
    end)
    b(306,912,276,"Weapon loadouts",open("loadouts"))
end

local keys={Personal="personalPos",Weapons="weaponPos",Supplies="foodPos",Received="receivedPos",Applied="appliedPos"}
local styles={"Inherit","Micro","Compact","Progress","Vertical","Radial","Minimal","Classic","Icons","Horizontal","Grid"}
R.Styles11=styles
function R.Panel11(key)
    if key=="mainHandPos" or key=="offHandPos" then key="weaponPos" end
    return map(map(cfg(),"panels11"),key)
end
function R.HUDTools(text,b,cycle)
    local view={panel="Personal"}
    local function panel() return R.Panel11(keys[view.panel]) end
    cycle(18,482,277,"Panel",function() return view end,"panel",{"Personal","Weapons","Supplies","Received","Applied"},"Personal")
    cycle(306,482,277,"Size %",panel,"scale",{65,75,85,90,100,110,125,140,150},100,refresh)
    cycle(18,524,277,"Lock position",panel,"locked",{false,true},false,refresh)
    cycle(306,524,277,"Fade when ready",panel,"fade",{false,true},false,refresh)
    cycle(18,566,277,"Icon border",panel,"border",{"Off","Status","Class","Gold"},"Off",refresh)
    cycle(306,566,277,"Grid spacing",cfg,"grid11",{0,4,8,12,16,24,32},0,refresh)
    cycle(18,608,277,"Alignment guides",cfg,"snap",{false,true},true,refresh)
    cycle(306,608,277,"Combat pause %",cfg,"pauseAlpha",{0,15,25,50,75,100},0,refresh)
    text(18,655,564,"Shift-drag a panel to move it. Separate hands lets you drag each weapon timer directly. Both use the Weapons lock. Use /bafo move for click-through timers.")
end
function R.Badge11(h,status,left,layout,compact,mode,color)
    local mark=status=="Missing" and "!" or status=="Mismatch" and "X" or status=="Unknown" and "?" or status=="Low charges" and "#" or status=="Expiring" and "~" or ""
    local timer=left and (left>=60 and math.ceil(left/60).."m" or math.ceil(left).."s") or ""
    h.badge:SetShown(compact)
    if compact then h.badge:SetText(mark..timer) end
    h.badge:SetTextColor(unpack(color))
    h.rim:SetShown(mode~="Off" and mode~=nil or layout=="Classic")
    local col=mode=="Gold" and R.Palette.Gold or color
    if mode=="Class" then
        local c=RAID_CLASS_COLORS[select(2,UnitClass("player"))]
        if c then col={c.r,c.g,c.b} end
    end
    h.rim:SetColorTexture(unpack(col))
end

function R.ChangeSessionName(old,n)
    local c=cfg()
    if session[c]==old then session[c]=n end
end
function R.TrashKit(n)
    if InCombatLockdown() or R.SafeMode() or not n or not R.Kits()[n] then return end
    local c=cfg() local t=map(c,"trash11")
    table.insert(t,1,{name=n,kit=R.Kits()[n]}) t[6]=nil
    R.Kits()[n]=nil
    if c.active10==n then c.active10=nil end
    R.ChangeSessionName(n,nil)
    for k,v in pairs(map(c,"routes10")) do if v==n then c.routes10[k]=nil end end
    refresh()
end
function R.RestoreKit()
    if InCombatLockdown() or R.SafeMode() then return end
    local t=map(cfg(),"trash11") local r=t[1]
    if not r or type(r.kit)~="table" or not r.name or R.Kits()[r.name] then return end
    R.Kits()[r.name]=r.kit table.remove(t,1) refresh()
    return r.name
end
local function overview(k)
    if not k then return "No selection" end
    local n,s=0,0
    for _,v in pairs(k.effects or {}) do if type(v)=="table" and v.enabled then n=n+1 end end
    for _,t in pairs(k.supplies8 or {}) do if type(t)=="table" then for _ in pairs(t) do s=s+1 end end end
    return n.." effects    "..s.." supply entries"
end
function R.Browser11(f,text,b,cycle,get,set)
    local confirm,compare
    local function pick(n) confirm=nil set(n) f.refresh() end
    local pickBtn
    pickBtn=b(18,165,276,function() return get() and "Select    /    "..get() or "No saved loadouts" end,function() R.LoadoutMenu(pickBtn,pick) end)
    b(18,530,180,"Use this session",function() if get() then R.UseKit(get(),true) end end)
    b(209,530,180,"End override",function() session[cfg()]=nil refresh() end)
    cycle(400,530,183,"Notify on switch",cfg,"notify11",{false,true},false)
    local compareBtn
    compareBtn=b(306,587,277,function() return compare and R.Kits()[compare] and compare or "Compare with..." end,function()
        R.LoadoutMenu(compareBtn,function(n) compare=n f.refresh() end)
    end)
    text(18,593,275,function() return get() or "Selected loadout" end,"GameFontNormal")
    for i=1,2 do
        text(i==1 and 18 or 306,633,272,function()
            local n=i==1 and get() or compare
            local k=n and R.Kits()[n]
            if not k then return "Choose a saved loadout." end
            local other=R.Kits()[i==1 and compare or get()]
            local t={}
            for key,v in pairs(k.effects) do
                if type(v)=="table" and v.enabled and not (other and other.effects[key] and other.effects[key].enabled) then t[#t+1]=key end
            end
            table.sort(t)
            return overview(k).."\n"..(k.supplyMode or "Auto").."   MH "..(k.mainEnchant or "-").."   OH "..(k.offEnchant or "-").."\nOnly here    "..(#t>0 and table.concat(t,", ",1,math.min(3,#t)) or "None")
        end)
    end
    b(18,770,180,function() return confirm and confirm==R.Kits()[get()] and "Confirm delete" or "Delete selected" end,function()
        local n=get() if not n then return end
        if confirm==R.Kits()[n] then R.TrashKit(n) confirm=nil set(nil) else confirm=R.Kits()[n] end
    end)
    b(209,770,180,"Restore last",function() local n=R.RestoreKit() if n then pick(n) else print("BAFO   Nothing to restore or name already exists.") end end)
    b(400,770,183,"Class template",open("setup"))
    text(18,822,563,"The five most recent deletions can be restored. Reassign automatic routes after restoring. Session overrides end on reload. Use selected makes a permanent manual choice.")
end

local recent=setmetatable({},{__mode="k"})
local cooldown=setmetatable({},{__mode="k"})
local quietUntil=0
function R.StartQuiet()
    quietUntil=GetTime()+math.min(120,tonumber(cfg().zoneDelay11) or 0)
end
function R.Quiet11()
    local c=cfg()
    if GetTime()<quietUntil then return true end
    if c.travel11 and (plain(IsMounted()) or plain(IsFlying()) or plain(UnitOnTaxi("player"))) then return true end
    if c.instance11 and plain(IsInInstance()) then return true end
    return c.town11 and R.Place()=="Town"
end
function R.AlertLog(x,p,stage)
    local now=GetTime()
    local prev=cooldown[p]
    if prev and now-prev<(tonumber(p.delay11) or 0) then return false end
    cooldown[p]=now
    local t=map(recent,cfg())
    table.insert(t,1,date("%H:%M").."    "..x.v.name.."    "..stage.."    /    "..R.AlertReason(x,p))
    t[26]=nil
    return true
end
function R.RuleTools(text,b,cycle)
    cycle(18,610,277,"Quiet after zone (s)",cfg,"zoneDelay11",{0,5,10,20,30,60,90,120},0)
    cycle(306,610,277,"Combine alerts",cfg,"combine11",{false,true},true)
    cycle(18,652,277,"Quiet in town",cfg,"town11",{false,true},false)
    cycle(306,652,277,"Quiet in transit",cfg,"travel11",{false,true},false)
    cycle(18,694,277,"Quiet in instances",cfg,"instance11",{false,true},false)
    local start=0
    b(306,694,277,"Next five alerts",function() start=start+5 if start>=#map(recent,cfg()) then start=0 end end)
    text(18,755,564,"Recent personal alerts    /    This profile since login","GameFontNormal")
    for i=1,5 do text(18,787+(i-1)*47,561,function()
        local rows=map(recent,cfg()) if start>=#rows then start=0 end
        return rows[start+i] or (i==1 and "No alerts yet." or "")
    end) end
end

local classTips={
    ROGUE="Check poisons, remaining charges and Flash Powder. Set a preferred enhancement on each hand.",
    WARRIOR="Select a shout and one stance. Check sharpening stones or weightstones.",
    MAGE="Select one armor and Intellect. Check Arcane Powder and portal runes.",
    PRIEST="Check Fortitude, Divine Spirit, Inner Fire and candles.",
    DRUID="Choose a form, Mark and Thorns. Check seeds and wild reagents.",
    PALADIN="Choose one seal, aura and blessing. Check symbols.",
    SHAMAN="Check shield, imbues and ankhs. Use Weapons for a preferred imbue.",
    HUNTER="Select an aspect. Check ammunition and pet food. Pet effects need a visible pet.",
    WARLOCK="Check armor, demon buffs, shards and stones."
}
local function classList()
    local t,byName={},{}
    for _,v in ipairs(R.Catalog()) do byName[v.name]=v end
    for _,n in ipairs(R.ClassSuggestions()) do
        local v=byName[n]
        if v and R.Learned(v) then t[#t+1]=v end
    end
    if byName["Well Fed"] then t[#t+1]=byName["Well Fed"] end
    return t
end
function R.StartTemplate(name,state,list)
    local any=false
    for _,v in ipairs(list) do if state.chosen[v.name] then any=true break end end
    if not any or not R.SaveKit(name) then return false end
    local k=R.Kits()[name]
    k.effects={}
    k.supplyMode=state.play=="Custom" and "Auto" or state.play
    k.private11=true
    k.hud10=R.CopyInto({},cfg().hud10 or {})
    local kind=state.play=="Dungeon" and "Party" or state.play=="Raid" and "Raid" or "Solo"
    for _,mode in ipairs({"Party","Solo","Raid"}) do
        if mode==kind or state.play=="PvP" or state.play=="Custom" then map(k.hud10,mode).layout=state.layout end
    end
    for _,v in ipairs(list) do
        if state.chosen[v.name] then
            k.effects[v.name]={enabled=true,unit="Minutes",threshold=state.alert=="Detailed" and 5 or 1,
                sound=state.alert=="Quiet" and "Off" or "Chat",delay11=state.alert=="Detailed" and 30 or 90}
        end
    end
    cfg().personal=true
    R.UseKit(name)
    return true
end
function R.Wizard11(f,text,b,cycle)
    local state,owner,step,list,msg={},nil,1,{},""
    local pages={{},{},{},{},{}}
    local function put(n,v) table.insert(pages[n],v) return v end
    local function reset()
        owner=cfg() step=1 msg="" list=classList()
        state={play=R.PlayContext(),layout="Compact",alert="Balanced",chosen={}}
        local families={}
        for _,v in ipairs(list) do
            local family=R.Family(v) or v.name
            if v.name~="Well Fed" and not families[family] and v.name~="Slice and Dice" and not v.pet then
                state.chosen[v.name]=true families[family]=true
            end
        end
    end
    local function get() return state end
    local name=put(5,CreateFrame("EditBox",nil,f,"InputBoxTemplate"))
    name:SetSize(350,30) name:SetPoint("TOPLEFT",27,-288) name:SetMaxLetters(32) name:SetAutoFocus(false)
    name:SetScript("OnEscapePressed",function() name:ClearFocus() end)
    local function selection()
        local t={}
        for _,v in ipairs(list) do if state.chosen[v.name] then t[#t+1]=v.name end end
        return table.concat(t,", ")
    end
    text(18,58,562,function()
        if owner~=cfg() then reset() name:SetText("") end
        for i,p in ipairs(pages) do for _,v in ipairs(p) do v:SetShown(i==step) end end
        return step.." / 5    "..({"Playstyle","Class tracking","Display","Reminders","Review and save"})[step]
    end,"GameFontNormal")
    put(1,cycle(18,110,562,"Playstyle",get,"play",{"Leveling","Dungeon","Raid","PvP","Custom"},"Leveling"))
    put(1,text(18,169,557,function()
        local class,token=UnitClass("player")
        return class.."    Level "..(plain(UnitLevel("player")) or "?").."\n\n"..(classTips[token] or "Choose your effects in the library.").."\n\nFinishing creates a new named loadout. Existing sets and buff assignments stay intact."
    end))
    put(1,text(18,335,559,function()
        local t={}
        for _,r in ipairs(R.BagMatches("")) do if r.rank==1 and #t<3 then t[#t+1]=r.name.." x"..(r.count or "?") end end
        return "Class supplies in bags    "..(#t>0 and table.concat(t,", ") or "No suggested items found")
    end))
    for i=1,14 do
        local btn
        btn=put(2,b(18+(i-1)%2*287,102+math.floor((i-1)/2)*39,275,function()
            local v=list[i] btn:SetShown(step==2 and v~=nil)
            return v and (state.chosen[v.name] and "|cff92e2abOn|r  " or "+  ").."|T"..v.icon..":18:18|t "..v.name or ""
        end,function()
            local v=list[i] if not v then return end
            local on=not state.chosen[v.name]
            if on and R.Family(v) then
                for _,other in ipairs(list) do if R.Family(v)==R.Family(other) then state.chosen[other.name]=nil end end
            end
            state.chosen[v.name]=on
        end))
    end
    put(2,text(18,392,562,"Suggestions use your spellbook and equipped items. Add received buffs later in Library."))
    put(3,cycle(18,110,561,"Layout",get,"layout",styles,"Compact"))
    local preview=put(3,CreateFrame("Frame",nil,f))
    preview:SetPoint("TOPLEFT",18,-177) preview:SetSize(562,180)
    local samples={}
    for i=1,3 do
        local h=CreateFrame("Frame",nil,preview)
        h.icon=h:CreateTexture(nil,"ARTWORK") h.icon:SetPoint("TOPLEFT")
        h.label=h:CreateFontString(nil,"OVERLAY","GameFontHighlight") h.label:SetPoint("LEFT",h.icon,"RIGHT",8,0)
        h.time=h:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
        h.bar=CreateFrame("StatusBar",nil,h) h.bar:SetPoint("BOTTOMLEFT",0,0)
        h.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8") h.bar:SetStatusBarColor(.4,.85,.65,.9) h.bar:SetMinMaxValues(0,300)
        h.cd=CreateFrame("Cooldown",nil,h,"CooldownFrameTemplate") h.cd:SetAllPoints(h.icon) h.cd:SetHideCountdownNumbers(true)
        samples[i]=h
    end
    put(3,text(18,372,560,function()
        if step~=3 then return "" end
        local layout=state.layout
        local icons=layout=="Micro" or layout=="Icons" or layout=="Classic" or layout=="Radial"
        local horizontal=icons or layout=="Grid" or layout=="Horizontal"
        local size=layout=="Micro" and 24 or layout=="Classic" and 36 or 30
        local count=0
        for _,v in ipairs(list) do
            if state.chosen[v.name] and count<3 then
                local h=samples[count+1]
                local width=icons and size or horizontal and 175 or 415
                h:SetSize(width,42) h:ClearAllPoints()
                h:SetPoint("TOPLEFT",horizontal and count*(width+10) or 0,horizontal and 0 or -count*53)
                h.icon:SetSize(size,size) h.icon:SetTexture(v.icon)
                h.label:SetText(v.name) h.label:SetWidth(math.max(1,width-99)) h.label:SetWordWrap(false) h.label:SetShown(not icons)
                h.time:ClearAllPoints()
                local left=260-90*count-GetTime()%30
                if icons then h.time:SetPoint("TOP",h.icon,"BOTTOM",0,-2) else h.time:SetPoint("TOPRIGHT",0,-8) end
                h.time:SetText(R.Countdown(left))
                h.bar:SetSize(width,layout=="Progress" and 9 or 3) h.bar:SetValue(left) h.bar:SetShown(not icons)
                h.cd:SetShown(layout=="Radial")
                if layout=="Radial" then h.cd:SetCooldown(math.max(0,GetTime()+left-300),300) end
                h:Show() count=count+1
            end
        end
        for i=count+1,3 do samples[i]:Hide() end
        local target=({Leveling="solo",Dungeon="party",Raid="raid"})[state.play] or "all"
        return "Preview for "..target.." layouts. Other layouts stay unchanged."
    end))
    put(4,cycle(18,110,561,"Reminders",get,"alert",{"Quiet","Balanced","Detailed"},"Balanced"))
    put(4,text(18,177,561,"Quiet keeps timers silent. Balanced uses local chat with a one-minute warning and a 90-second cooldown. Detailed warns at five minutes with a 30-second cooldown. No messages go to other players."))
    local wm=R.WellMet.WM
    if wm then
        put(4,b(18,288,274,function() return "Buff key   "..(GetBindingKey(R.WellMet.CLICK_ACTION) or "Bind now") end,function() wm:OpenKeyBindings() end))
        put(4,text(18,336,562,"Optional. Choose a key in Key Bindings, then return here. You can also bind it later."))
    else
        put(4,text(18,287,562,"Tracking works without a buff key on this class."))
    end
    put(5,text(18,107,562,function()
        return state.play.."    /    "..state.layout.."    /    "..state.alert.."\n\n"..selection()
    end))
    put(5,text(18,252,560,"Name your set. Saving turns tracking on and auto-switching off."))
    text(18,439,562,function() return msg end,"GameFontNormal")
    b(18,480,170,"Back",function() step=math.max(1,step-1) msg="" end)
    b(199,480,186,"Start over",function() reset() name:SetText("") end)
    b(396,480,186,function() return step==5 and "Save and activate" or "Next" end,function()
        if step==2 and selection()=="" then msg="Choose at least one effect." return end
        if step<5 then
            step=step+1 msg=""
            if step==5 and name:GetText()=="" then
                local base=state.play.." "..(select(2,UnitClass("player")) or "Set")
                local n,suffix=base,2
                while R.Kits()[n] do n=base.." "..suffix suffix=suffix+1 end
                name:SetText(n)
            end
            return
        end
        if R.StartTemplate(name:GetText(),state,list) then
            name:ClearFocus() owner=nil R.OpenOptionsWindow("home")
        else msg="Enter an unused name. Save outside combat and safe mode." end
    end)
    b(18,536,275,"Existing profiles",open("compare"))
    b(306,536,276,"Advanced setup",function() R.OpenOptionsWindow("guide11") end)
end

R.SuitePage("setup","Guided setup",7.1,600,R.Wizard11)

local thanks={
    ROGUE="Much appreciated! Back to the shadows.",WARRIOR="Thanks! Ready for battle.",
    PRIEST="Bless you for the buff!",MAGE="Thanks for the magic!",DRUID="Nature smiles on you. Thanks!",
    SHAMAN="The elements thank you!",PALADIN="Light be with you. Thanks!",HUNTER="Thanks from me and my pet!",
    WARLOCK="Thanks! Even my demon appreciates it."
}
function R.ThemeReply()
    return thanks[select(2,UnitClass("player"))] or "Thanks for the buff!"
end
local dndUntil=0
function R.PausedThanks() return GetTime()<dndUntil end
function R.ThanksTools(text,b,cycle)
    cycle(18,889,276,"Class fallback",cfg,"classReply11",{false,true},false)
    cycle(306,889,277,"Duplicate guard",cfg,"dedupe11",{false,true},true)
    b(18,933,276,"Pause thanks 15 min",function() dndUntil=GetTime()+900 R.epoch=R.epoch+1 end)
    b(306,933,277,"Resume temporary pause",function() dndUntil=0 R.epoch=R.epoch+1 end)
    text(18,985,564,function()
        return (R.PausedThanks() and "Paused for "..R.Countdown(dndUntil-GetTime()) or "No temporary pause").."    /    Sample    "..R.ThemeReply()
    end)
    text(18,1046,564,"Class phrases require Custom replies and apply when no saved phrase matches. Duplicate guard enforces a minimum 10 seconds between thank-yous to the same player.")
end
local function favorites() return map(R.Character() or cfg(),"providers11") end
function R.HistoryTools(f,text,b,cycle,filtered,index)
    cycle(18,414,277,"Favorites only",cfg,"favoriteOnly11",{false,true},false)
    b(306,414,277,"Message settings",open("etiquette"))
    local units,stamp={},-100
    local function lookup()
        if GetTime()-stamp<1 or InCombatLockdown() then return end
        stamp=GetTime() wipe(units)
        local function add(u)
            local id=plain(UnitGUID(u)) if id then units[id]=u end
        end
        add("target") add("player")
        for j=1,GetNumGroupMembers() do add((IsInRaid() and "raid" or "party")..j) end
    end
    for i=1,10 do
        local p=f:CreateTexture(nil,"ARTWORK") p:SetPoint("TOPLEFT",18,-148-i*23) p:SetSize(20,20)
        local star
        star=b(552,143+i*23,32,function()
            local r=filtered[index()+i]
            star:SetShown(r~=nil) p:Hide()
            if not r then return "" end
            if not InCombatLockdown() then
                lookup()
                local u=units[r.guid]
                if u and plain(UnitGUID(u))==r.guid then SetPortraitTexture(p,u) p:Show()
                else
                    local spell=C_Spell.GetSpellInfo(r.id or r.spell)
                    p:SetTexture(spell and spell.iconID or 134400) p:Show()
                end
            end
            return favorites()[r.guid] and "|cffffd16a*|r" or "+"
        end,function()
            local r=filtered[index()+i]
            if r and r.guid then local t=favorites() t[r.guid]=not t[r.guid] or nil end
        end)
        star:SetHeight(22)
    end
    text(18,466,560,"Click + to favorite a provider. A buff icon replaces the portrait when the provider is unavailable. Favorites never bypass your message rules.")
end
function R.ShowProvider(r)
    return not cfg().favoriteOnly11 or favorites()[r.guid]
end
