local _,R=...
local cfg,map=R.Config,R.Map
local last,session,area={},nil,nil
local run={}
local function accumulate(t,name,seconds,up)
    local row=map(map(t,"uptime"),name)
    row.observed=(row.observed or 0)+seconds
    if up then row.up=(row.up or 0)+seconds end
end
local cacheDay,cacheData,cacheUntil,cacheOwner
local function day() return math.floor(GetServerTime()/86400) end
local function data()
    local id=R.PlainValue(UnitGUID("player"))
    if not id then return end
    return map(map(BAFOData,"analytics"),id)
end
local function records()
    local t=data()
    if not t then return {} end
    local days=map(t,"days")
    local cutoff=day()-math.max(1,math.min(90,tonumber(cfg().retainDays) or 28))
    for k in pairs(days) do if type(k)~="number" or k<=cutoff then days[k]=nil end end
    return days
end
local function enabled() return cfg().analytics==true and not R.SafeMode() end
local function today()
    if not enabled() then return end
    local stamp=day()
    if cacheDay==stamp and cacheOwner==cfg() and GetTime()<cacheUntil then return cacheData end
    cacheDay,cacheOwner,cacheUntil=stamp,cfg(),GetTime()+5
    cacheData=map(records(),stamp)
    return cacheData
end
local function inc(t,k,n) t[k]=(tonumber(t[k]) or 0)+(n or 1) end
local function place()
    local inside,kind=IsInInstance()
    return inside and kind=="raid" and "Raid" or inside and kind=="party" and "Dungeon" or R.Place()
end
function R.SessionChanged()
    if R.UpdateClock10 then R.UpdateClock10() end
    if not enabled() then last={} area=nil session=nil return end
    local p=place()
    if p==area then return end
    area=p
    session={kind=p,start=GetServerTime(),given=0,received=0,failed=0}
    local days=today()
    if days then
        local log=map(days,"sessions")
        table.insert(log,1,session) log[21]=nil
    end
end
function R.CastSavings(best,list,cost)
    if not best.buff.groupCast or not cost then return end
    local g=R.Subgroup(best.cand)
    if not g then return end
    local sum=0
    for _,v in ipairs(list) do
        if v.cand.tier~=2 and v.buff.key==best.buff.key and not v.refresh and R.Subgroup(v.cand)==g then
            local single=R.ManaCost(v.buff)
            if not single then return end
            sum=sum+single
        end
    end
    return math.max(0,sum-cost)
end
local function event(kind,name,spell,cost,saved,reason)
    if not enabled() or issecretvalue(name) or issecretvalue(spell) or not spell then return end
    local d=today()
    if not d then return end
    R.SessionChanged()
    inc(d,kind) inc(session,kind) inc(run,kind)
    session.finish=GetServerTime()
    if kind=="failed" then
        local log=map(d,"failures")
        table.insert(log,1,date("%H:%M").."   "..spell.."   "..(name or "?").."   "..reason)
        log[31]=nil return
    end
    inc(map(d,kind.."Spells"),spell)
    inc(map(run,kind.."Spells"),spell)
    if name then inc(map(run,kind.."Players"),name) end
    if name then
        local list=map(d,kind.."Players")
        if list[name] or (d.players or 0)<500 then
            if not list[name] then inc(d,"players") end
            inc(list,name)
        end
    end
    if cost then inc(d,"mana",cost) end
    if saved then inc(d,"saved",saved) end
end
function R.LogBuff(...) R.Guard("Buff history",event,...) end
function R.ObserveUptime(name,state)
    if not enabled() then if next(last) then last={} end return end
    local now=GetTime()
    local old=last[name]
    if state=="Unknown" then last[name]=nil return end
    local current={at=now,active=state~="Missing"}
    last[name]=current
    if old and now-old.at<=5 then
        local d=today()
        if not d then return end
        accumulate(run,name,now-old.at,old.active)
        local sample=map(map(d,"uptime"),name)
        if not current.active and old.active then inc(sample,"missed") end
        inc(sample,"observed",now-old.at)
        if old.active then inc(sample,"up",now-old.at)
        elseif current.active and old.since then
            inc(sample,"gap",now-old.since) inc(sample,"returns")
        end
        if not current.active then current.since=old.since or now end
    elseif not current.active then current.since=now end
