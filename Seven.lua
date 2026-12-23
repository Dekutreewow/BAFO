local _,R=...
local W,N=R.WellMet.WM,R.WellMet
local cfg,map,plain=R.Config,R.Map,R.PlainValue
local function open(id) return function() R.OpenOptionsWindow(id) end end
local function slot(off) return off and INVSLOT_OFFHAND or INVSLOT_MAINHAND end
local function hand(off) return off and "Off hand" or "Main hand" end
local function item(off) return {name=hand(off).." enhancement",weapon=true,off=off,icon=off and 132303 or 135274} end
local function accessible() return not InCombatLockdown() and not R.SafeMode() and not C_Secrets.ShouldAurasBeSecret() end
local function spell(v) return C_Spell.GetSpellInfo(v.id or v.name) end
function R.Learned(v)
    if v.weapon then return R.Weapon(v.off).eligible==true end
    local info=spell(v)
    return info and C_SpellBook and plain(C_SpellBook.IsSpellKnown(info.spellID)) or false
end
function R.Applicable(v,u,p)
    if v.weapon or v.pet or p.scope=="Self" then return u=="player" or UnitIsUnit and plain(UnitIsUnit(u,"player")) end
    local class=plain(select(2,UnitClass(u)))
    if not class then return true end
    if (not p.scope or p.scope=="Auto") and v.classes and next(v.classes) and not v.classes[class] then return false end
    if p.scope=="My class" and class~=select(2,UnitClass("player")) then return false end
    if p.scope=="Mana" and (class=="ROGUE" or class=="WARRIOR") then return false end
    return not v.owner or class==v.owner
end
local function describe(id)
    if not id then return end
    local names=map(cfg(),"enchantNames")
    if type(names[id])=="string" and not names[id]:find("[|%c]") then return names[id] end
    local linked=R.LinkedName and R.LinkedName(id)
    if linked then return linked end
    if R.PoisonName and R.PoisonName(id) then return R.PoisonName(id) end
    local def=N.CasterData.SHAMAN
    for _,b in pairs(def and def.buffs or {}) do if b.imbueIDs and b.imbueIDs[id] then return b.name end end
end
function R.Weapon(off)
    local w={state="Unknown",reason="Restricted"}
    if not accessible() or not GetInventoryItemID then return w end
    local index=slot(off)
    local gear=GetInventoryItemID("player",index)
    if issecretvalue(gear) then return w end
    if R.Swapping and R.Swapping(index) then w.reason="Checking swap" return w end
    if not gear then w.reason="Empty slot" return w end
    w.gear=gear
    if C_Item and C_Item.GetItemInfoInstant then
        local equip=plain(select(4,C_Item.GetItemInfoInstant(gear)))
        if not equip or equip=="" then w.reason="Checking equipment" return w end
        if equip~="INVTYPE_WEAPON" and equip~="INVTYPE_WEAPONMAINHAND" and equip~="INVTYPE_WEAPONOFFHAND" and equip~="INVTYPE_2HWEAPON" then
            w.reason="Not a melee weapon" w.eligible=false return w
        end
    end
    w.eligible=true
    local types=Enum and Enum.ItemEnchantType
    local api=C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo
    local temp
    if api then temp=api(index) end
    if issecretvalue(temp) or temp and issecrettable(temp) then return w end
    if temp and issecretvalue(temp.enchantID) then return w end
    if api and not temp then w.state="Missing" w.reason=nil return w end
    local list=C_Item and C_Item.GetWeaponEnchantInfo and Enum and Enum.WeaponSlot and C_Item.GetWeaponEnchantInfo(off and Enum.WeaponSlot.OffHand or Enum.WeaponSlot.MainHand)
    if issecretvalue(list) or list and issecrettable(list) then return w end
    if not list and not temp then w.reason="Unavailable" return w end
    local chosen
    for _,v in pairs(list or {}) do
        if issecretvalue(v) or issecrettable(v) or issecretvalue(v.enchantID) or issecretvalue(v.hasEnchant) or issecretvalue(v.enchantType) then return w end
        if v.hasEnchant and (not types or v.enchantType==types.Temporary or v.enchantType==types.Imbue)
            and (not temp or plain(v.enchantID)==plain(temp.enchantID)) then
            chosen=v
            if types and v.enchantType==types.Imbue then break end
        end
    end
    w.reason=nil
    if not chosen and not temp then w.state="Missing" return w end
    chosen=chosen or {}
    w.state="Active"
    w.id=temp and plain(temp.enchantID) or plain(chosen.enchantID)
    w.icon=plain(chosen.enchantIconID)
    if w.icon==0 then w.icon=nil end
    w.name=describe(w.id) or (types and chosen.enchantType==types.Imbue and "Imbue" or "Enhancement")..(w.id and " #"..w.id or "")
    local ms=temp and plain(temp.remainingTimeMs) or plain(chosen.timeLeft)
    if ms and ms>0 and (not temp or plain(temp.hasExpirationTime)) then w.left=ms/1000 end
    local charges=temp and plain(temp.chargesRemaining) or plain(chosen.charges)
    if charges and charges>0 then w.charges=charges end
    w.preferred=R.Expected(off,gear)
    w.mismatch=w.id and w.preferred and w.id~=w.preferred
    local limit=tonumber(R.Kit().chargeLimit) or 5
    w.low=w.charges and w.charges<=limit
    if R.ChargeEstimate then w.estimate=R.ChargeEstimate(off,w,GetTime()) end
    return w
end
function R.PersonalState(v,p)
    local state,left,duration,who,reason,w,stacks,permanent=R.ReadAura("player",v)
    if state=="Active" then
        if w and w.mismatch then state="Mismatch" elseif w and w.low then state="Low charges" elseif R.WarnAt(p,left,duration,v.weapon) then state="Expiring" end
    end
    local combatEffect=v.name=="Slice and Dice" or v.name=="Bestial Wrath" or v.name=="Mend Pet"
    local paused=w and (w.eligible==false or reason=="Empty slot")
    if combatEffect then
        if state=="Expiring" then state="Active" end
        if state~="Active" then paused=true reason="Combat effect" state="Unknown" end
    end
    return {v=v,state=state,combatEffect=combatEffect,paused=paused,left=left,duration=duration,who=who,reason=reason,w=w,stacks=stacks,permanent=permanent}
