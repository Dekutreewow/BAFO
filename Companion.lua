local _,R=...
local cfg,map,plain=R.Config,R.Map,R.PlainValue
local function open(id) return function() R.OpenOptionsWindow(id) end end
local function refresh()
    R.ResetAuraCache() R.ClearReady() R.DirtyStock() R.RefreshTracker()
end
local function entry(f,x,y,w,n)
    local e=CreateFrame("EditBox",nil,f,"InputBoxTemplate")
    e:SetPoint("TOPLEFT",x,-y) e:SetSize(w,30) e:SetAutoFocus(false) e:SetMaxLetters(n)
    e:SetScript("OnEscapePressed",function() e:ClearFocus() end)
    return e
end
local function context()
    local _,kind=IsInInstance()
    if kind=="pvp" or kind=="arena" then return "PvP" end
    if kind=="raid" or IsInRaid() then return "Raid" end
    return (kind=="party" or IsInGroup()) and "Dungeon" or "Leveling"
end
R.PlayContext=context
local function kits() return map(cfg(),"loadouts10") end
function R.Kit()
    local c=cfg()
    local name=c.active10
    if c.auto10 then name=map(c,"routes10")[context()] end
    name=R.SessionKit and R.SessionKit(c) or name
    local k=name and kits()[name]
    if type(k)=="table" and type(k.effects)=="table" then return k,name end
    return c
end
R.Kits=kits
local function valid(n) return type(n)=="string" and #n<=32 and n:find("%S") and not n:find("[|%c]") end
local function integer(v,max)
    if type(v)=="number" and v>=0 and v<=max and v%1==0 then return v end
end
-- Copy only portable fields. Neither chat history nor character identities are exported.
local function clean(src)
    assert(type(src)=="table" and type(src.effects)=="table")
    local k={effects={},supplies8={},customAuras={}}
    if src.private11==true and type(src.hud10)=="table" then
        k.private11=true k.hud10={}
        for _,kind in ipairs({"Solo","Party","Raid"}) do
            local row=src.hud10[kind]
            if type(row)=="table" then
                local d=map(k.hud10,kind)
                for _,s in ipairs(R.Styles11) do if s==row.layout then d.layout=s end end
                d.hide=row.hide==true d.smooth=row.smooth==true d.class=row.class==true
                d.gap=integer(row.gap,16) d.alpha=integer(row.alpha,100)
            end
        end
    end
    local modes={Auto=true,Leveling=true,Dungeon=true,Raid=true,PvP=true}
    for _,key in ipairs({"mainSupply","offSupply","mainEnchant","offEnchant"}) do
        if integer(src[key],99999999) and src[key]>0 then k[key]=src[key] end
    end
    k.chargeLimit=integer(src.chargeLimit,100) k.stockLimit=integer(src.stockLimit,100)
    k.supplyMode=modes[src.supplyMode] and src.supplyMode or "Auto"
    for id,row in pairs(src.perWeapon or {}) do
        if integer(id,99999999) and type(row)=="table" then
            map(k,"perWeapon")[id]={mainEnchant=integer(row.mainEnchant,99999999),offEnchant=integer(row.offEnchant,99999999)}
        end
    end
    local count=0
    for name,p in pairs(src.effects) do
        if type(name)=="string" and #name<=150 and not name:find("[|%c]") and type(p)=="table" then
            local v={}
            for _,key in ipairs({"unit","sound","group","color","scope"}) do
                local a=p[key]
                if type(a)=="string" and #a<=24 and a:match("^[%a ]+$") then v[key]=a end
            end
            v.enabled=p.enabled==true v.raid=p.raid==true
            v.delay11=integer(p.delay11,600) v.threshold=integer(p.threshold,3600) v.font=integer(p.font,20)
            k.effects[name]=v count=count+1 assert(count<=600)
        end
    end
    for name,v in pairs(src.customAuras or {}) do
        if k.effects[name] and type(v)=="table" then
            k.customAuras[name]={icon=integer(v.icon,99999999) or 134400,id=integer(v.id,99999999)}
        end
    end
    R.ValidatePersonal({reminderBooks={Default=k.effects}})
    for mode,rows in pairs(src.supplies8 or {}) do
        if modes[mode] then
            local dest=map(k.supplies8,mode)
            for id,p in pairs(rows) do
                if integer(id,99999999) and id>0 then
                    dest[id]={minimum=math.max(1,integer(p.minimum,9999) or 5),per=math.max(1,integer(p.per,100) or 1)}
                    count=count+1 assert(count<=1000)
                end
            end
        end
    end
    return k
