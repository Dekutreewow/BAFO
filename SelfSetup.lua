local _,R=...
-- WellMet registers its own specialization-aware Self editor for the five buff casters.
local class=select(2,UnitClass("player"))
if R.WellMet.CasterData[class] then return end
local cfg,book=R.Config,R.ReminderBook
local rogue=class=="ROGUE"
local groups={
    WARRIOR={{"Shout","Battle Shout","Commanding Shout"},{"Stance","Battle Stance","Defensive Stance","Berserker Stance"}},
    HUNTER={{"Aspect","Aspect of the Hawk","Aspect of the Monkey","Aspect of the Cheetah","Aspect of the Wild"}},
    WARLOCK={{"Armor","Demon Skin","Demon Armor","Fel Armor"},{"Demon buff","Blood Pact","Fel Intelligence"}},
}
local extras={
    WARRIOR={"Main hand enhancement","Off hand enhancement"},
    WARLOCK={"Soulstone Resurrection"}, HUNTER={"Mend Pet","Bestial Wrath"}, ROGUE={"Slice and Dice"},
}
if not extras[class] then return end
R.easySelf=true
local poisons,byID={},{}
-- Supply item and temporary enchant are separate namespaces. Keep every rank selectable at zero stock.
local function family(name,items,enchants)
    for i,item in ipairs(items) do
        local p={name=name.." "..({"I","II","III","IV","V","VI"})[i],item=item,id=enchants[i]}
        poisons[#poisons+1]=p
        byID[p.id]=p
    end
end
if rogue then
    family("Instant Poison",{6947,6949,6950,8926,8927,8928},{323,324,325,623,624,625})
    family("Crippling Poison",{3775,3776},{22,603})
    family("Deadly Poison",{2892,2893,8984,8985,20844},{7,8,626,627,2630})
    family("Mind-numbing Poison",{5237,6951,9186},{35,23,643})
    family("Wound Poison",{10918,10920,10921,10922},{703,704,705,706})
    function R.PoisonName(id) return byID[id] and byID[id].name end
end
local function refresh()
    R.ResetAuraCache() R.ClearReady() R.DirtyStock() R.RefreshTracker()
end
local function enabled(name)
    local p=book()[name]
    return type(p)=="table" and p.enabled
end
local function set(name,on)
    R.EnableEffect({name=name},on)
end
local function hand(off) return off and "Off hand enhancement" or "Main hand enhancement" end
-- The binding name is shared with WellMet. Its caster module exits before
-- creating the secure button on Rogues. Never change the player's bindings.
local action="CLICK WellMetCast:LeftButton"
local function poisonKey()
    return GetBindingKey(action) or "Unbound"
end
local function nextPoison()
    if InCombatLockdown() then return nil,"Wait until combat ends." end
    if R.SafeMode() or not cfg().personal then return nil,"Enable self reminders outside safe mode." end
    local best,reason,rank
    for i=1,2 do
        local off=i==2
        if enabled(hand(off)) then
            local w=R.Weapon(off)
            local p=byID[R.Expected(off,w.gear)]
            local label=off and "Off hand" or "Main hand"
            if not w.eligible or w.state=="Unknown" then
                reason=reason or label.."  "..(w.reason or "Unavailable")
            elseif not p then
                reason=reason or "Choose a specific poison rank in /bafo self."
            elseif w.state=="Active" and (not w.id or w.id==0) then
                reason=reason or label.."  Unidentified effect. Inspect the weapon first."
            else
                local pref=book()[hand(off)]
                -- Fill bare slots first. An unusually long warning setting should
                -- never cause a freshly coated weapon to be poisoned repeatedly.
                local due=w.left and w.left<=300 and R.WarnAt(pref,w.left,nil,true)
                local priority=w.state=="Missing" and 1 or w.id~=p.id and 2 or (w.low or due) and 3
                if priority and (not rank or priority<rank) then
                    local count=R.PlainValue(C_Item.GetItemCount(p.item))
                    if count and count>0 then
                        rank=priority
                        best={slot=off and INVSLOT_OFFHAND or INVSLOT_MAINHAND,item=p.item,label=label.."  "..p.name}
                    else
                        reason=label.."  "..p.name..(count and " is out of stock." or " stock unavailable.")
                    end
                end
            end
        end
    end
    return best,reason or "No poison application needed."
end
if rogue then
    local ns=R.WellMet
    ns.CLICK_ACTION=action
    _G.BINDING_HEADER_WELLMET="Buff Around and Find Out"
    _G["BINDING_NAME_"..action]="Apply next selected poison (Buff Around and Find Out)"
    local button=CreateFrame("Button","WellMetCast",UIParent,"SecureActionButtonTemplate")
    ns.castButton=button
    button:SetSize(1,1)
    button:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",-64,-64)
    button:SetAlpha(0)
    button:RegisterForClicks("AnyUp")
    button:SetAttribute("useOnKeyDown",false)
    local function disarm(self)
        if InCombatLockdown() then return end
        self:SetAttribute("type",nil)
        self:SetAttribute("target-slot",nil)
        self:SetAttribute("item",nil)
    end
    local nextPress=0
    local function prepare(self)
        if GetTime()<nextPress or UnitIsDeadOrGhost("player") or UnitCastingInfo("player")
            or UnitChannelInfo("player") or SpellIsTargeting() or GetCursorInfo()
            or StaticPopup_Visible("REPLACE_ENCHANT") then return end
        local choice,note=nextPoison()
        if not choice then print("|cffffd16aBAFO|r  "..note) return end
        -- Only fixed catalog items and equipment slots. Forever's secure item
        -- handler targets the slot only if the item opens a targeting cursor.
        self:SetAttribute("item","item:"..choice.item)
        self:SetAttribute("target-slot",choice.slot)
        self:SetAttribute("type","item")
        nextPress=GetTime()+0.8
    end
    button:SetScript("PreClick",function(self,key,down)
        if InCombatLockdown() then return end
        disarm(self)
        if not down and key=="LeftButton" and not R.Guard("Poison key",prepare,self) then disarm(self) end
    end)
    button:SetScript("PostClick",disarm)
    button:RegisterEvent("PLAYER_REGEN_ENABLED")
    button:SetScript("OnEvent",disarm)
end
local function selectPoison(off,id)
    local k=R.Kit()
    local key=off and "offEnchant" or "mainEnchant"
    local supply=off and "offSupply" or "mainSupply"
    local old=byID[k[key]]
    local poison=byID[id]
    local gear=R.Weapon(off).gear
    local override=gear and type(k.perWeapon)=="table" and k.perWeapon[gear]
    if type(override)=="table" then override[key]=nil end
    if poison then k[supply]=poison.item
    elseif old and k[supply]==old.item then k[supply]=nil end
    k[key]=poison and id or nil
    local p=R.Map(book(),hand(off))
    if not p.threshold then p.threshold=1 p.unit="Minutes" end
    set(hand(off),id~=0)
end
local function poisonLabel(id)
    if id==0 then return "None" end
    if id==-1 then return "Any enhancement" end
    local p=byID[id]
    if not p then return "Custom effect #"..id end
    local icon=C_Item and C_Item.GetItemIconByID and R.PlainValue(C_Item.GetItemIconByID(p.item))
    local n
    if C_Item and C_Item.GetItemCount and not InCombatLockdown() and not R.SafeMode() then
        n=R.PlainValue(C_Item.GetItemCount(p.item))
    end
    return "|T"..(icon or 134400)..":24:24|t  "..p.name..(n and "   ("..n..")" or "")
end
local function largeOption(button,description)
    local fs=button.fontString
    if not fs then return end
    local font,_,flags=GameFontHighlight:GetFont()
    fs:SetFont(font,math.max(16,math.min(20,R.ContentFontSize()+2)),flags)
    fs:SetHeight(30)
    fs:SetTextToFit(description:GetData().label)
    return math.max(310,fs:GetStringWidth()+44),32
end
local function open(page) return function() R.OpenOptionsWindow(page) end end
R.ExtraKeywords.self="class personal setup "..class:lower()..(rogue and " poisons main hand off hand slice and dice" or " "..table.concat(R.ClassSuggestions()," "):lower())
R.SuitePage("self","Self",0.1,rogue and 609 or 485,function(f,text,b,cycle)
    local updates={}
    function f.prepareBAFO() for _,update in ipairs(updates) do update() end end
    local function dropdown(y,title,current,options,choose)
        text(20,y+6,170,title)
        local dd=CreateFrame("DropdownButton",nil,f,"WowStyle1DropdownTemplate")
        dd:SetPoint("TOPLEFT",190,-y) dd:SetSize(390,31)
        if R.Theme and R.Theme.dropdown then R.Theme.dropdown(dd) end
        dd:SetSelectionTranslator(function(o) return o.data.label end)
        dd:SetupMenu(function(_,menu)
            local source,owner=book(),R.Kit()
            local count=0
            local function add(key,label)
                count=count+1
                local option=menu:CreateRadio(label,function() return current()==key end,function()
                    if InCombatLockdown() or R.SafeMode() or source~=book() or owner~=R.Kit() then return end
                    R.Track()
                    choose(key)
                    refresh()
                    f.refresh()
                end,{label=label})
                if R.Theme and R.Theme.menu then option:AddInitializer(R.Theme.menu) end
                option:AddInitializer(largeOption)
            end
            options(add)
            if count>10 then menu:SetScrollMode(260) end
        end)
        local last
        updates[#updates+1]=function()
            local v=current()
            local label=type(v)=="number" and poisonLabel(v) or v
            if label~=last then last=label dd:GenerateMenu() end
        end
    end
    text(18,51,564,rogue and "Choose a poison rank per hand. Press the buff key once per weapon outside combat. Wait for each cast to finish." or "Choose the effects to track on yourself. BAFO reminds you when they are missing.")
    cycle(18,94,275,"Enable self reminders",cfg,"personal",{false,true},false,refresh)
    b(305,94,275,"Manage loadouts",open("loadouts"))
    dropdown(137,"Active loadout",function() return select(2,R.Kit()) or "" end,function(add)
        add("","Base profile")
        for _,n in ipairs(R.KitNames()) do add(n,n) end
    end,function(k) R.UseKit(k~="" and k or nil) end)
    text(18,176,565,function()
        local _,mode=book()
        return "Editing  "..mode.."    /    Manual selection disables auto-switching."
    end)
    text(18,212,565,rogue and "Weapon poisons" or "Your own buffs","GameFontNormalLarge")
    local y=245
    if rogue then
        for i=1,2 do
            local off=i==2
            local function current()
                if not enabled(hand(off)) then return 0 end
                return R.Kit()[off and "offEnchant" or "mainEnchant"] or -1
            end
            dropdown(y,off and "Off hand" or "Main hand",current,function(add)
                add(0,"None") add(-1,"Any enhancement")
                local id=current()
                if id>0 and not byID[id] then add(id,poisonLabel(id)) end
                for _,p in ipairs(poisons) do add(p.id,poisonLabel(p.id)) end
            end,function(id) selectPoison(off,id) end)
            y=y+40
        end
        text(18,y,564,function()
            local overrides={}
            for i=1,2 do
                local off=i==2
                local gear=R.Weapon(off).gear
                local id=R.Expected(off,gear)
                if id and id~=R.Kit()[off and "offEnchant" or "mainEnchant"] then
                    overrides[#overrides+1]=(off and "OH " or "MH ")..(R.PoisonName(id) or "#"..id)
                end
            end
            if #overrides>0 then return "Weapon override    "..table.concat(overrides,"   /   ")..". Change that hand to replace it." end
            local choice,note=nextPoison()
            return "Poison key   |cffffd16a"..poisonKey().."|r     /     "..(choice and "Next   "..choice.label or note)
        end)
        y=y+45
        for i=1,2 do
            local off=i==2
            local function pref() return R.Map(book(),hand(off)) end
            local function warning()
                local p=pref()
                return (p.threshold or 5)..(p.unit=="Seconds" and " sec" or p.unit=="Percent" and "%" or " min")
            end
            dropdown(y,off and "Off-hand warning" or "Main-hand warning",warning,function(add)
                local found=false
                for _,n in ipairs({1,2,3,5,10,15,20,30,45,60,90}) do
                    local label=n.." min"
                    add(label,label)
                    if warning()==label then found=true end
                end
                if not found then add(warning(),warning()) end
            end,function(key)
                if key~=warning() then pref().threshold=tonumber(key:match("^%d+")) pref().unit="Minutes" end
            end)
            y=y+40
        end
        cycle(18,y,275,"Low charges",R.Kit,"chargeLimit",{0,1,2,3,5,10,15,20},5,refresh)
        cycle(305,y,275,"Low stock",R.Kit,"stockLimit",{0,1,2,3,5,10},2,refresh)
        y=y+40
        cycle(18,y,275,"Show missing weapons",cfg,"weaponMissing",{false,true},true,refresh)
        cycle(305,y,275,"Separate hands",cfg,"separateHands",{false,true},false,refresh)
        y=y+40
        cycle(18,y,275,"Show remaining time",cfg,"weaponTime",{false,true},true,refresh)
        cycle(305,y,275,"Show charges",cfg,"weaponCharges",{false,true},cfg().showCount~=false,refresh)
        y=y+40
    else
        for _,group in ipairs(groups[class]) do
            local g=group
            dropdown(y,g[1],function()
                for i=2,#g do if enabled(g[i]) then return g[i] end end
                return ""
            end,function(add)
                add("","None")
                for i=2,#g do
                    local info=C_Spell.GetSpellInfo(g[i])
                    if info or enabled(g[i]) then add(g[i],"|T"..(info and info.iconID or 134400)..":24:24|t  "..g[i]) end
                end
            end,function(key)
                for i=2,#g do if enabled(g[i]) then set(g[i],false) end end
                if key~="" then set(key,true) end
            end)
            y=y+40
        end
    end
    for _,name in ipairs(extras[class]) do
        local effect=name
        cycle(18,y,rogue and 275 or 562,"Track "..effect,function() return R.Map(book(),effect) end,"enabled",{false,true},false,function()
            set(effect,enabled(effect)) refresh()
        end)
        y=y+40
    end
    if rogue then b(305,y-40,275,"Advanced poison settings",open("poisons"))
    else b(18,y,562,"Personal Buff Tracker",open("tracker")) end
end)