end
local colors={Mismatch="|cffff9166",["Low charges"]="|cffffa94c",Active="|cff83e6ad",Expiring="|cffffd16a",Missing="|cffff9966",Unknown="|cffcccccc"}
local function summary(x)
    local w=x.w
    local tag=x.state=="Mismatch" and "Wrong effect  " or x.state=="Low charges" and "Low  " or x.state=="Expiring" and "! " or ""
    if cfg().clearStatus12 then return x.state..(x.left and "  "..R.Countdown(x.left) or "") end
    return colors[x.state]..tag..(x.reason or x.left and R.Countdown(x.left) or x.state)..(w and w.charges and "   "..w.charges.." charges" or "").."|r"
end
local function art(v) return "|T"..(v.icon or 134400)..":21:21|t " end
R.EffectSummary=summary
local function input(f,x,y,width)
    local e=CreateFrame("EditBox",nil,f,"InputBoxTemplate")
    e:SetPoint("TOPLEFT",x,-y) e:SetSize(width,30) e:SetAutoFocus(false)
    e:SetScript("OnEscapePressed",function() e:ClearFocus() end)
    return e
end
local function supply(off)
    local id=tonumber(R.Kit()[off and "offSupply" or "mainSupply"])
    if not id or not C_Item or not C_Item.GetItemCount or not accessible() then return end
    local n=plain(C_Item.GetItemCount(id))
    if n then return (n<=(tonumber(R.Kit().stockLimit) or 2) and "|cffff9966Low stock   " or "|cff83e6adStock   ")..n.."   #"..id.."|r" end