end
local function top(t)
    local labels={}
    for k in pairs(t) do labels[#labels+1]=k end
    table.sort(labels,function(a,b) if t[a]==t[b] then return a<b end return t[a]>t[b] end)
    local out={}
    for i=1,math.min(#labels,10) do out[i]=labels[i].."    "..t[labels[i]] end
    return table.concat(out,"\n")
end
function R.InsightReport(view)
    local days=records()
    local totals,series,log={},{},{}
    local period=view=="Weekly" and 7 or 1
    local endDay=day()
    local peak=1
    for i=0,8 do
        local n=0
        local start=period==7 and endDay-(endDay+3)%7-7*i or endDay-i
        for j=start,start+period-1 do
            local d=days[j] or {}
            n=n+(d.given or 0)+(d.received or 0)
        end
        peak=math.max(n,peak)
        series[i+1]={stamp=start,n=n}
    end
    for _,r in ipairs(series) do r.ratio=r.n/peak end
    for i=0,89 do
        local d=days[endDay-i]
        if d then
            if view=="Sessions" or view=="Failures" then
                for _,v in ipairs(d[view:lower()] or {}) do
                    if #log<10 then log[#log+1]=type(v)=="string" and v or date("%m/%d %H:%M",v.start).."   "..v.kind.."   "..v.given.." given   "..v.received.." received   "..v.failed.." failed" end
                end
            elseif view=="Uptime" or view=="Gaps" or view=="Weapons" then
                for k,v in pairs(d.uptime or {}) do
                    local row=map(totals,k)
                    for field,num in pairs(v) do inc(row,field,num) end
                end
            else
                local field=({Given="givenSpells",Received="receivedSpells",Recipients="givenPlayers",Providers="receivedPlayers"})[view]
                if field then for k,num in pairs(d[field] or {}) do inc(totals,k,num) end
                else for _,key in ipairs({"given","received","mana","saved","failed"}) do inc(totals,key,d[key] or 0) end end
            end
        end
    end
    if view=="Gaps" then
        local missing={}
        for k,v in pairs(totals) do
            missing[#missing+1]={n=v.missed or 0,label=("%s   %d gaps   %ds missing"):format(k,v.missed or 0,(v.observed or 0)-(v.up or 0))}
        end
        table.sort(missing,function(a,b) return a.n>b.n end)
        for i=1,math.min(10,#missing) do log[i]=missing[i].label end
        return #log>0 and table.concat(log,"\n") or "No samples yet",series
    end
    if view=="Uptime" or view=="Weapons" then
        for k,v in pairs(totals) do
            if (view=="Uptime" or k:find("hand enhancement")) and #log<10 then log[#log+1]=("%s   %.1f%% up   %s"):format(k,100*(v.up or 0)/math.max(.001,v.observed or 0),v.returns and ("%.1fs average rebuff"):format(v.gap/v.returns) or "No measured return") end
        end
    end
    if view=="Daily" or view=="Weekly" then
        return ("Retained totals    %d given    %d received    %d failures\nEstimated mana    %d spent    %d saved on group casts"):format(totals.given or 0,totals.received or 0,totals.failed or 0,totals.mana or 0,totals.saved or 0),series
    end
    return #log>0 and table.concat(log,"\n") or (view=="Uptime" or view=="Weapons") and "No samples yet" or top(totals),series
end
R.ExtraKeywords.insights="analytics charts uptime failure dungeon session recipients providers history"
R.SuitePage("insights","Buff analytics",4.15,830,function(f,text,b,cycle)
    local opt={view="Daily"}
    cycle(18,57,275,"Record locally",cfg,"analytics",{false,true},false,R.SessionChanged)
    cycle(306,57,276,"Keep days",cfg,"retainDays",{7,14,28,60,90},28,records)
    cycle(18,98,275,"Report",function() return opt end,"view",{"Daily","Weekly","Given","Received","Recipients","Providers","Uptime","Gaps","Weapons","Failures","Sessions"},"Daily")
    local confirm=false
    b(306,98,276,function() return confirm and "Confirm erase" or "Erase character analytics" end,function()
        if confirm then run={} cacheDay=nil local t=data() if t then wipe(t) end last={} area=nil session=nil end
        confirm=not confirm
    end)
    local bars={}
    for i=1,9 do
        local y=410+(i-1)*31
        bars[i]={meter=R.Meter(f,166,y+4,336,.85,.66,.28),label=text(18,y,140,""),n=text(518,y,60,"")}
    end
    text(18,155,562,function()
        local result,series=R.InsightReport(opt.view)
        for i,r in ipairs(series) do
            bars[i].meter(r.ratio)
            bars[i].label:SetText(date("!%Y-%m-%d",r.stamp*86400))
            bars[i].n:SetText(r.n)
        end
        return result~="" and result or "No records yet."
    end)
    text(18,375,565,"Activity   ·   outgoing and incoming buffs by UTC start date","GameFontNormal")
    text(18,711,565,"Uptime samples tracked personal buffs while readable. Savings compare eligible single casts with a successful group spell. Shorter retention removes older records. Session summaries change when your group context changes.")
end)


function R.RestockTarget(id)
    local seconds=run.observed10 or 0
    local n=run.units11 and run.units11[id]
    if seconds>=60 and n then return math.ceil(n*3600/seconds) end
end
function R.RecordUse(r)
    local d=today()
    if not d then return end
    inc(map(run,"units11"),r.id,r.per)
    local price=tonumber(map(cfg(),"prices10")[r.id])
    for _,t in ipairs({d,run}) do
        inc(map(t,"uses"),r.name)
        if price then inc(t,"value",price*r.per) else inc(t,"unpriced") end
    end
end
local function best(t)
    local label,count="-",0
    for n,v in pairs(t) do if v>count then label=n count=v end end
    return label..(count>0 and " ("..count..")" or "")
end
function R.Summary10(view)
    local days=records()
    local out={given=0,received=0,value=0,unpriced=0}
    local function add(d)
        if type(d)~="table" then return end
        for _,key in ipairs({"given","received","value","unpriced","observed10"}) do inc(out,key,tonumber(d[key]) or 0) end
        for _,key in ipairs({"receivedSpells","receivedPlayers","uses"}) do
            for k,n in pairs(d[key] or {}) do inc(map(out,key),k,n) end
        end
        for name,v in pairs(d.uptime or {}) do
            local t=map(map(out,"uptime"),name)
            inc(t,"observed",v.observed or 0) inc(t,"up",v.up or 0)
        end
    end
    if view=="Session" then add(run)
    else for i=0,view=="Today" and 0 or 6 do add(days[day()-i]) end end
    local lines={("%d given    /    %d received"):format(out.given,out.received),
        "Most received    "..best(out.receivedSpells or {}),"Top provider    "..best(out.receivedPlayers or {})}
    local money=math.floor(out.value+.5)
    lines[#lines+1]=("Estimated use cost    %dg %ds %dc    /    %d unpriced uses"):format(math.floor(money/10000),math.floor(money/100)%100,money%100,out.unpriced)
    for _,hand in ipairs({"Main hand enhancement","Off hand enhancement"}) do
        local v=out.uptime and out.uptime[hand]
        lines[#lines+1]=hand.."    "..(v and v.observed>0 and ("%.1f%% up    %ds missing"):format(v.up*100/v.observed,v.observed-v.up) or "No readable samples")
    end
    local items={}
    for name,n in pairs(out.uses or {}) do items[#items+1]=name.."    "..n..(out.observed10 and out.observed10>0 and ("    %.1f / h"):format(n*3600/out.observed10) or "") end
    table.sort(items)
    lines[#lines+1]="Supply uses    /    "..math.floor((out.observed10 or 0)/60).." observed minutes"
    if #items==0 then lines[#lines+1]="No recorded uses" end
    for i=1,math.min(6,#items) do lines[#lines+1]=items[i] end
    return table.concat(lines,"\n\n")
end
local timer=CreateFrame("Frame")
local since
local function tick()
    local now=GetTime()
    if enabled() and not InCombatLockdown() then
        if since and now-since<=75 then
            local d=today()
            if d then inc(d,"observed10",now-since) inc(run,"observed10",now-since) end
        end
        since=now
    else since=nil end
end
timer:RegisterEvent("PLAYER_ENTERING_WORLD")
timer:RegisterEvent("PLAYER_REGEN_ENABLED")
timer:RegisterEvent("PLAYER_REGEN_DISABLED")
timer:SetScript("OnEvent",function() R.Guard("Analytics",tick) end)
local ticking
function R.UpdateClock10()
    if not enabled() then since=nil return end
    if ticking then return end
    ticking=true
    tick()
    C_Timer.After(30,function()
        ticking=nil
        if enabled() then R.Guard("Analytics",R.UpdateClock10) else since=nil end
    end)
end
R.SuitePage("summary","Personal summary",4.14,640,function(f,text,b,cycle)
    local opt={view="Session"}
    cycle(18,52,276,"Time",function() return opt end,"view",{"Session","Today","Last 7 days"},"Session")
    cycle(306,52,276,"Record locally",cfg,"analytics",{false,true},false,function() since=nil tick() R.SessionChanged() end)
    b(18,94,276,"Buff analytics",function() R.OpenOptionsWindow("insights") end)
    b(306,94,276,"Shopping",function() R.OpenOptionsWindow("shopping") end)
    text(18,144,561,"UTC days. Session starts at login or reload. Rates use observed time outside combat. Costs use last seen vendor prices and items per use. Shared spells may only identify one item.")
    text(18,233,564,function() return R.Summary10(opt.view) end,"GameFontNormal")
end)
