local _,R=...
local cfg,map,plain=R.Config,R.Map,R.PlainValue
local tips={ROGUE="Poisons and Flash Powder",MAGE="Arcane Powder and portal reagents",PRIEST="Candles for group prayers",DRUID="Wild reagents and resurrection seeds",PALADIN="Symbols of Kings",SHAMAN="Ankhs and weapon oils",WARLOCK="Soul shards and stones",HUNTER="Pet food and ammunition",WARRIOR="Sharpening stones and potions"}
local function mode()
    local s=R.Kit().supplyMode
    if s=="Leveling" or s=="Dungeon" or s=="Raid" or s=="PvP" then return s end
    return R.PlayContext()
end
R.SupplyMode=mode
local function supplyBook()
    return map(map(R.Kit(),"supplies8"),mode())
end
local cached,expires,source
local bags
local function dirty() cached=nil bags=nil end
R.DirtyStock=dirty
function R.SetStock(id,minimum,per)
    local n=tonumber(id)
    if InCombatLockdown() or not n or not (n>=1 and n<=99999999) or n%1~=0 then return false end
    if C_Item and C_Item.DoesItemExistByID and not C_Item.DoesItemExistByID(n) then return false end
    supplyBook()[n]={minimum=math.max(1,math.min(9999,tonumber(minimum) or 5)),per=math.max(1,math.min(100,tonumber(per) or 1))}
    dirty() return true
end
function R.StockList()
    if InCombatLockdown() or R.SafeMode() or not C_Item or not C_Item.GetItemCount then return {} end
    local book=supplyBook()
    if source==book and cached and GetTime()<expires then return cached end
    local rows={}
    for id,p in pairs(book) do
        if type(id)=="number" and id>0 and id<=99999999 and id%1==0 and type(p)=="table" then
            local n=plain(C_Item.GetItemCount(id,false,false))
            local minimum=math.max(1,math.min(9999,tonumber(p.minimum) or 5))
            local name=C_Item.GetItemNameByID and plain(C_Item.GetItemNameByID(id))
            local icon=C_Item.GetItemIconByID and plain(C_Item.GetItemIconByID(id))
            rows[#rows+1]={book=book,id=id,name=name or "#"..id,icon=icon or 134400,count=n,minimum=minimum,
                per=tonumber(p.per) or 1,uses=n and math.floor(n/math.max(1,tonumber(p.per) or 1)),need=n and math.max(0,minimum-n) or 0}
        end
    end
    table.sort(rows,function(a,b) if a.need==b.need then return a.id<b.id end return a.need>b.need end)
    cached,expires,source=rows,GetTime()+10,book
    return rows