end
R.SupplyText=supply
R.ExtraKeywords.weapons="poison oils stones charges imbue supplies off hand"
R.SuitePage("weapons","Smart Weapon Tracker",1.035,773,function(f,text,b,cycle)
    for i=1,2 do
        local off=i==2
        local y=55+(i-1)*205
        local v=item(off)
        local inputOwner
        local function pref() return map(R.ReminderBook(),v.name) end
        local x
        text(18,y,565,function()
            x=R.PersonalState(v,pref())
            return art(x.w and x.w.icon and x.w or v)..hand(off).."    "..(x.w and x.w.name or "").."    "..(not pref().enabled and x.state=="Missing" and "Not tracked" or summary(x))
        end,"GameFontNormal")
        cycle(18,y+34,176,"Track hand",pref,"enabled",{false,true},false,function()
            R.EnableEffect(v,pref().enabled) R.RefreshTracker()
        end)
        cycle(202,y+34,180,"Warn at",pref,"threshold",{1,2,3,5,10,15,20,30,45,60,90},5,R.RefreshTracker)
        cycle(390,y+34,190,"Alert",pref,"sound",{"Off","Chat","Buff","Thunder","Speech"},"Off")
        cycle(18,y+158,190,"Unit",pref,"unit",{"Minutes","Seconds"},"Minutes",R.RefreshTracker)
        local label=input(f,26,y+78,186)
        label:SetMaxLetters(34)
        b(222,y+78,174,"Name effect",function()
            local name=label:GetText()
            local w=R.Weapon(off)
            if inputOwner==R.Kit() and x and x.w and w.id and x.w.id==w.id and not name:find("[|%c]") then
                map(cfg(),"enchantNames")[w.id]=name~="" and name or nil
                label:SetText("") label:ClearFocus() R.ResetAuraCache()
            end
        end)
        text(404,y+85,182,function() return supply(off) or "Stock check off" end)
        text(222,y+165,355,function() return x and x.w and x.w.id and "Enchant ID    "..x.w.id or "No readable effect ID" end)
        local e=input(f,26,y+120,186)
        e:SetNumeric(true) e:SetMaxLetters(8)
        text(18,0,1,function()
            if inputOwner~=R.Kit() then
                inputOwner=R.Kit() e:SetText("") label:SetText("") e:ClearFocus() label:ClearFocus()
            end
            return ""
        end)
        b(222,y+120,174,"Supply item ID",function()
            if inputOwner~=R.Kit() then return end
            local id=tonumber(e:GetText())
            R.Kit()[off and "offSupply" or "mainSupply"]=id and id>0 and id or nil
            e:SetText("") e:ClearFocus()
        end)
        b(404,y+120,176,"Inspect weapon",function()
            GameTooltip:SetOwner(f,"ANCHOR_RIGHT") GameTooltip:SetInventoryItem("player",slot(off)) GameTooltip:Show()
        end):HookScript("OnLeave",function() GameTooltip:Hide() end)
    end
    cycle(18,457,278,"Low charges",R.Kit,"chargeLimit",{0,1,2,3,5,10,15,20},5,R.RefreshTracker)
    cycle(305,457,278,"Low stock",R.Kit,"stockLimit",{0,1,2,3,5,10},2)
    text(18,510,561,"Inspect the weapon to check an unknown effect. Give its enchant ID a local name in the first box. Enter a consumable item ID in the second box for bag counts. Submit a blank value to clear either setting. Zero charges may mean the effect has no charge limit.")
    b(18,622,270,"Personal tracker",open("tracker"))
    b(305,622,270,"Floating HUD",open("hudstyle"))
    b(18,664,270,"Poison preferences",open("poisons"))
    b(305,664,270,"Personal loadouts",open("loadouts"))
end)
local function preferences(v) return map(R.ReminderBook(),v.name) end
local function flagged(v) local p=R.ReminderBook()[v.name] return type(p)=="table" and p.enabled end
local function starters()
    local out,byName={},{}
    for _,v in ipairs(R.Catalog()) do byName[v.name]=v end
    for _,name in ipairs(R.ClassSuggestions()) do
        local v=byName[name]
        if v and R.Learned(v) then out[#out+1]=v end
    end
    return out
end
local function batch(list,on)
    if R.SafeMode() or InCombatLockdown() then return end
    for _,v in ipairs(list) do R.EnableEffect(v,on) end
    if on and #list>0 then cfg().personal=true end
    R.RefreshTracker()
end
local function starterChoices()
    local choices,seen={},{}
    for _,v in ipairs(starters()) do
        local name=v.name
        local key=name:match("^Aspect") or name:match("^Blessing") or name:match("^Seal") or name:match("Aura$") or name:match("Form$") or
            (name:find("Armor") or name=="Demon Skin") and "Armor" or
            (name=="Water Shield" or name=="Earth Shield" or name=="Lightning Shield") and "Shield" or name
        if not seen[key] then seen[key]=true choices[#choices+1]=v end
    end
    return choices
end
function R.StarterSet() batch(starterChoices(),true) end
function R.MakeClassProfile()
    if not accessible() then return "Available outside combat and safe mode." end
    local db=R.TFTB.db
    local class,token=UnitClass("player")
    local name="BAFO "..(class or token or "Personal")
    if db.profiles[name] then return name.." already exists. Use Profiles to select it." end
    local copy=R.CopyInto({},db.profile)
    if W and W.db then copy.bafoHelper=R.CopyInto({},W.db) end
    local c=map(copy,"bafo")
    local chosen=starterChoices()
    local set={}
    for _,v in ipairs(chosen) do set[v.name]={enabled=true,threshold=v.weapon and 3 or 5,unit="Minutes",sound="Off"} end
    c.reminderBooks={Default=set}
    c.personal=#chosen>0 c.reminderSet="Default" c.autoSet=false
    c.splitWeapons=token=="ROGUE" or token=="SHAMAN"
    c.personalLayout="Timers" c.personalMissing=false
    db.profiles[name]=copy
    return name.." created with "..#chosen.." effects. Open Profiles to select it."
end
local function remember(v)
    local recent=map(cfg(),"lastTracked")
    for i=#recent,1,-1 do if recent[i]==v.name then table.remove(recent,i) end end
    table.insert(recent,1,v.name) recent[13]=nil
end
R.RememberTracking=remember
local function group(v)
    if v.weapon then return "Weapons" end
    if v.category=="Elixir" or v.category=="Flask" or v.category=="Food" then return "Consumables" end
    if v.name:find("Blessing") then return "Blessings" end
    if v.category=="World" or v.category=="Custom" then return v.category end
    if v.name:find("Shield") or v.name:find("Armor") or v.name:find("Barrier") or v.name:find("Protection") then return "Defensive" end
    return "Class buffs"
end
function R.LibraryList(filter,q)
    local out,idx={},{}
    local stars=map(cfg(),"buffStars")
    for i,name in ipairs(map(cfg(),"lastTracked")) do idx[name]=i end
    local query=type(q)=="string" and q:lower() or ""
    local source=filter=="Suggested" and starters() or R.Catalog()
    for _,v in ipairs(source) do
        local ok=filter=="All" or filter=="Suggested" or filter==group(v) or filter=="Favorites" and stars[v.name]
            or filter=="Recent" and idx[v.name] or filter=="Tracked" and flagged(v)
            or filter=="Learned" and not v.weapon and R.Learned(v)
            or filter=="Active" and R.ReadAura("player",v)=="Active"
        if ok and (query=="" or v.name:lower():find(query,1,true) or tonumber(query) and (v.id==tonumber(query) or (spell(v) or {}).spellID==tonumber(query))) then
            out[#out+1]=v
        end
    end
    if filter=="Recent" then table.sort(out,function(a,b) return idx[a.name]<idx[b.name] end) end
    return out
end
R.ExtraKeywords.library="aura spell ID favorites suggested learn search starter tracking"
R.SuitePage("library","Visual Buff Library",1.03,696,function(f,text,b,cycle)
    local opt={filter="All"}
    local query=input(f,27,56,268)
    local offset,list,selected=0,{},nil
    local fields={}
    local function reset() offset=0 selected=nil end
    query:SetMaxLetters(80)
    query:HookScript("OnTextChanged",function() reset() f.refresh() end)
    cycle(308,56,276,"View",function() return opt end,"filter",{"All","Suggested","Tracked","Favorites","Recent","Learned","Active","Class buffs","Blessings","Weapons","Consumables","World","Defensive","Custom"},"All",reset)
    text(18,98,565,function()
        list=R.LibraryList(opt.filter,query:GetText())
        if offset>=#list then offset=0 end
        local found=false
        for _,v in ipairs(list) do if selected and v.name==selected.name then selected=v found=true break end end
        if not found then selected=list[1] end
        for _,control in ipairs(fields) do control:SetShown(selected~=nil) end
        return "Search by name or spell ID     "..(#list>0 and offset+1 or 0).."-"..math.min(offset+8,#list).." of "..#list
    end)
    for i=1,8 do
        local y=128+36*(i-1)
        local function row() return list[offset+i] end
        local function cell(x,width,label,click)
            local btn
            btn=b(x,y,width,function()
                local v=row()
                btn:SetShown(v~=nil)
                return v and label(v) or ""
            end,function() local v=row() if v then selected=v click(v) end end)
            btn:HookScript("OnLeave",function() GameTooltip:Hide() end)
            return btn
        end
        cell(18,39,function(v) return map(cfg(),"buffStars")[v.name] and "|cffffd16a*|r" or "+" end,function(v)
            local t=map(cfg(),"buffStars") t[v.name]=not t[v.name]
        end)
        cell(62,294,function(v) return art(v)..v.name end,function() end):HookScript("OnEnter",function(self)
            local v=row()
            if not v or not accessible() then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            local info=not v.weapon and spell(v)
            if info and info.spellID then GameTooltip:SetSpellByID(info.spellID) else GameTooltip:SetText(v.name) end
            GameTooltip:AddLine(group(v).."   /   "..v.category,1,.85,.45)
            GameTooltip:Show()
        end)
        cell(362,108,function(v) return flagged(v) and "|cff83e6adTracked|r" or "Track" end,R.ToggleTracked)
        cell(476,108,function(v) return preferences(v).raid and "Raid [+]" or "Raid [-]" end,function(v)
            local p=preferences(v) p.raid=not p.raid R.ClearReady()
        end)
    end
    b(18,421,89,"Prev",function() offset=math.max(0,offset-8) end)
    b(113,421,89,"Next",function() if offset+8<#list then offset=offset+8 end end)
    b(208,421,180,"Track results",function() batch(list,true) end)
    b(394,421,190,"Untrack results",function() batch(list,false) end)
    text(18,465,563,function()
        if not selected then return "Select a name for warning settings. Use + to favorite. Bulk actions affect all filtered pages in this set." end
        return selected.name.."    "..summary(R.PersonalState(selected,preferences(selected))).."    "..group(selected)
    end,"GameFontNormal")
    local function pref() return selected and preferences(selected) end
    fields[1]=cycle(18,518,175,"Warn",pref,"threshold",{1,2,3,5,10,15,30,45,60,90},5,R.RefreshTracker)
    fields[2]=cycle(199,518,184,"Unit",pref,"unit",function() return R.WarningUnits(selected and selected.weapon,pref()) end,"Minutes",R.RefreshTracker)
    fields[3]=cycle(389,518,195,"Alert",pref,"sound",{"Off","Chat","Buff","Thunder","Speech"},"Off")
    fields[4]=cycle(18,560,270,"Check",pref,"scope",{"Auto","All","Mana","My class","Self"},"Auto",R.ClearReady)
    b(300,560,284,"Track class suggestions",R.StarterSet)
    b(18,607,270,"Add custom aura / ID",open("tracker"))
    b(300,607,284,"Weapons",open("weapons"))
    f:HookScript("OnLeave",function() GameTooltip:Hide() end)
end)
local defaults={"Readiness","Attention","Weapons","My buffs","Assistant","Recent"}
local function layout()
    local c=R.Character() or cfg()
    local d=map(c,"dashboard7")
    local order=map(d,"order")
    local allowed={}
    for _,name in ipairs(defaults) do allowed[name]=true end
    local valid=#order==#defaults
    for _,name in ipairs(order) do if not allowed[name] then valid=false break end allowed[name]=nil end
    if not valid then d.order=R.CopyInto({},defaults) end
    map(d,"hidden") map(d,"closed")
    return d
end
local function swap(a,b)
    if InCombatLockdown() then return end
    local t=layout().order
    t[a],t[b]=t[b],t[a]
end
function R.PersonalSummary()
    local set=R.ReminderBook()
    local all,ok,urgent,unknown,paused={},0,{},0,0
    for _,v in ipairs(R.Catalog()) do
        if flagged(v) then
            local x=R.PersonalState(v,set[v.name])
            all[#all+1]=x
            if x.paused then paused=paused+1
            elseif x.state=="Active" then ok=ok+1
            else
                if x.state=="Unknown" then unknown=unknown+1 end
                urgent[#urgent+1]=x
            end
        end
    end
    local rank={Missing=1,Mismatch=1,["Low charges"]=2,Expiring=2,Unknown=3,Active=4}
    local function order(a,b)
        if rank[a.state]~=rank[b.state] then return rank[a.state]<rank[b.state] end
        if a.left~=b.left then return (a.left or math.huge)<(b.left or math.huge) end
        return a.v.name<b.v.name
    end
    table.sort(urgent,order)
    table.sort(all,function(a,b)
        local l,r=R.EffectRank(a.v.name),R.EffectRank(b.v.name)
        if l~=r then return l<r end
        return order(a,b)
    end)
    return all,ok,urgent,#all-unknown-paused,unknown
end
local function links(b,y,items)
    for i,v in ipairs(items) do b(18+(i-1)*144,y,138,v[1],open(v[2])) end
end
function R.Home7(f,text,b)
    local cards,drag={},nil
    local function link(id) R.OpenOptionsWindow(id) end
    local portrait=f:CreateTexture(nil,"ARTWORK")
    portrait:SetSize(34,34) portrait:SetPoint("TOPLEFT",18,-40) SetPortraitTexture(portrait,"player")
    text(63,51,518,function()
        return (plain(UnitName("player")) or "Player").."   /   "..(plain(UnitClass("player")) or "").."   /   "..(plain(UnitLevel("player")) or "").."     "..R.Place().."   /   "..R.TFTB.db:GetCurrentProfile().."   /   "..R.MuteText()
    end,"GameFontNormal")
    if W and not W.caster.selfOnly then
        links(b,81,{{"Self","self"},{"Party / Raid","party"},{"Others","others"},{"Buff Manager","manager"}})
    else
        links(b,81,{{"Self","self"},{"Weapons","weapons"},{"Supplies","supplies"},{"Readiness","center"}})
    end
    local draft,owner,choices,buttons={},nil,{},{}
    local choosing=false
    local setup=b(18,119,181,"Quick setup",function() if #R.PersonalSummary()==0 then link("setup") else choosing=not choosing end end)
    local edit=b(209,119,181,"Edit effects",function() link(#R.PersonalSummary()==0 and "practice" or "effects") end)
    local customize
    customize=b(400,119,181,function() local _,n=R.Kit() return n or "Loadouts" end,function()
        R.LoadoutMenu(customize,function(n) R.UseKit(n) f.refresh() end)
    end)
    R.QuickSlots(b)
    local heading=text(18,200,560,"Recommended tracking    /    Select effects to get started","GameFontNormal")
    local function buildChoices()
        choices={}
        local seen={}
        local function offer(v)
            if v and not seen[v.name] and #choices<6 then choices[#choices+1]=v seen[v.name]=true end
        end
        for _,v in ipairs(starterChoices()) do offer(v) end
        for _,name in ipairs({"Well Fed","Power Word: Fortitude","Mark of the Wild","Blessing of Kings"}) do
            for _,v in ipairs(R.Catalog()) do if v.name==name then offer(v) end end
        end
    end
    for i=1,6 do
        buttons[i]=b(18+((i-1)%2)*288,228+math.floor((i-1)/2)*37,276,"",function()
            if owner~=R.ReminderBook() or not choices[i] then return end
            local n=choices[i].name draft[n]=not draft[n]
        end)
    end
    local apply=b(18,344,276,"Enable selected",function()
        if owner~=R.ReminderBook() then return end
        local list={}
        for _,v in ipairs(choices) do if draft[v.name] and (not v.weapon or R.Learned(v)) then list[#list+1]=v end end
        batch(list,true) choosing=false draft={}
    end)
    local shortcut=b(306,344,276,"",function()
        local list={}
        for _,v in ipairs(starterChoices()) do if v.weapon then list[#list+1]=v end end
        if #list>0 then batch(list,true) choosing=false else link("library") end
    end)
    local note=text(18,390,564,"Combat effects pause during combat and never trigger maintenance alerts. Manage incoming buffs in the library.")
    local function onboarding(empty)
        if owner~=R.ReminderBook() then owner=R.ReminderBook() draft={} choosing=false end
        edit:SetText(empty and "Practice" or "Edit effects")
        setup:SetText(empty and "Guided setup" or choosing and "Close setup" or "Quick setup")
        empty=empty or choosing
        heading:SetShown(empty) apply:SetShown(empty) shortcut:SetShown(empty) note:SetShown(empty)
        if empty then buildChoices() end
        local count,hands=0,0
        for i,btn in ipairs(buttons) do
            local v=choices[i]
            btn:SetShown(empty and v~=nil)
            if empty and v then
                if v.weapon then hands=hands+1 end
                btn:SetEnabled(not flagged(v))
                draft[v.name]=not flagged(v) and draft[v.name] or nil
                if draft[v.name] then count=count+1 end
                btn:SetText((flagged(v) and "On " or draft[v.name] and "|cff83e6adON |r" or "+ ")..art(v)..v.name..(v.name=="Slice and Dice" and " (combat)" or ""))
            end
        end
        apply:SetEnabled(count>0) apply:SetText("Enable selected ("..count..")")
        shortcut:SetText(hands==2 and "Track both weapons" or hands==1 and "Track equipped weapon" or "Browse buff library")
        return empty and 440 or 198
    end
    local function update()
        local d=layout()
        local all,ok,urgent,known,unknown=R.PersonalSummary()
        R.Prioritize(urgent)
        local data={Readiness={},Attention={},Weapons={},["My buffs"]={},Assistant={},Recent={}}
        local function add(key,value,id,click) table.insert(data[key],{value,id,click}) end
        add("Readiness",known>0 and ("%d%% ready   %d / %d"):format(ok*100/known,ok,known) or unknown>0 and "No readable effects" or #all>0 and "No eligible effects" or "Choose your buffs","alerts")
        add("Readiness",unknown>0 and unknown.." unknown (excluded)" or cfg().personal and "Tracker on" or "Tracker off","tracker")
        add("Readiness","Supplies and shopping","supplies")
        local function row(x) return art(x.v)..x.v.name.."  "..summary(x) end
        for i=1,3 do
            local x=urgent[i]
            if x then add("Attention",row(x),"effects",x.v) end
            local tracked=all[i]
            if tracked then add("My buffs",row(tracked),"library",tracked.v) end
            local r=R.history[i]
            if r then add("Recent",r.name.."   "..r.spell,"history") end
        end
        for i=1,2 do
            local v=item(i==2)
            local x=R.PersonalState(v,preferences(v))
            add("Weapons",art(x.w and x.w.icon and x.w or v)..hand(v.off).."   "..(x.paused and x.reason or not flagged(v) and "Not tracked" or summary(x)),"weapons")
            local stock=not x.paused and supply(v.off)
            if stock and stock:find("Low stock") then table.insert(data.Attention,{hand(v.off).."  "..stock,"weapons"}) end
        end
        add("Weapons","Names and supplies","weapons")
        if R.StockWarnings and #R.StockWarnings()>0 then add("Attention","Shopping list","supplies") end
        if #urgent>0 or #data.Attention>0 then table.insert(data.Attention,1,{"Warnings and causes","alerts"}) end
        if #data.Attention==0 then add("Attention",#all>0 and "No warnings" or "No tracked effects","library") end
        if #data.Recent==0 then add("Recent","Open buff history","history") end
        if #all<3 then
            for _,v in ipairs(starters()) do
                if #data["My buffs"]>=3 then break end
                if not flagged(v) then add("My buffs",art(v).."+ "..v.name,"library",v) end
            end
        end
        if #data["My buffs"]==0 then add("My buffs","Browse suggestions","library") end
        if W then
            local brief=R.ReadBrief()
            local nextCast=brief and brief.q and brief.q[1]
            add("Assistant",brief and brief.title or "Prediction paused","assistant")
            if nextCast then
                add("Assistant",nextCast.cand.name or nextCast.cand.unit,"assistant")
                add("Assistant",R.CastReason(nextCast),"strategy")
            end
        end
        local start=onboarding(#all==0)
        local heights={start,start}
        for i,name in ipairs(d.order) do
            local card=cards[i]
            local show=not d.hidden[name] and (name~="Assistant" or W~=nil) and (#all>0 or name=="Weapons" or name=="Assistant" or name=="Recent" or name=="Attention" and #data.Attention>1)
            local col=heights[1]<=heights[2] and 1 or 2
            local wide=map(d,"wide")[name]
            local x,y=18+(col-1)*288,heights[col]
            if wide then x=18 y=math.max(heights[1],heights[2]) end
            local width=wide and 566 or 278
            local line=card.line
            line:SetWidth(name=="Readiness" and math.max(1,(width-4)*ok/math.max(1,known)) or width-4)
            if name=="Attention" and #urgent>0 then line:SetColorTexture(1,.42,.25,.85)
            elseif name=="Readiness" and #all>0 then line:SetColorTexture(.4,.9,.62,.9)
            else line:SetColorTexture(.84,.66,.36,.55) end
            local n=d.closed[name] and 0 or math.min(d.compact and 2 or 3,#data[name])
            if show then heights[col]=y+41+n*34 if wide then heights[1]=heights[col] heights[2]=heights[col] end end
            for j=0,3 do
                local btn=card[j]
                btn:SetShown(show and j<=n)
                if show and j<=n then
                    btn:SetWidth(width)
                    local label=btn:GetFontString() if label then label:SetWidth(width-24) end
                    btn:ClearAllPoints() btn:SetPoint("TOPLEFT",x,-y-j*34)
                    if j==0 then btn:SetText("|cffffd16a"..name.."   "..(n==0 and "+" or "-").."|r")
                    else
                        btn.dest=data[name][j][2]
                        btn.effect=data[name][j][3]
                        btn.full=data[name][j][1]
                        btn:SetText(btn.full)
                    end
                end
            end
        end
        f.height=math.max(unpack(heights))+10
        f:SetHeight(f.height)
        return ""
    end
    for i=1,#defaults do
        local card={}
        cards[i]=card
        local h=b(18,164,278,"",function()
            local d=layout() local name=d.order[i]
            d.closed[name]=not d.closed[name]
        end)
        if R.Theme.card then R.Theme.card(h,true) end
        card[0]=h
        local line=h:CreateTexture(nil,"ARTWORK")
        line:SetPoint("BOTTOMLEFT",2,1) line:SetHeight(3) card.line=line
        h:HookScript("OnMouseUp",function(_,button)
            if button=="RightButton" and not InCombatLockdown() then
                local d=layout() local key=d.order[i] local wide=map(d,"wide") wide[key]=not wide[key] f.refresh()
            end
        end)
        h:RegisterForDrag("LeftButton")
        h:SetScript("OnDragStart",function() drag=i h:SetAlpha(.5) end)
        h:SetScript("OnDragStop",function()
            h:SetAlpha(1)
            for k,t in ipairs(cards) do
                if drag and t[0]:IsShown() and t[0]:IsMouseOver() then swap(drag,k) break end
            end
            drag=nil f.refresh()
        end)
        for j=1,3 do
            local btn
            btn=b(18,164,278,"",function() if btn.effect and flagged(btn.effect) then R.EditEffect(btn.effect.name) elseif btn.effect then R.ToggleTracked(btn.effect) else link(btn.dest) end end)
            btn:HookScript("OnEnter",function() GameTooltip:SetOwner(btn,"ANCHOR_RIGHT") GameTooltip:SetText(btn.full) if btn.effect then GameTooltip:AddLine(flagged(btn.effect) and "Click to edit alerts and appearance." or "Click to track in this set.") end GameTooltip:Show() end)
            btn:HookScript("OnLeave",function() GameTooltip:Hide() end)
            if R.Theme.card then R.Theme.card(btn,false) end
            card[j]=btn
        end
    end
    text(18,0,1,update)
end
R.SuitePage("dash","Dashboard panels",1.045,590,function(f,text,b,cycle)
    cycle(18,56,277,"Compact cards",layout,"compact",{false,true},false)
    b(306,56,277,"Reset panels",function() (R.Character() or cfg()).dashboard7=nil end)
    for i=1,#defaults do
        local y=105+(i-1)*42
        b(18,y,278,function()
            local d=layout() local name=d.order[i]
            return name..(d.hidden[name] and "   Hidden" or "   Visible")
        end,function()
            local d=layout() local name=d.order[i]
            d.hidden[name]=not d.hidden[name]
        end)
        b(306,y,130,"Up",function() if i>1 then swap(i,i-1) end end)
        b(444,y,139,"Down",function() if i<#defaults then swap(i,i+1) end end)
    end
    text(18,375,564,"Drag a heading to swap cards. Right-click to switch between half and full width. Click to collapse. Choose shortcuts below for this character.")
    R.ShortcutSettings(cycle)
    links(b,465,{{"Overview","home"},{"Full details","details"},{"Edit displays","panels"},{"Backups","archive"}})
end)
R.SuitePage("details","Detailed overview",7.51,744,function(f,text,b,cycle)
    if W then R.Overview(f,text,b) else R.ClassHome(f,text,b,cycle) end
end)
local function refresh() R.RefreshTracker() end
function R.SaveLayout7()
    if InCombatLockdown() then return end
    local c=cfg()
    c.previous7=R.CopyInto({},R.LayoutData(c))
end
function R.RestoreLayout7()
    local c=cfg()
    if InCombatLockdown() or type(c.previous7)~="table" then return "No previous layout." end
    local before=R.LayoutData(c)
    R.LayoutData(c.previous7,true)
    c.previous7=before
    return "Restored. Click again to switch back."
end
R.SuitePage("panels","Floating displays",1.07,722,function(f,text,b,cycle)
    local status=""
    local function option(i,title,key,values,default)
        cycle(18+i%2*289,56+math.floor(i/2)*40,278,title,cfg,key,values or {false,true},default or false,refresh)
    end
    local flow={"Auto","Horizontal","Vertical","Grid"}
    option(0,"Show tracker","personal")
    option(1,"Separate weapons","splitWeapons")
    option(2,"Buffs","personalLayout",{"Timers","Icons"},"Timers")
    option(3,"Weapons","weaponLayout",{"Timers","Icons"},"Timers")
    option(4,"Buff flow","personalFlow",flow,"Auto")
    option(5,"Weapon flow","weaponFlow",flow,"Auto")
    option(6,"Click-through","personalThrough")
    option(7,"Expand icons on hover","expandIcons")
    option(8,"Circular sweeps","personalSweep")
    option(9,"Pulse warnings","personalGlow")
    option(10,"Opacity %","personalAlpha",{25,40,60,75,90,100},100)
    option(11,"Combat pause %","pauseAlpha",{0,20,40,60,80,100},0)
    option(12,"Hide active","personalMissing")
    option(13,"Snap guides","snap")
    b(18,350,277,function() return R.moving and "Finish editing" or "Edit displays" end,R.Position)
    b(307,350,277,"Restore previous layout",function() status=R.RestoreLayout7() end)
    text(18,399,565,function() return status end,"GameFontNormal")
    text(18,436,565,"Edit displays saves a layout backup. Drag panels and type /bafo move to finish. Missing effects come first, then renewals by time. Combat pauses readings. Increase Combat pause to show a pause label. Click-through disables hover and scrolling.")
    links(b,550,{{"Styles","workshop"},{"Library","library"},{"Backups","archive"},{"Sections","sections"}})
    text(18,610,565,"Use Display workshop to change icon size, border color and bar texture. Separate weapons uses its own position and layout.")
end)
local sections={Tracker={personalLayout="Timers",personalFlow="Auto",personalMissing=false,personalGlow=false,personalSweep=false,personalAlpha=100,expandIcons=false,personalThrough=false,pauseAlpha=0},
    Weapons={splitWeapons=false,weaponLayout="Timers",weaponFlow="Auto",chargeLimit=5,stockLimit=2},
    Strategy={minMana=0,roles=false,protect=false,reagents=false,groupSpell=false,economy=false,rebuff=true,priority="Default"}}
local function filter(kind,src)
    assert(type(src)=="table" and sections[kind])
    local out={}
    for k,default in pairs(sections[kind]) do
        local v=src[k]
        if v==nil then v=default end
        assert(type(v)==type(default))
        if type(v)=="number" then assert(v>=0 and v<=100) end
        if type(v)=="string" then assert(#v<=16 and not v:find("[|%c]")) end
        if k:find("Layout$") then assert(v=="Timers" or v=="Icons") end
        if k:find("Flow$") then assert(v=="Auto" or v=="Horizontal" or v=="Vertical" or v=="Grid") end
        out[k]=v
    end
    return out
end
function R.Section7(kind,code)
    assert(not InCombatLockdown())
    local prefix="BAFO7-"..kind.."-"
    if not code then return prefix..C_EncodingUtil.EncodeBase64(C_EncodingUtil.SerializeCBOR(filter(kind,cfg()))) end
    assert(#code<4000 and code:sub(1,#prefix)==prefix)
    local data=filter(kind,C_EncodingUtil.DeserializeCBOR(C_EncodingUtil.DecodeBase64(code:sub(#prefix+1))))
    R.SaveLayout7()
    for k,v in pairs(data) do cfg()[k]=v end
    R.RefreshHUD()
end
R.SuitePage("sections","Share settings",7.52,474,function(f,text,b,cycle)
    local state={kind="Tracker"}
    local status=""
    local e=input(f,26,196,552) e:SetMaxLetters(4000)
    cycle(18,56,277,"Section",function() return state end,"kind",{"Tracker","Weapons","Strategy"},"Tracker")
    text(18,112,560,"Transfer one section between profiles. This includes display or priority preferences. Tracked names, player identities, consumable IDs and chat settings stay local.")
    b(18,250,277,"Export",function() e:SetText(R.Section7(state.kind)) e:SetFocus() e:HighlightText() status="Copy with Ctrl+C." end)
    b(308,250,277,"Apply pasted section",function()
        status=pcall(R.Section7,state.kind,e:GetText()) and "Applied. Use Undo to roll back." or "Check the code and selected section."
    end)
    text(18,309,565,function() return status end)
    b(18,364,277,"Layouts and snapshots",open("archive"))
end)
local function playerLabel(r)
    local c=RAID_CLASS_COLORS and RAID_CLASS_COLORS[r.token]
    local color=c and ("|cff%02x%02x%02x"):format(c.r*255,c.g*255,c.b*255) or "|cffffffff"
    local id=plain(UnitGUID(r.unit))
    local why=id and R.RebuffReason({guid=id,tier=1})
    local value=r.missing>0 and "|cffff936a! "..r.missing or r.unknown>0 and "|cffcccccc? "..r.unknown or r.ok>0 and "|cff83e6adOK" or "|cffcccccc-"
    return color..r.name.."|r "..value.."|r"..(why and " "..why or "")
end
function R.Distribute(report)
    local list,load={},{}
    if not report or not report.roster then return list end
    for _,line in ipairs(report.rows) do
        local candidates,groups={},{}
        for _,r in ipairs(report.roster) do
            local def=N.CasterData[r.token]
            if def and not def.selfOnly and plain(UnitIsConnected(r.unit)) and plain(UnitIsDeadOrGhost(r.unit))==false then
                for _,key in ipairs(def.order) do
                    local buff=def.buffs[key]
                    if not buff.selfOnly and buff.name==line.name then candidates[#candidates+1]=r break end
                end
            end
            if line.missingIds and r.guid and line.missingIds[r.guid] and r.subgroup then groups[r.subgroup]=true end
        end
        for g=1,8 do
            if groups[g] and #candidates>0 then
                local best=candidates[1]
                for _,r in ipairs(candidates) do if (load[r.unit] or 0)<(load[best.unit] or 0) then best=r end end
                load[best.unit]=(load[best.unit] or 0)+1
                list[#list+1]="G"..g.."   "..line.name.."   /   "..best.name
            end
        end
    end
    return list
end
R.SuitePage("raidplan","Raid checklist",2.12,820,function(f,text,b)
    local report,selected,plans,offset=nil,nil,{},0
    local function scan()
        if not accessible() then return end
        report=R.ScanReady() plans=R.Distribute(report) selected=nil offset=0
    end
    b(18,55,136,"Scan",scan)
    b(161,55,136,"Pick buffs",open("library"))
    b(304,55,136,"Forecast",open("center"))
    if W and not W.caster.selfOnly then b(447,55,136,"Assign duties",open("duties")) end
    text(18,101,565,function()
        if report~=R.CurrentReady() or not accessible() then report=nil plans={} selected=nil end
        return report and report.summary or "Scan outside combat. Choose Raid [+] for each effect in Library."
    end,"GameFontNormal")
    text(18,149,565,function()
        if not report or not W then return "Rows show groups.  ! Missing    ? Unknown    OK Covered    - No checks" end
        local d=R.ReadBrief()
        if not d then return "Prediction paused" end
        local reagents=0
        for _,v in ipairs(d.full or {}) do if v.buff.groupCast or v.buff.greater then reagents=reagents+1 end end
        return d.n.." casts   /   "..(d.cost or "?").." mana   /   "..reagents.." reagent casts    "..R.ReagentReport()
    end)
    local matrix={}
    text(18,0,1,function()
        matrix={}
        for _,r in ipairs(report and report.roster or {}) do
            local g=r.subgroup or 1
            matrix[g]=matrix[g] or {}
            table.insert(matrix[g],r)
        end
        return ""
    end)
    for g=1,8 do
        local y=207+(g-1)*34
        text(18,y+7,30,function() return matrix[g] and "G"..g or "" end)
        for i=1,5 do
            local btn,tint
            btn=b(48+(i-1)*108,y,105,function()
                local r=matrix[g] and matrix[g][i]
                btn:SetShown(r~=nil)
                if r then
                    if r.missing>0 then tint:SetColorTexture(1,.27,.12,.22)
                    elseif r.unknown>0 then tint:SetColorTexture(1,.78,.25,.18)
                    elseif r.ok>0 then tint:SetColorTexture(.17,.95,.44,.19)
                    else tint:SetColorTexture(.4,.4,.4,.08) end
                end
                return r and playerLabel(r) or ""
            end,function() selected=matrix[g] and matrix[g][i] end)
            tint=btn:CreateTexture(nil,"ARTWORK") tint:SetAllPoints()
        end
    end
    text(18,493,565,function()
        local r=selected
        if not r then return "! Missing    ? Unknown    OK Covered    - No checks. Click for totals." end
        return playerLabel(r).."    "..r.ok.." active    "..r.missing.." missing    "..r.unknown.." unknown"
    end)
    text(18,540,565,"Suggested coverage by class. Confirm learned spells before assigning.","GameFontNormal")
    for i=1,4 do text(18,554+i*27,565,function() return plans[offset+i] or i==1 and "No suggested assignments." or "" end) end
    b(18,680,136,"Previous",function() offset=math.max(0,offset-4) end)
    b(161,680,136,"Next",function() if offset+4<#plans then offset=offset+4 end end)
    text(18,735,565,"This is a snapshot. Scan again after buffing. Suggestions never send messages or change assignments.")
end)
local help={
    {"Shopping and inventory","Enter an item ID and minimum in Consumables. Auto follows your current instance. Merchant reminders only print locally.","supplies"},
    {"Snooze and reminders","Shift-click a timer to pause it. Use All warnings to review muted effects. Choose Resume all in Reminder rules.","rules"},
    {"Timer groups","Choose effect color, timer size and display group. Drag timers to change their order.","effects"},
    {"Troubleshooting","Select the sanitized performance report and press Ctrl+C. The detailed error log is separate.","performance"},
    {"Bulk assignments","Group casters can preview row, column and drag changes before applying. Check Why skipped for player details.","batch"},
    {"Dashboard","Drag titles to swap panels. Click a heading to collapse it. Customize controls visibility.","dash"},
    {"Poison and weapon charges","Track each hand and set a warning. Inspect the weapon to verify the effect before labeling an unknown enchant ID.","weapons"},
    {"Personal tracker","Select a buff, choose a threshold and set a sound. Hover the timer for its provider.","tracker"},
    {"Library and favorites","Search a spell name or ID. Click + to favorite it or Track to add it to the current set.","library"},
    {"Combat and display editing","Protected readings pause in combat. Use /bafo move to start or finish editing outside combat.","panels"},
    {"Raid and group checks","Mark effects in the Library and scan the group. A question mark means the client cannot verify an effect.","raidplan"},
    {"Profiles and backup","Save a snapshot before changing profiles. Restore creates an inactive copy.","archive"},
    {"Diagnostics and errors","Run module checks. Use /bafo health for recent captured errors.","modules"},
    {"Tutorial and training","Practice uses a simulated roster. Shift-click a cell to practice without casting.","practice"},
    {"Buffs to give","Self, Party/Raid and Others appear for group casters. Shaman has self assignments. Other classes use personal tracking.","home"},
}
R.SuitePage("help7","Search help",7.55,885,function(f,text,b)
    local q=input(f,25,55,550)
    local hits,detail={},nil
    q:HookScript("OnTextChanged",function() detail=nil f.refresh() end)
    text(18,102,560,function()
        local term=q:GetText()
        hits={}
        for _,v in ipairs(help) do
            if (v[1].." "..v[2]):lower():find(type(term)=="string" and term:lower() or "",1,true) then hits[#hits+1]=v end
        end
        return #hits.." topics    Search above and choose a topic below"
    end)
    for i=1,#help do
        local btn
        btn=b(18,135+(i-1)*34,564,function() btn:SetShown(hits[i]~=nil) return hits[i] and hits[i][1] or "" end,function() detail=hits[i] end)
    end
    text(18,665,565,function() return detail and detail[2] or "" end)
    b(18,782,278,"Open topic",function() if detail then R.OpenOptionsWindow(detail[3]) end end)
    b(307,782,275,"What's new",open("news"))
end)