end
function R.SaveKit(name,from,code)
    if InCombatLockdown() or R.SafeMode() or not valid(name) or kits()[name] then return false end
    local ok,result=pcall(function()
        if code then
            assert(#code<=32000 and (code:sub(1,7)=="BAFO10-" or code:sub(1,7)=="BAFO11-"))
            return clean(C_EncodingUtil.DeserializeCBOR(C_EncodingUtil.DecodeBase64(code:sub(8))))
        end
        if from then return clean(assert(kits()[from])) end
        local c=R.Kit()
        return clean(setmetatable({effects=R.ReminderBook()},{__index=c}))
    end)
    if ok then kits()[name]=result end
    return ok
end
function R.RenameKit(old,n)
    if InCombatLockdown() or not valid(n) or kits()[n] or not kits()[old] then return false end
    local c=cfg()
    kits()[n]=kits()[old] kits()[old]=nil
    R.ChangeSessionName(old,n)
    if c.active10==old then c.active10=n end
    for k,v in pairs(map(c,"routes10")) do if v==old then c.routes10[k]=n end end
    return true
end
R.SuitePage("loadouts","Visual Loadout Manager",1.021,910,function(f,text,b,cycle)
    local name=entry(f,26,122,270,32)
    local code=entry(f,26,423,548,32000)
    local sel,owner,status=nil,nil,""
    local route={mode="Leveling"}
    text(18,53,564,function()
        if owner~=kits() then owner=kits() sel=nil name:SetText("") code:SetText("") status="" end
        if not kits()[sel] then sel=R.KitNames()[1] end
        local _,active=R.Kit()
        return context().."    /    "..(R.SessionKit(cfg()) and "Session" or cfg().auto10 and "Auto" or "Manual").."    /    Active    "..(active or "Base profile")
    end,"GameFontNormal")
    text(18,91,565,"New name                                      Save takes a snapshot of the active set.")
    local function save(from,import)
        local n=name:GetText()
        if R.SaveKit(n,from,import) then sel=n status="Saved. Choose Use to activate." name:SetText("") code:SetText("")
        else status="Check the code or enter a unique name." end
    end
    b(306,122,277,"Save current as new",function() save() end)
    R.Browser11(f,text,b,cycle,function() return sel end,function(n) sel=n end)
    b(306,165,134,"Duplicate",function() if sel then save(sel) end end)
    b(449,165,134,"Rename",function()
        if R.RenameKit(sel,name:GetText()) then sel=name:GetText() name:SetText("") status="Renamed." else status="Enter a new name." end
    end)
    text(18,209,562,function()
        local k=kits()[sel] if not k then return "Your original profile stays available." end
        return R.LoadoutDelta(k)
    end)
    b(18,256,180,"Use selected",function()
        if sel then R.UseKit(sel) status="Changes now edit this loadout." end
    end)
    b(208,256,180,"Base profile",function() R.UseKit(nil) status="" end)
    cycle(398,256,185,"Auto switch",cfg,"auto10",{false,true},false,refresh)
    cycle(18,300,180,"When",function() return route end,"mode",{"Leveling","Dungeon","Raid","PvP"},"Leveling")
    b(208,300,180,"Assign selected",function() map(cfg(),"routes10")[route.mode]=sel refresh() end)
    b(398,300,185,"Clear assignment",function() map(cfg(),"routes10")[route.mode]=nil refresh() end)
    text(18,345,563,function() return route.mode.." uses "..(map(cfg(),"routes10")[route.mode] or "Base profile").." in Auto.   "..status end,"GameFontNormal")
    text(18,394,560,"Transfer code    /    Import creates a new loadout using the name above.")
    b(18,467,276,"Export selected",function()
        if sel then
            local s="BAFO11-"..C_EncodingUtil.EncodeBase64(C_EncodingUtil.SerializeCBOR(clean(kits()[sel])))
            if #s>32000 then status="Too large to export." return end
            code:SetText(s) code:SetFocus() code:HighlightText()
        end
    end)
    b(306,467,277,"Import as new",function() save(nil,code:GetText()) end)

end)

local function weaponKey(off) return off and "offEnchant" or "mainEnchant" end
function R.Expected(off,gear)
    local k=R.Kit()
    local overrides=type(k.perWeapon)=="table" and k.perWeapon
    local t=overrides and overrides[gear]
    return type(t)=="table" and t[weaponKey(off)] or k[weaponKey(off)]
end
local function enchantLabel(id)
    if not id then return "Any" end
    return map(cfg(),"enchantNames")[id] or R.PoisonName and R.PoisonName(id) or ("#"..id)
end
R.SuitePage("poisons","Smart Poison Manager 2.0",1.036,971,function(f,text,b)
    local status=""
    text(18,53,564,select(2,UnitClass("player"))=="ROGUE" and "Choose poisons in Self before applying them. Here you can save an applied effect. Weapon preferences take priority." or "Apply the desired enhancement first. Save it for this hand or this weapon item ID. Weapon preferences take priority.")
    for i=1,2 do
        local off=i==2
        local key=weaponKey(off)
        local y=108+(i-1)*183
        local w,owner
        text(18,y,563,function()
            owner=R.Kit() w=R.Weapon(off)
            local expected=R.Expected(off,w.gear)
            return (off and "Off hand" or "Main hand").."    "..(w.name or w.reason or w.state).."    "..(w.left and R.Countdown(w.left) or "")..(w.charges and "    x"..w.charges or "").."    /    Want "..enchantLabel(expected)
        end,"GameFontNormal")
        text(18,y+37,560,function()
            local id=owner[off and "offSupply" or "mainSupply"]
            local stock=R.SupplyText(off)
            local pref=R.ReminderBook()[(off and "Off hand" or "Main hand").." enhancement"]
            local need=w.mismatch or w.state=="Missing" or w.low or w.left and R.WarnAt(type(pref)=="table" and pref or {},w.left,nil,true)
            local name=id and C_Item and C_Item.GetItemNameByID and plain(C_Item.GetItemNameByID(id))
            return (need and "|cffff9966Refresh with "..(name or (R.Expected(off,w.gear) and enchantLabel(R.Expected(off,w.gear))) or "a suitable enhancement").."|r" or w.state=="Active" and "No replacement due" or w.reason or "Checking equipment").."    "..(stock or "Set supply in Weapons")
        end)
        local function prefer(scope)
            local now=R.Weapon(off)
            if owner~=R.Kit() or now.gear~=w.gear or now.id~=w.id then status="Equipment changed. Try again." return end
            if scope and (not now.id or not now.gear) then status="Apply a readable enhancement first." return end
            if scope=="hand" then owner[key]=now.id
                if type(owner.perWeapon)=="table" and type(owner.perWeapon[now.gear])=="table" then owner.perWeapon[now.gear][key]=nil end
            elseif scope=="weapon" then map(map(owner,"perWeapon"),now.gear)[key]=now.id
            else
                owner[key]=nil
                if now.gear then map(map(owner,"perWeapon"),now.gear)[key]=nil end
            end
            status=scope and "Preference saved. Enable tracking in Weapons for alerts." or "Hand and equipped override cleared."
            refresh()
        end
        b(18,y+81,180,"Prefer for hand",function() prefer("hand") end)
        b(208,y+81,180,"Prefer for weapon",function() prefer("weapon") end)
        b(398,y+81,185,"Clear preference",function() prefer() end)
        text(18,y+126,563,function()
            local id=w.id
            return "Equipped #"..(w.gear or "?").."    Enchant #"..(id or "?").."    Hand default "..enchantLabel(owner[key])..(owner.perWeapon and owner.perWeapon[w.gear] and owner.perWeapon[w.gear][key] and " (overridden)" or "")
        end)
    end
    local rogue=select(2,UnitClass("player"))=="ROGUE"
    text(18,477,rogue and 360 or 562,function() return status end,"GameFontNormal")
    if rogue then b(398,474,185,"Choose poisons",open("self")) end
    b(18,522,180,"Weapons",open("weapons"))
    b(208,522,180,"Shopping",open("shopping"))
    b(398,522,185,"Loadouts",open("loadouts"))
    R.PoisonTools(f,text,b)
    text(18,570,563,rogue and "Choose a poison rank in Self. Press the buff key once per weapon outside combat." or "Use Weapons to name unknown IDs, configure stock and set low-charge alerts. Application is manual.")
end)

local function hud(kind)
    local active=R.Kit()
    return map(map(active.private11 and type(active.hud10)=="table" and active or cfg(),"hud10"),kind)
end
function R.HUDOptions()
    return hud(IsInRaid() and "Raid" or IsInGroup() and "Party" or "Solo")
end
R.SuitePage("hudstyle","Floating HUD 3.0",1.041,743,function(f,text,b,cycle)
    local view={kind=IsInRaid() and "Raid" or IsInGroup() and "Party" or "Solo"}
    local function target() return hud(view.kind) end
    cycle(18,55,277,"Edit layout",function() return view end,"kind",{"Solo","Party","Raid"},"Solo")
    cycle(306,55,277,"Display",target,"layout",R.Styles11,"Inherit",refresh)
    cycle(18,97,277,"Hide when ready",target,"hide",{false,true},false,refresh)
    cycle(306,97,277,"Class borders",target,"class",{false,true},false,refresh)
    cycle(18,139,277,"Smooth bars",target,"smooth",{false,true},false,refresh)
    cycle(306,139,277,"Expand icons on hover",cfg,"expandIcons",{false,true},false,refresh)
    cycle(18,181,277,"Spacing",target,"gap",{"Inherit",0,2,4,6,8,10,12,16},"Inherit",refresh)
    cycle(306,181,277,"Opacity %",target,"alpha",{"Inherit",25,40,55,70,85,100},"Inherit",refresh)
    cycle(18,223,277,"Pulse on expiry",cfg,"personalGlow",{false,true},false,refresh)
    cycle(306,223,277,"Show personal tracker",cfg,"personal",{false,true},false,refresh)
    b(18,273,180,"Preview / move",R.Position)
    b(208,273,180,"Effects",open("effects"))
    b(398,273,185,"Workshop",open("workshop"))
    text(18,328,561,"Layout follows group size. Inherit uses Workshop and Personal Tracker settings. Preview shows sample rows when the active panel is empty. Combat pauses readings.")
    cycle(18,377,277,"Separate hands",cfg,"separateHands",{false,true},false,refresh)
    b(306,377,277,"Reset hand positions",function() local c=cfg() c.mainHandPos=nil c.offHandPos=nil refresh() end)
    b(18,425,277,"Dashboard panels",open("dash"))
    b(306,425,277,"Themes",open("themes"))
    R.HUDTools(text,b,cycle)
end)

function R.AnyTracked()
    for _,p in pairs(R.ReminderBook()) do if type(p)=="table" and p.enabled then return true end end
    return false
end
local merchant,offers,mini,panel=false,{}
local function copper(n)
    return ("%dg %02ds %02dc"):format(math.floor(n/10000),math.floor(n/100)%100,n%100)
end
local function classify(id,name)
    local n=name:lower()
    if n:find("poison") then return "Poisons" end
    if n:find("potion") or n:find("elixir") or n:find("flask") then return "Potions" end
    if n:find("oil") or n:find("stone") then return "Weapons" end
    if C_Item and C_Item.GetItemInfoInstant then
        local _,_,_,_,_,class,sub=C_Item.GetItemInfoInstant(id)
        class=plain(class) sub=plain(sub)
        if class==0 and sub==5 then return "Food" end
        if class==5 or class==7 or class==0 and sub==8 then return "Reagents" end
        if class==0 and sub==1 then return "Potions" end
    end
    return "Other"
end
local function itemLabel(r)
    local q=C_Item.GetItemInfo and plain(select(3,C_Item.GetItemInfo(r.id)))
    local hex=q and C_Item.GetItemQualityColor and plain(select(4,C_Item.GetItemQualityColor(q)))
    return "|T"..r.icon..":18:18|t "..(hex and "|c"..hex..r.name.."|r" or r.name)
end
function R.ShoppingPlan(applications,category)
    local rows,total={},0
    for _,r in ipairs(R.StockList()) do
        local kind=classify(r.id,r.name)
        if not category or category=="All" or category==kind then
            local need=r.count and math.max(0,math.max(r.minimum,(applications or 0)*r.per)-r.count)
            local offer=offers[r.id]
            local cost
            if need and need>0 and offer and offer.price and offer.available~=0 then
                local units=math.ceil(need/offer.stack)
                if offer.available<0 or offer.available>=units*offer.stack then cost=units*offer.price total=total+cost end
            end
            local status=not need and "Unknown" or need==0 and "Ready" or "Buy "..need
            if merchant and need and need>0 then
                status=status.."  /  "..(cost and copper(cost) or offer and "Limited or special cost" or "Not listed")
            end
            rows[#rows+1]={id=r.id,need=need,kind=kind,cost=cost,label=itemLabel(r).."    "..kind.."    "..(r.uses or "?").." uses    "..status}
        end
    end
    table.sort(rows,function(a,b) if a.need==b.need then return a.id<b.id end return (a.need or -1)>(b.need or -1) end)
    return rows,total
end
local function updateMini()
    if not Minimap or InCombatLockdown() then return end
    if not mini and cfg().shoppingMini then
        mini=CreateFrame("Button",nil,Minimap)
        mini:SetSize(28,28) mini:SetNormalTexture(134062)
        mini:SetScript("OnClick",function() if not InCombatLockdown() then R.OpenOptionsWindow("shopping") end end)
        mini:SetScript("OnEnter",function() GameTooltip:SetOwner(mini,"ANCHOR_LEFT") GameTooltip:SetText("BAFO shopping list") GameTooltip:Show() end)
        mini:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    if mini then
        mini:ClearAllPoints() mini:SetPoint(cfg().shopSide=="Left" and "BOTTOMLEFT" or "BOTTOMRIGHT",Minimap,0,0)
        mini:SetShown(cfg().shoppingMini==true)
    end
end
local function scanVendor()
    offers={}
    if not merchant or InCombatLockdown() or R.SafeMode() or not C_MerchantFrame or not C_MerchantFrame.GetItemInfo or not GetMerchantItemLink or not GetMerchantNumItems then return end
    local wanted={}
    for _,r in ipairs(R.StockList()) do wanted[r.id]=true end
    if not next(wanted) then return end
    for i=1,GetMerchantNumItems() do
        local link=plain(GetMerchantItemLink(i))
        local id=link and tonumber(link:match("item:(%d+)"))
        if id and wanted[id] then
            local v=C_MerchantFrame.GetItemInfo(i)
            if v then
                local stack=math.max(1,v.stackCount or 1)
                local price=not v.hasExtendedCost and v.isPurchasable and v.price
                offers[id]={stack=stack,available=v.numAvailable or 0,price=price}
                if price and cfg().analytics then map(cfg(),"prices10")[id]=price/stack end
            end
        end
    end
end
R.ScanVendor10=scanVendor
local function showPanel()
    if panel then panel:Hide() end
    if not merchant or not cfg().vendorPanel or InCombatLockdown() or R.Silent() then return end
    local list,total=R.ShoppingPlan(cfg().applications10)
    local lines={"BAFO    /    Shopping"}
    for _,r in ipairs(list) do if r.need and r.need>0 and #lines<=5 then lines[#lines+1]=r.label end end
    if #lines==1 then return end
    if not panel then
        panel=CreateFrame("Button",nil,UIParent,"BackdropTemplate")
        panel:SetFrameStrata("DIALOG") panel:SetPoint("TOP",0,-105)
        panel.label=panel:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        panel.label:SetPoint("TOPLEFT",12,-12) panel.label:SetWidth(420) panel.label:SetJustifyH("LEFT")
        panel:RegisterForClicks("LeftButtonUp","RightButtonUp")
        panel:SetScript("OnClick",function(_,which)
            panel:Hide()
            if which=="LeftButton" and not InCombatLockdown() then R.OpenOptionsWindow("shopping") end
        end)
    end
    lines[#lines+1]="Priced total   "..copper(total).."    Right-click to close"
    R.Theme.paint(panel,"panel")
    panel.label:SetText(table.concat(lines,"\n"))
    panel:SetSize(445,panel.label:GetStringHeight()+28) panel:Show()
end
local vendor=CreateFrame("Frame")
for _,e in ipairs({"MERCHANT_SHOW","MERCHANT_UPDATE","MERCHANT_CLOSED","BAG_UPDATE_DELAYED","PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}) do vendor:RegisterEvent(e) end
local pending
vendor:SetScript("OnEvent",function(_,e)
    if e=="MERCHANT_CLOSED" then merchant=false offers={} if panel then panel:Hide() end return end
    if e=="PLAYER_REGEN_DISABLED" then if panel then panel:Hide() end return end
    if e=="PLAYER_ENTERING_WORLD" or e=="PLAYER_REGEN_ENABLED" then R.Guard("Shopping shortcut",updateMini) end
    if e=="MERCHANT_SHOW" then merchant=true end
    if not merchant or pending or not R.Kit().supplies8 then return end
    pending=true
    C_Timer.After(.25,function()
        pending=nil
        R.Guard("Vendor prices",scanVendor) R.Guard("Shopping panel",showPanel)
    end)
end)
R.ShopMini=updateMini
R.SuitePage("shopping","Shopping Assistant",1.042,570,function(f,text,b,cycle)
    local opt={category="All"}
    local rows,offset={},0
    cycle(18,52,276,"Applications",cfg,"applications10",{0,1,2,3,5,10,15,20,30,40,60},0,showPanel)
    cycle(306,52,277,"Category",function() return opt end,"category",{"All","Poisons","Weapons","Food","Potions","Reagents","Other"},"All",function() offset=0 end)
    text(18,96,565,function()
        local total
        rows,total=R.ShoppingPlan(tonumber(cfg().applications10),opt.category)
        if offset>=#rows then offset=0 end
        return #rows==0 and "Add items in Supplies or change category." or #rows.." items    "..(merchant and "Priced total   "..copper(total) or "Visit a merchant to check availability.")
    end,"GameFontNormal")
    for i=1,6 do
        text(18,133+(i-1)*39,563,function() local r=rows[offset+i] return r and r.label or "" end)
    end
    b(18,373,129,"Previous",function() offset=math.max(0,offset-6) end)
    b(156,373,129,"Next",function() if offset+6<#rows then offset=offset+6 end end)
    b(306,373,277,"Edit supplies",open("supplies"))
    cycle(18,413,276,"Show at merchant",cfg,"vendorPanel",{false,true},false,showPanel)
    cycle(306,413,277,"Minimap shortcut",cfg,"shoppingMini",{false,true},false,updateMini)
    cycle(18,454,276,"Minimap side",cfg,"shopSide",{"Right","Left"},"Right",updateMini)
    b(306,454,277,"Usage summary",open("summary"))
    text(18,499,563,"Plan uses per item. Zero uses your minimum. Totals include full vendor bundles for priced items only. Purchases are manual.")
end)

local groupable={INTELLECT=true,MARK=true,FORTITUDE=true,SPIRIT=true,SHADOW_PROT=true}
local function caster(token,name)
    local def=R.WellMet.CasterData[token]
    if not def or def.selfOnly then return end
    for _,key in ipairs(def.order or {}) do
        local b=def.buffs[key]
        if b and not b.selfOnly and b.name==name then return b end
    end
end
function R.PullPlan(report,mine,sub)
    local plan={columns={},rows={},mana=0,reagents=0,missing=0,due=0,unknown=0,overlap=0}
    if not report or not report.roster or InCombatLockdown() or R.SafeMode() then return plan end
    local token=select(2,UnitClass("player"))
    for _,r in ipairs(report.roster) do
        if sub=="All" or sub==r.subgroup then plan.rows[#plan.rows+1]={r=r,score=0} end
    end
    for _,l in ipairs(report.rows) do
        local b=caster(token,l.name)
        local learned=b and R.Learned(l.effect)
        if not mine or learned then
            local providers=0
            for _,r in ipairs(report.roster) do
                if caster(r.token,l.name) and plain(UnitIsConnected(r.unit)) and plain(UnitIsDeadOrGhost(r.unit))==false then providers=providers+1 end
            end
            local col={name=l.name,providers=providers,score=0}
            plan.columns[#plan.columns+1]=col
            local counts={}
            for _,row in ipairs(plan.rows) do
                local r=row.r
                local x=l.cells[r]
                local value,reason="-","Outside selected scope or class"
                local priority=0
                if x then
                    reason=x.reason or x.who or x.state
                    if x.state=="Missing" then priority=1000 value="|cffff967bMissing|r" plan.missing=plan.missing+1
                    elseif x.state=="Unknown" then value="|cffaaaaaaUnknown|r" plan.unknown=plan.unknown+1
                    elseif x.left and x.left<=300 then priority=1 value="|cffffce65"..R.Countdown(x.left).."|r" plan.due=plan.due+1
                    else value="|cff83e6adActive|r" end
                end
                if priority>0 and learned then
                    local g=r.subgroup or 0 counts[g]=(counts[g] or 0)+1
                end
                row.score=row.score+priority col.score=col.score+priority
                row[col]={value=value,reason=reason}
            end
            if providers>1 and col.score>0 then plan.overlap=plan.overlap+1 end
            for g,n in pairs(counts) do
                local spell,casts=b,n
                if g>0 and n>=3 and groupable[b.key] and b.alt and b.alt[1] and R.Learned({name=b.alt[1]}) then
                    spell={name=b.alt[1]} casts=1 plan.reagents=plan.reagents+1
                end
                local cost=R.ManaCost(spell)
                if cost then plan.mana=plan.mana+casts*cost else plan.partial=true end
            end
        end
    end
    table.sort(plan.columns,function(a,b) if a.score==b.score then return a.name<b.name end return a.score>b.score end)
    table.sort(plan.rows,function(a,b) if a.score==b.score then return a.r.name<b.r.name end return a.score>b.score end)
    return plan
end
R.SuitePage("pull","Group Buff Manager 2.0",1.06,625,function(f,text,b,cycle)
    local opt={group="All",mine=false}
    local plan,report,first,col=nil,nil,0,0
    local function scan()
        if InCombatLockdown() or R.SafeMode() then return end
        report=R.ScanReady() first=0 col=0 plan=R.PullPlan(report,opt.mine,opt.group)
    end
    b(18,53,161,"Scan group",scan)
    cycle(188,53,190,"My spells only",function() return opt end,"mine",{false,true},false,scan)
    cycle(387,53,196,"Group",function() return opt end,"group",{"All",1,2,3,4,5,6,7,8},"All",scan)
    text(18,98,566,function()
        if not report or report~=R.CurrentReady() or InCombatLockdown() then plan=nil end
        if not plan or #plan.columns==0 then return "Mark Raid in Library, then scan. My spells shows learned group buffs." end
        return ("%d missing    %d due    %d unknown    %d overlaps    %ds ago"):format(plan.missing,plan.due,plan.unknown,plan.overlap,GetTime()-report.at)
    end,"GameFontNormal")
    text(18,130,566,function()
        if not plan then return "" end
        return "Your estimate   "..plan.mana..(plan.partial and "+ (partial)" or "").." mana    "..plan.reagents.." group reagents    /    Hover for details"
    end)
    for j=0,3 do
        local x=j==0 and 18 or 176+(j-1)*137
        local width=j==0 and 152 or 132
        for i=0,7 do
            local btn
            local function cell()
                if not plan then return end
                local r,c=plan.rows[first+i],plan.columns[col+j]
                if i==0 then
                    if j==0 then return "Player","G indicates subgroup" end
                    if c then return c.name,c.name.."   /   "..c.providers.." possible class providers" end
                elseif r then
                    if j==0 then return "G"..(r.r.subgroup or "?").." "..r.r.name,r.r.class.name end
                    if c then return r[c].value,c.name.."   /   "..r[c].reason end
                end
            end
            btn=b(x,165+i*36,width,function() local v=cell() btn:SetShown(v~=nil) return v or "" end,function()
                local _,s=cell() if s then print("BAFO   "..s) end
            end)
            btn:HookScript("OnEnter",function()
                local _,s=cell() if s then GameTooltip:SetOwner(btn,"ANCHOR_RIGHT") GameTooltip:SetText(s) GameTooltip:Show() end
            end)
            btn:HookScript("OnLeave",function() GameTooltip:Hide() end)
        end
    end
    b(18,459,136,"Prev players",function() first=math.max(0,first-7) end)
    b(160,459,136,"Next players",function() if plan and first+7<#plan.rows then first=first+7 end end)
    b(302,459,136,"Prev buffs",function() col=math.max(0,col-3) end)
    b(444,459,136,"Next buffs",function() if plan and col+3<#plan.columns then col=col+3 end end)
    b(18,500,180,"Library",open("library"))
    b(208,500,180,"Assignments",open("raidplan"))
    b(398,500,182,"Skip reasons",open("why"))
    text(18,548,565,"Overlap counts potential providers by class. Estimates assume one learned group cast per subgroup with three or more targets. Due means within five minutes.")
end)

local themes={
    Midnight={{.055,.06,.08},"Gold"},Shadow={{.032,.018,.052},"Violet"},
    Frost={{.025,.066,.115},"Blue"},Minimal={{.035,.04,.047},"Silver"},
    Classic={{.115,.082,.045},"Gold"},Class={{.04,.05,.065},"Class"},
    Custom={{.04,.05,.065},"Gold"}
}
local names={"Classic","Midnight","Shadow","Frost","Minimal","Class","Custom"}
local choices={"Gold","Silver","Blue","Green","Orange","Red","Violet"}
function R.Theme10(c)
    local t=themes[c.skin]
    if not t then return end
    local bg,accent=t[1],t[2]
    if c.skin=="Custom" then
        local p=R.Palette[c.tint10] or R.Palette.Blue
        bg={p[1]*.13,p[2]*.13,p[3]*.13}
        accent=c.accent or "Gold"
    end
    local class=accent=="Class" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[select(2,UnitClass("player"))]
    return bg,class and {class.r,class.g,class.b} or R.Palette[accent] or R.Palette.Gold
end
local function paint()
    R.AppearanceChanged() R.RefreshHUD()
end
R.SuitePage("themes","Themes",1.049,495,function(f,text,b,cycle)
    local preview={skin="Midnight",accent="Gold",tint10="Blue"}
    cycle(18,52,276,"Preview",function() return preview end,"skin",names,"Midnight")
    b(306,52,276,"Apply preview",function()
        local c=cfg()
        c.skin=preview.skin c.tint10=preview.tint10 c.accent=preview.skin=="Custom" and preview.accent or nil
        c.match10=true paint()
    end)
    local sample=CreateFrame("Frame",nil,f,"BackdropTemplate")
    sample:SetPoint("TOPLEFT",18,-98) sample:SetSize(564,84)
    sample:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=2})
    local title=sample:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
    title:SetPoint("TOPLEFT",14,-13)
    local timer=sample:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    timer:SetPoint("BOTTOMLEFT",14,14) timer:SetText("|T135987:20:20|t  Fortitude       24:18      |cff83e6adActive|r")
    text(18,194,565,function()
        local bg,a=R.Theme10(preview)
        title:SetText(preview.skin.."    /    Preview") title:SetTextColor(unpack(a))
        sample:SetBackdropColor(bg[1],bg[2],bg[3],preview.skin=="Minimal" and .55 or 1)
        sample:SetBackdropBorderColor(a[1],a[2],a[3],preview.skin=="Minimal" and 0 or 1)
        return "Current    "..(cfg().skin or "Modern").."    /    Tint and accent select Custom."
    end)
    local function custom() preview.skin="Custom" end
    cycle(18,234,276,"Tint",function() return preview end,"tint10",choices,"Blue",custom)
    cycle(306,234,277,"Accent",function() return preview end,"accent",choices,"Gold",custom)
    cycle(18,275,276,"Healthy",cfg,"okColor",choices,"Green",paint)
    cycle(306,275,277,"Expiring",cfg,"refreshColor",choices,"Orange",paint)
    cycle(18,316,276,"Missing",cfg,"blockedColor",choices,"Red",paint)
    cycle(306,316,277,"Match floating panels",cfg,"match10",{false,true},false,paint)
    b(18,365,276,"Restore theme defaults",function()
        local c=cfg()
        c.skin="Modern" c.match10=false c.accent=nil c.tint10=nil c.okColor=nil c.refreshColor=nil c.blockedColor=nil paint()
    end)
    b(306,365,277,"Workshop",open("workshop"))
    text(18,419,564,"Preview before applying a theme. Status colors apply immediately. Use Undo to restore your previous settings.")
end)

function R.Repair10(c)
    if c.loadouts10 then
        local saved=map(c,"loadouts10")
        for name,k in pairs(saved) do
            if not valid(name) or type(k)~="table" or type(k.effects)~="table" then
                map(c,"recovery10")[name]=k saved[name]=nil
                R.repaired10=(R.repaired10 or 0)+1
            else
                R.ValidatePersonal({reminderBooks={Default=k.effects}})
                for _,key in ipairs({"mainSupply","offSupply","mainEnchant","offEnchant"}) do
                    if not integer(k[key],99999999) or k[key]==0 then k[key]=nil end
                end
                k.chargeLimit=integer(k.chargeLimit,100)
                k.stockLimit=integer(k.stockLimit,100)
            end
        end
    end
    if c.hud10 then
        for _,v in pairs(map(c,"hud10")) do
            if type(v)=="table" then
                if v.gap~="Inherit" and not integer(v.gap,16) then v.gap=nil end
                if v.alpha~="Inherit" and not integer(v.alpha,100) then v.alpha=nil end
            end
        end
    end
end