end
function R.StockWarnings()
    local out={}
    for _,r in ipairs(R.StockList()) do
        if r.need>0 then out[#out+1]=(r.count==0 and "Out   " or "Low   ")..r.name.."    Buy "..r.need end
    end
    return out
end
local events=CreateFrame("Frame")
local pending,last,used=false,-100,{}
R.UsedSupplies=used
for _,event in ipairs({"BAG_UPDATE_DELAYED","MERCHANT_SHOW","UNIT_SPELLCAST_SUCCEEDED"}) do events:RegisterEvent(event) end
local function check(_,e,unit,_,spell)
    if e=="BAG_UPDATE_DELAYED" then dirty() end
    if InCombatLockdown() or R.SafeMode() or not R.Kit().supplies8 then return end
    if e=="UNIT_SPELLCAST_SUCCEEDED" then
        if not cfg().analytics or issecretvalue(unit) or unit~="player" or issecretvalue(spell) or not spell or not C_Item or not C_Item.GetItemSpell then return end
        for _,r in ipairs(R.StockList()) do
            local _,id=C_Item.GetItemSpell(r.id)
            if not issecretvalue(id) and id==spell then used[spell]=(used[spell] or 0)+1 R.RecordUse(r) break end
        end
        return
    end
    if e=="MERCHANT_SHOW" and cfg().vendorList and not R.Silent() then
        local warnings=R.StockWarnings()
        if #warnings>0 then print("BAFO   "..table.concat(warnings,"   /   ",1,math.min(#warnings,5)).."   /bafo supplies") end
    elseif e=="BAG_UPDATE_DELAYED" and cfg().stockAlerts and not pending then
        pending=true
        C_Timer.After(1,function()
            pending=false
            if InCombatLockdown() or not cfg().stockAlerts or R.Silent() then return end
            local warnings=R.StockWarnings()
            local key=table.concat(warnings)
            if #warnings==0 then events.previous=nil
            elseif events.previous~=key and GetTime()-last>=60 then
                last=GetTime() events.previous=key print("BAFO   "..warnings[1].."   /bafo supplies")
            end
        end)
    end
end
events:SetScript("OnEvent",function(...) R.Guard("Bag checks",check,...) end)
local keywords={ROGUE="poison,powder",PRIEST="candle",MAGE="powder,rune of",WARLOCK="shard,stone",DRUID="seed,thorn,spine",PALADIN="symbol",WARRIOR="sharpening,weightstone",SHAMAN="ankh,oil",HUNTER="arrow,bullet,meat"}
local function inventory()
    if InCombatLockdown() or R.SafeMode() or not C_Container or not C_Item then return end
    if bags then return bags end
    local rows,seen={},{}
    local hints=keywords[select(2,UnitClass("player"))] or ""
    local complete=true
    for bag=0,(NUM_BAG_SLOTS or 4) do
        for slot=1,C_Container.GetContainerNumSlots(bag) do
            local info=C_Container.GetContainerItemInfo(bag,slot)
            if not issecretvalue(info) and info and not issecrettable(info) then
                local id=plain(info.itemID)
                if id and not seen[id] then
                    seen[id]=true
                    local name=plain(C_Item.GetItemNameByID(id))
                    if not name then complete=false end
                    local row={id=id,name=name or "#"..id,icon=plain(info.iconFileID) or 134400,count=plain(C_Item.GetItemCount(id,false,false)),rank=3}
                    local lower=row.name:lower()
                    for word in hints:gmatch("[^,]+") do if lower:find(word,1,true) then row.rank=1 break end end
                    if row.rank==3 and C_Item.GetItemInfoInstant and plain(select(6,C_Item.GetItemInfoInstant(id)))==0 then row.rank=2 end
                    rows[#rows+1]=row
                end
            end
        end
    end
    table.sort(rows,function(a,b) if a.rank~=b.rank then return a.rank<b.rank end return a.name<b.name end)
    if complete then bags=rows end
    return rows
end
function R.BagMatches(q)
    local result={}
    local rows=inventory()
    if not rows then return result end
    q=(q or ""):lower()
    for _,r in ipairs(rows) do
        if r.name:lower():find(q,1,true) or tostring(r.id)==q then result[#result+1]=r end
    end
    return result
end
R.ExtraKeywords.supplies="shopping list bags inventory food reagent potions minimum vendor merchant pvp poison drag item id"
R.SuitePage("supplies","Smart Consumables Manager",1.04,600,function(f,text,b,cycle)
    local opt={shopping=false,minimum=5,per=1}
    local list,offset,status,picking={},0,"",false
    local classOnly=false
    local function reset() offset=0 dirty() status="" end
    cycle(18,52,277,"List",R.Kit,"supplyMode",{"Auto","Leveling","Dungeon","Raid","PvP"},"Auto",reset)
    cycle(306,52,277,"Shopping list only",function() return opt end,"shopping",{false,true},false,function() picking=false reset() end)
    text(18,94,560,"Item name, link or ID                         Drop a bag item below to select it","GameFontNormal")
    local owner=supplyBook()
    local input=CreateFrame("EditBox",nil,f,"InputBoxTemplate")
    input:SetPoint("TOPLEFT",27,-115) input:SetSize(256,30) input:SetAutoFocus(false) input:SetMaxLetters(512)
    input:SetScript("OnEscapePressed",function() input:ClearFocus() end)
    local function choose(id)
        owner=supplyBook()
        input:SetText(tostring(id)) input:ClearFocus() picking=false reset()
        status="Selected #"..id.."   Click Save to confirm."
    end
    local function drop()
        if InCombatLockdown() then return end
        local kind,id=GetCursorInfo()
        if kind=="item" and not issecretvalue(id) and tonumber(id) then choose(id) ClearCursor() f.refresh() end
    end
    input:SetScript("OnReceiveDrag",drop)
    input:SetScript("OnTextChanged",function(_,user)
        if user then classOnly=false owner=supplyBook() picking=true offset=0 status="" f.refresh() end
    end)
    b(306,115,277,function() return picking and "Show my list" or "Choose from bags" end,function()
        classOnly=false picking=not picking input:SetText("") reset()
        if picking then input:SetFocus() else input:ClearFocus() end
    end):SetScript("OnReceiveDrag",drop)
    cycle(18,155,182,"Minimum",function() return opt end,"minimum",{1,2,3,5,10,15,20,30,40,50,60,100,200},5)
    cycle(208,155,182,"Items / use",function() return opt end,"per",{1,2,3,4,5,10},1)
    local function save()
        if owner~=supplyBook() then status="List changed. Select the item again." return end
        local q=input:GetText() or ""
        local id=q:match("item:(%d+)") or tonumber(q)
        if not id and q~="" then
            local results=R.BagMatches(q)
            if #results==1 then id=results[1].id end
        end
        if R.SetStock(id,opt.minimum,opt.per) then
            input:SetText("") input:ClearFocus() picking=false reset() status="Saved #"..id
        else status="Select one item or enter a valid ID." end
    end
    b(398,155,185,"Save item",save)
    input:SetScript("OnEnterPressed",function() if not InCombatLockdown() then R.Track() save() f.refresh() end end)
    local controls={}
    text(18,201,565,function()
        if owner~=supplyBook() then
            owner=supplyBook() input:SetText("") input:ClearFocus() picking=false reset() opt.minimum=5 opt.per=1
            status="List changed. Select an item."
        end
        local q=input:GetText() or ""
        if picking then
            list=R.BagMatches(q:match("item:(%d+)") or q)
            if classOnly then for j=#list,1,-1 do if list[j].rank~=1 then table.remove(list,j) end end end
        else
            list={}
            for _,r in ipairs(R.StockList()) do if not opt.shopping or r.need>0 then list[#list+1]=r end end
        end
        if offset>=#list then offset=0 end
        local y=242+math.min(6,#list-offset)*37-(#list<=6 and 39 or 0)
        for i,btn in ipairs(controls) do
            btn:ClearAllPoints() btn:SetPoint("TOPLEFT",18+((i-1)%2)*288,-y-math.floor((i-1)/2)*39)
            if i<=2 then btn:SetShown(#list>6) end
        end
        f.height=y+200 f:SetHeight(f.height)
        local caption=picking and (classOnly and "Class supplies" or "Bags") or mode()..(opt.shopping and " shopping" or "")
        if InCombatLockdown() or R.SafeMode() then return "Inventory paused" end
        if not C_Item or not C_Item.GetItemCount or picking and not C_Container then return "Bag information unavailable" end
        if status~="" then return caption.."    "..status end
        if #list==0 then
            return caption.."    "..(picking and "No matches" or opt.shopping and "No shortages listed" or "Choose from bags to start your list.")
        end
        return caption.."    "..(offset+1).."-"..math.min(#list,offset+6).." of "..#list.."    Owned / minimum    |cffffbf75Buy|r"
    end,"GameFontNormal")
    for i=1,6 do
        local y=233+(i-1)*37
        local line,action
        line=b(18,y,462,function()
            local r=list[offset+i] line:SetShown(r~=nil) action:SetShown(r~=nil)
            if not r then return "" end
            local min=r.minimum or opt.minimum
            local need=r.count and math.max(0,min-r.count)
            return "|T"..r.icon..":19:19|t "..(r.rank==1 and "|cffffd16a* |r" or "")..r.name.."    "..(r.count or "?").."/"..min..(need and need>0 and "   |cffffa067Buy "..need.."|r" or "")..(r.uses and "   "..r.uses.." uses" or "")
        end,function()
            local r=list[offset+i]
            if r and (not r.book or r.book==supplyBook()) then opt.minimum=r.minimum or opt.minimum opt.per=r.per or opt.per choose(r.id) end
        end)
        line:HookScript("OnEnter",function()
            local r=list[offset+i]
            if r and not InCombatLockdown() then GameTooltip:SetOwner(line,"ANCHOR_RIGHT") GameTooltip:SetItemByID(r.id) GameTooltip:Show() end
        end)
        line:HookScript("OnLeave",function() GameTooltip:Hide() end)
        action=b(488,y,95,function() return picking and "Select" or "Remove" end,function()
            local r=list[offset+i]
            if r then
                if picking then choose(r.id)
                elseif r.book==supplyBook() then supplyBook()[r.id]=nil reset() end
            end
        end)
    end
    controls[1]=b(18,460,277,"Previous",function() offset=math.max(0,offset-6) end)
    controls[2]=b(306,460,277,"Next",function() if offset+6<#list then offset=offset+6 end end)
    controls[3]=b(18,500,277,"Add weapon supplies",function()
        local c=R.Kit() local n=0
        for _,id in pairs({c.mainSupply,c.offSupply}) do
            if id and not supplyBook()[id] and R.SetStock(id,opt.minimum,opt.per) then n=n+1 end
        end
        picking=false reset() status=n>0 and "Weapon supplies added." or "No new supplies. Check Weapons."
    end)
    controls[4]=b(306,500,277,"Configure weapons",function() R.OpenOptionsWindow("weapons") end)
    controls[5]=cycle(18,540,277,"Merchant reminders",cfg,"vendorList",{false,true},false)
    controls[6]=cycle(306,540,277,"Low stock alerts",cfg,"stockAlerts",{false,true},false)
    controls[7]=b(18,580,277,"Browse class supplies",function() picking=true classOnly=true input:SetText("") reset() end)
    controls[8]=text(306,580,277, "Suggested    "..(tips[select(2,UnitClass("player"))] or "Food and potions"))
end)
