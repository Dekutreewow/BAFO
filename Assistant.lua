local _,R=...
local N,W=R.WellMet,R.WellMet.WM
local cfg=R.Config
local function plain(x) if not issecretvalue(x) then return x end end
function R.ManaCost(b)
    if not C_Spell.GetSpellPowerCost or InCombatLockdown() then return end
    local costs=plain(C_Spell.GetSpellPowerCost(b.spellID or b.id or b.name))
    if not costs or issecrettable(costs) then return end
    for _,v in ipairs(costs) do
        if not issecretvalue(v) and not issecrettable(v) and plain(v.type)==0 then return plain(v.cost) end
    end
end
local known,recent,initialized={},{},false
function R.ObserveRoster(reset)
    if not W then return end
    if reset or not IsInGroup() then wipe(known) wipe(recent) initialized=false end
    if not IsInGroup() then return end
    local now,seen=GetTime(),{}
    local raid=IsInRaid()
    for i=1,GetNumGroupMembers()-(raid and 0 or 1) do
        local u=(raid and "raid" or "party")..i
        local id=plain(UnitGUID(u))
        if id and not plain(UnitIsUnit(u,"player")) then
            local dead=plain(UnitIsDeadOrGhost(u))
            seen[id]=true
            if dead~=nil then
                if initialized and known[id]==nil and not dead then recent[id]={why="New member",at=now}
                elseif known[id]==true and not dead then recent[id]={why="Revived",at=now} end
                known[id]=dead
            end
        end
    end
    for id in pairs(known) do if not seen[id] then known[id]=nil recent[id]=nil end end
    initialized=true
end
function R.RebuffReason(c)
    local v=c.tier==1 and recent[c.guid]
    if v and GetTime()-v.at<45 and cfg().rebuff~=false and not R.SafeMode() then return v.why end
end
function R.Threshold(b,default)
    local t=cfg().spellRefresh
    local v=type(t)=="table" and tonumber(t[b.key])
    return v and v>=0 and v<=100 and v or default
end
local function cause(v)
    local c=v.cand
    local role=UnitGroupRolesAssigned and plain(UnitGroupRolesAssigned(c.unit))
    local why=v.preferred and "Preferred" or v.duty and "Raid duty" or v.rebuff or v.back and "Buff back" or R.Override(c) and "Assigned" or v.favorite and "Favorite" or v.refresh and "Expiring" or "Missing"
    if v.spellPriority=="High" then why=why.."   High" end
    return why..(role and role~="NONE" and "  "..role or "")
end
R.CastReason=cause
function R.Queue(best,eligible)
    local q,groups,full={},{},{}
    local total,cost,unknown=0,0,false
    if not best then return q,0 end
    local costs,buckets,ids,spent={}, {},{},{}
    local base=0
    local function price(b)
        if costs[b.name]==nil then costs[b.name]=R.ManaCost(b) or false end
        return costs[b.name]
    end
    for i,v in ipairs(eligible) do
        local g=v.cand.tier~=2 and R.Subgroup(v.cand)
        if g then
            local id=g.."|"..v.buff.key
            ids[i]=id
            buckets[id]=buckets[id] or {}
            table.insert(buckets[id],v)
        end
        local p=price(v.buff)
        if p then base=base+p else unknown=true end
    end
    for i,entry in ipairs(eligible) do
        local id=ids[i]
        if not groups[id] then
            local v=i==1 and best or entry
            if id and i>1 and cfg().groupSpell and #buckets[id]>=3 then
                local upgraded=R.UpgradeSpell(v,buckets[id])
                if upgraded then
                    local b=upgraded.buff
                    local count=C_Spell.GetSpellCastCount(b.id)
                    if not issecretvalue(count) and count and count>(spent[b.name] or 0) then v=upgraded end
                end
            end
            if v.buff.groupCast and id then
                groups[id]=true
                spent[v.buff.name]=(spent[v.buff.name] or 0)+1
            elseif id then table.remove(buckets[id],1) end
            total=total+1
            full[#full+1]=v
            if #q<3 then q[#q+1]=v end
            local p=price(v.buff)
            if p then cost=cost+p else unknown=true end
        end
    end
    return q,total,not unknown and cost or nil,not unknown and base-cost or nil,full
end
function R.DrawQueue(box,best,eligible,reason,rows,brief)
    local opts=cfg()
    local active=opts.queue~=false and not R.SafeMode()
    local q,total,cost
    if brief then q,total,cost=brief.q,brief.n,brief.cost elseif active then q,total,cost=R.Queue(best,eligible) end
    local ok,all=R.GroupCoverage(rows)
    local done=ok==all
    for _,r in ipairs(rows) do if r.rank<4 and not r.excluded then done=false break end end
    if not R.moving and opts.hideDone~=false and not reason and not best and done and (all>0 or #rows>0) then box:Hide() return end
    if not box.detail then box.detail={} end
    local lines={}
    if active then
        if best then lines[1]=cause(best)..(best.buff.groupCast and "   Group cast" or "") end
        for i=2,#q do
            local v=q[i]
            lines[#lines+1]=i..".  "..v.buff.name.."  >  "..(v.cand.name or v.cand.unit)
        end
        local mana=UnitPower and plain(UnitPower("player",0))
        lines[#lines+1]=(best and total.." eligible" or "No cast queued")..(all>0 and ("   Group %d%%"):format(100*ok/all) or "")
        if mana then lines[#lines+1]="Mana "..mana..(cost and "   Estimated cost "..cost or "   Cost unavailable") end
    end
    for i=1,5 do
        local l=box.detail[i]
        if not l then
            l=box:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            l:SetPoint("TOPLEFT",12,-(77+18*(i-1))) l:SetWidth(326) l:SetJustifyH("LEFT") l:SetWordWrap(false)
            box.detail[i]=l
        end
        l:SetText(lines[i] or "")
    end
    box:SetHeight(84+18*#lines)
end
R.ExtraKeywords.assistant="mana cost queue smart rebuff resurrection threshold"
R.SuitePage("assistant","Smart Buff Assistant",2.15,800,function(f,text,b,cycle)
    for i,v in ipairs({{"Next Buff","nextBuff",false},{"Three-cast preview","queue",true},{"Hide when covered","hideDone",true},{"Prefer new and revived","rebuff",true},{"Save mana on refresh","economy",false},{"Longer failed cast delay","backoff",false}}) do
        cycle(18+(i-1)%2*290,58+math.floor((i-1)/2)*39,280,v[1],cfg,v[2],{false,true},v[3],R.RefreshHUD)
    end
    text(18,190,560,"Predictions update as buffs change. Your key checks again before each cast. New and revived members get priority for 45 seconds. Save mana delays early renewals below 30% mana.")
    text(18,270,560,"Refresh at percentage remaining   ·   Default follows Priority","GameFontNormal")
    local function get()
        local p=cfg()
        if type(p.spellRefresh)~="table" then p.spellRefresh={} end
        return p.spellRefresh
    end
    for i,key in ipairs(W.caster.all) do
        local spell=W.caster.buffs[key]
        if not spell.noRefresh then
            cycle(18+(i-1)%2*290,309+math.floor((i-1)/2)*40,280,spell.name,get,key,{"Default",0,5,10,15,20,25,30,40,50,60,75,90},"Default",R.RefreshHUD)
        end
    end
    b(18,715,270,"Reset refresh thresholds",function() cfg().spellRefresh=nil R.RefreshHUD() end)
    b(308,715,270,"Buff strategy",function() R.OpenOptionsWindow("strategy") end)
    text(18,776,560,"Spell priority within missing or expiring buffs","GameFontNormal")
    local function ranks() return R.Map(cfg(),"spellOrder") end
    for i,k in ipairs(W.caster.all) do
        cycle(18+(i-1)%2*290,812+math.floor((i-1)/2)*40,280,W.caster.buffs[k].name,ranks,k,{"High","Normal","Low"},"Normal",R.RefreshHUD)
    end
    f.height=853+math.ceil(#W.caster.all/2)*40
end,function() return W~=nil end)

