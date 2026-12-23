local _,R=...
local N,T=R.WellMet,R.TFTB
local recovered,character,autoSwitch
local function tableAt(t,k)
    if type(t[k])~="table" then t[k]={} end
    return t[k]
end
local function repair(p,d)
    for k,v in pairs(d) do
        if type(v)=="table" then repair(tableAt(p,k),v)
        elseif p[k]~=nil and type(p[k])~=type(v) then p[k]=nil end
    end
end
local anchors={TOP=true,BOTTOM=true,LEFT=true,RIGHT=true,CENTER=true,TOPLEFT=true,TOPRIGHT=true,BOTTOMLEFT=true,BOTTOMRIGHT=true}
function R.Sanitize(p)
    if type(p)~="table" then return end
    if N.HelperDefaults then repair(p,N.HelperDefaults) end
    local s=tableAt(p,"strip")
    if not anchors[s.point] then s.point="TOP" end
    for k,limits in pairs({size={32,72},gap={0,16},opacity={40,100},x={-10000,10000},y={-10000,10000}}) do
        if type(s[k])~="number" or not (s[k]>=limits[1] and s[k]<=limits[2]) then s[k]=nil end
    end
    if type(p.requests)=="table" and type(p.requests.list)=="table" then
        for k,v in pairs(p.requests.list) do
            if type(v)~="table" then p.requests.list[k]=nil
            else for id,r in pairs(v) do if type(r)~="table" or type(r.buff)~="string" then v[id]=nil end end end
        end
    end
end
function R.ValidatePersonal(c)
    if type(c.applications10)~="number" or not (c.applications10>=0 and c.applications10<=60) then c.applications10=nil end
    if type(c.active10)~="string" then c.active10=nil end
    if c.personalLayout~="Icons" and c.personalLayout~="Timers" then c.personalLayout=nil end
    if type(c.reminderSet)~="string" then c.reminderSet=nil end
    for _,k in ipairs({"favoriteOnly11","dedupe11","classReply11","combine11","town11","instance11","travel11","notify11","auto10","vendorPanel","shoppingMini","match10","personal","personalMissing","personalGlow","personalSweep","compactNav","autoReady","autoSet","splitFood","splitSource","manualOrder","onlyMissing","hidePermanent","effectClicks","resumePage","stockAlerts","staged","customThanks","partyThanks","vendorList","splitWeapons","personalThrough","expandIcons"}) do
        if type(c[k])~="boolean" then c[k]=nil end
    end
    for _,key in ipairs({"personalFlow","weaponFlow"}) do
        if not ({Auto=true,Horizontal=true,Vertical=true,Grid=true})[c[key]] then c[key]=nil end
    end
    if c.weaponLayout~="Icons" and c.weaponLayout~="Timers" then c.weaponLayout=nil end
    for _,key in ipairs({"mainSupply","offSupply"}) do
        local n=c[key]
        if type(n)~="number" or not (n>=1 and n<100000000) or n%1~=0 then c[key]=nil end
    end
    local pos=c.personalPos
    if type(pos)~="table" or type(pos.x)~="number" or type(pos.y)~="number" then c.personalPos=nil end
    if type(c.lastPage)~="string" then c.lastPage=nil end
    if type(c.replyDelay)~="number" or not (c.replyDelay>=0 and c.replyDelay<=3600) then c.replyDelay=nil end
    if type(c.snoozeMinutes)~="number" or not (c.snoozeMinutes>=1 and c.snoozeMinutes<=60) then c.snoozeMinutes=nil end
    if c.reminderBooks then
        for _,set in pairs(tableAt(c,"reminderBooks")) do
            if type(set)=="table" then
                for _,item in pairs(set) do
                    if type(item)=="table" then
                        if type(item.enabled)~="boolean" then item.enabled=nil end
                        if type(item.raid)~="boolean" then item.raid=nil end
                        if not ({Minutes=true,Seconds=true,Percent=true})[item.unit] then item.unit=nil end
                        if not ({Auto=true,All=true,Mana=true,Self=true,["My class"]=true})[item.scope] then item.scope=nil end
                        if not ({Off=true,Chat=true,Buff=true,Thunder=true,Speech=true})[item.sound] then item.sound=nil end
                        if type(item.font)~="number" or not (item.font>=10 and item.font<=20) then item.font=nil end
                        if type(item.delay11)~="number" or not (item.delay11>=0 and item.delay11<=600) then item.delay11=nil end
                        local n=tonumber(item.threshold)
                        if not n or not (n>0 and n<=3600) then item.threshold=nil end
                    end
                end
            end
        end
    end
end
function R.Recover()
    if recovered then return end
    recovered=true
    if R.Backup then R.Backup() end
    if type(BAFOData)~="table" then BAFOData={} end
    if type(TFTBDB)~="table" then TFTBDB={} end
    if type(WellMetDB)~="table" then WellMetDB={} end
    if type(WellMetDB.profile)=="table" and WellMetDB.profile.schema==2 then R.Sanitize(WellMetDB.profile) end
    for k,v in pairs(tableAt(TFTBDB,"profileKeys")) do if type(v)~="string" then TFTBDB.profileKeys[k]=nil end end
    for k,p in pairs(tableAt(TFTBDB,"profiles")) do
        if type(p)~="table" then TFTBDB.profiles[k]=nil
        else
            repair(p,T.DATABASE_DEFAULTS.profile)
            R.Sanitize(p.bafoHelper)
            local c=tableAt(p,"bafo")
            R.ValidatePersonal(c)
            if R.Repair10 then R.Repair10(c) end
            if R.ValidateStyle then R.ValidateStyle(c) end
            for _,key in ipairs({"monitorPos","nextPos"}) do
                local a=c[key]
                if type(a)~="table" or type(a.x)~="number" or type(a.y)~="number" then c[key]=nil end
            end
            if type(c.prefix)~="string" then c.prefix=nil end
            for _,key in ipairs({"monitor","nextBuff","through","collapsed","attention","stats","rotate","details","fade"}) do
                if type(c[key])~="boolean" then c[key]=nil end
            end
            for _,key in ipairs({"tone","sort"}) do if type(c[key])~="string" then c[key]=nil end end
        end
    end
end
local function newStats() return {players={},spells={}} end
local recent,session={},newStats()
local function stats(s)
    if s=="session" then return session end
    if s=="character" then return tableAt(character,"stats") end
    if s=="daily" or s=="weekly" then
        local day=math.floor((GetServerTime and GetServerTime() or 0)/86400)
        local period=s=="weekly" and math.floor((day+3)/7) or day
        local container=tableAt(BAFOData,s)
        if container.period~=period then wipe(container) container.period=period end
        return container
    end
    return tableAt(BAFOData,"lifetime")
end
local scopes={"session","character","lifetime","daily","weekly"}
function R.Count(key,guid,spell,mana)
    if not character or not R.Config().stats then return end
    for _,scope in ipairs(scopes) do
        local s=stats(scope)
        s[key]=(tonumber(s[key]) or 0)+1
        if mana then s.mana=(tonumber(s.mana) or 0)+mana elseif key=="given" then s.unknownMana=true end
        if guid then
            local players=tableAt(s,"players")
            if not players[guid] then
                local count=tonumber(s.unique) or 0
                if count<1000 then players[guid]=true s.unique=count+1 else s.capped=true end
            end
        end
        if spell then
            local spells=tableAt(s,"spells")
            spells[spell]=(tonumber(spells[spell]) or 0)+1
        end
    end
end
function R.Stats(scope)
    local s=stats(scope)
    local name,count="—",0
    for spell,n in pairs(tableAt(s,"spells")) do if tonumber(n) and tonumber(n)>count then name,count=spell,tonumber(n) end end
    return {s.given or 0,s.received or 0,tostring(s.unique or 0)..(s.capped and "+" or ""),s.returned or 0,s.thanks or 0,name,tostring(s.mana or 0)..(s.unknownMana and " + ?" or ""),s.samples and s.samples>0 and ("%.0f%%"):format(s.coverage/s.samples) or "—"}
end
local sampled=-60
function R.SampleCoverage(model)
    if not character or not R.Config().stats or GetTime()-sampled<30 then return end
    for _,m in ipairs(model) do
        if m.key=="group" and m.total and m.total>0 and m.state~="unknown" then
            sampled=GetTime()
            for _,scope in ipairs(scopes) do
                local s=stats(scope)
                s.samples=(tonumber(s.samples) or 0)+1
                s.coverage=(tonumber(s.coverage) or 0)+100*m.covered/m.total
            end
        end
    end
end
function R.ResetStats(scope) wipe(stats(scope)) end
function R.ClearRecent() wipe(recent) end
function R.Received(guid)
    if not guid then return end
    local now=GetTime()
    for id,at in pairs(recent) do if now-at>120 then recent[id]=nil end end
    recent[guid]=now
    R.Count("received")
end
function R.Owed(id) return id and recent[id] and GetTime()-recent[id]<=120 end
function R.CastRecorded(p)
    if R.LogBuff then R.LogBuff("given",p.name,p.spell,p.mana,p.savedMana) end
    if p.isSelf then return end
    R.Count("given",p.emoteGUID,p.spell,p.mana)
    if R.Owed(p.emoteGUID) then R.Count("returned") recent[p.emoteGUID]=nil end
end
function R.IsFavorite(id) return character and id and tableAt(character,"favorite")[id]~=nil end
function R.Excluded(id) return character and id and tableAt(character,"excluded")[id]~=nil end
function R.TargetRule(key)
    if R.SafeMode and R.SafeMode() then return end
    if not character or InCombatLockdown() or not UnitIsPlayer("target") or UnitIsUnit("target","player") then return "Target another player." end
    local id,name=UnitGUID("target"),GetUnitName("target",true)
    if issecretvalue(id) or issecretvalue(name) or not id or not name then return "Target unavailable" end
    local list=tableAt(character,key)
    if list[id] then list[id]=nil return name.." removed" end
    list[id]=name
    return name.." added"
end
function R.Rules(key)
    local names={}
    for _,name in pairs(tableAt(character,key)) do names[#names+1]=name end
    table.sort(names)
    return #names>0 and table.concat(names,", ") or "None"
end
R.places={"Solo","Party","Raid","PvP","Town"}
function R.Place()
    local inside,kind=IsInInstance()
    if kind=="pvp" or kind=="arena" then return "PvP" end
    if not inside and IsResting() then return "Town" end
    if IsInRaid() then return "Raid" end
    if IsInGroup() then return "Party" end
    return "Solo"
end
function R.Quiet()
    if R.SafeMode and R.SafeMode() then return true end
    return character and tableAt(character,"quiet")[R.Place()]==true
end
function R.Character() return character end
local function switch()
    if not character or InCombatLockdown() or not character.auto or character.override then return end
    local api=C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup or GetActiveTalentGroup
    local spec=api and api() or 1
    local route=tableAt(character,"specRoutes")[spec]
    local dest=route and T.db.profiles[route] and route or tableAt(character,"routes")[R.Place()] or character.base
    if type(dest)~="string" or dest==T.db:GetCurrentProfile() or not T.db.profiles[dest] then return end
    autoSwitch=true
    local ok,err=pcall(T.db.SetProfile,T.db,dest)
    autoSwitch=false
    if not ok then print("BAFO",err) end
end
R.Switch=switch
function R.ProfileChanged(event)
    if R.ClearReady then R.ClearReady() end
    if R.ResetNotices then R.ResetNotices() end
    if R.ResetTeam then R.ResetTeam() R.Listen() end
    if character and event=="OnProfileChanged" and not autoSwitch and character.auto then character.override=true end
    if R.RefreshHUD then C_Timer.After(0,function() R.RefreshHUD() if R.ResizeMini then R.ResizeMini() end end) end
end
local phrases={"Thanks for %s!","Much appreciated! %s","Thank you for %s!"}
function R.ThanksTemplate()
    local custom=character and character.phrases
    local i=character and tonumber(character.index) or 1
    local text=type(custom)=="table" and custom[i]
    if type(text)=="string" and text~="" then return (text:gsub("%%","%%%%")).." %s" end
    return phrases[i] or phrases[1]
end
function R.SendThanks(name,text,guid,group,id)
    local phrase=guid and R.CustomReply and R.CustomReply(guid,group,id)
    local msg=phrase and T:ReplyPreview(phrase,text) or T:BuildAnnounceMessage("MESSAGE_WHISPER_THANKS",text)
    if not msg or #msg>255 then return false end
    local channel=R.ReplyChannel and R.ReplyChannel(group) or "WHISPER"
    local sent
    if phrase or channel=="PARTY" then
        if R.SafeMode() or not guid or not R.Allows(guid,group) then return false end
        if channel=="PARTY" then
            if not IsInGroup() or IsInRaid() then return false end
            C_ChatInfo.SendChatMessage(msg,"PARTY")
        else C_ChatInfo.SendChatMessage(msg,"WHISPER",nil,name) end
        sent=true
    else sent=T:WhisperThanks(name,text) end
    if sent and character and R.Config().rotate then character.index=((tonumber(character.index) or 1)+math.random(0,1))%3+1 end
    return sent
end
function R.Clock(seconds)
    seconds=math.max(0,math.floor(seconds))
    return ("%d:%02d"):format(math.floor(seconds/60),seconds%60)
end
function R.Details(tip,person,duration,expires,unit)
    if not R.Config().details then return end
    local class=person.class and LOCALIZED_CLASS_NAMES_MALE[person.class]
    if class then tip:AddDoubleLine(CLASS or "Class",class) end
    if not issecretvalue(duration) and type(duration)=="number" and duration>0 then
        if not issecretvalue(expires) and type(expires)=="number" then tip:AddDoubleLine("Remaining",R.Clock(expires-GetTime())) end
        tip:AddDoubleLine("Duration",R.Clock(duration))
    end
    if InCombatLockdown() or type(unit)~="string" then return end
    local function plain(v) if not issecretvalue(v) then return v end end
    if plain(UnitExists(unit)) then
        tip:AddDoubleLine("Source",plain(UnitIsUnit(unit,"player")) and "Self" or plain(UnitInRaid(unit)) and "Raid" or plain(UnitInParty(unit)) and "Party" or "Outside group")
    end
end
function R.Diagnostics()
    local loaded={}
    for _,name in ipairs({"WellMet","ThanksForTheBuff","Thanks-for-the-Buff","NewBuffWhoDis","ElvUI"}) do
        if C_AddOns.IsAddOnLoaded(name) then loaded[#loaded+1]=name end
    end
    return #loaded>0 and table.concat(loaded,", ") or "None detected"
end
function R.Start()
    local id=UnitGUID("player")
    if issecretvalue(id) or not id then id=UnitName("player").."-"..GetRealmName() end
    character=tableAt(tableAt(BAFOData,"characters"),id)
    tableAt(character,"routes")
    tableAt(character,"quiet")
    local ph=tableAt(character,"phrases")
    for i=1,3 do if type(ph[i])~="string" or #ph[i]>80 or ph[i]:find("[|%c]") then ph[i]=nil end end
    for _,key in ipairs({"excluded","favorite","routes"}) do
        local list=tableAt(character,key)
        for k,v in pairs(list) do if type(v)~="string" then list[k]=nil end end
    end
    local events=CreateFrame("Frame")
    local pending,rosterDirty,refreshDirty,resetRoster,suppliesDirty
    for _,e in ipairs({"UNIT_CONNECTION","PARTY_LEADER_CHANGED","ACTIVE_TALENT_GROUP_CHANGED","UNIT_FLAGS","PLAYER_ENTERING_WORLD","PLAYER_DEAD","PLAYER_ALIVE","PLAYER_UNGHOST","GROUP_ROSTER_UPDATE","PLAYER_UPDATE_RESTING","ZONE_CHANGED_NEW_AREA","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED"}) do events:RegisterEvent(e) end
    events:SetScript("OnEvent",function(_,e,unit)
        if e=="UNIT_FLAGS" and (issecretvalue(unit) or type(unit)~="string" or not (unit:match("^raid%d+$") or unit:match("^party%d+$"))) then return end
        if e=="PLAYER_ENTERING_WORLD" then resetRoster=true end
        if e=="UNIT_CONNECTION" or e=="PARTY_LEADER_CHANGED" or e=="GROUP_ROSTER_UPDATE" or e=="PLAYER_REGEN_ENABLED" or resetRoster then rosterDirty=true end
        if e=="ACTIVE_TALENT_GROUP_CHANGED" then refreshDirty=true end
        if e=="PLAYER_REGEN_DISABLED" then if R.RefreshTracker then R.RefreshTracker() end R.moving=false R.UpdateDisplays() return end
        if e=="PLAYER_ENTERING_WORLD" or e=="PLAYER_DEAD" or e=="PLAYER_ALIVE" or e=="PLAYER_UNGHOST" or e=="ZONE_CHANGED_NEW_AREA" then
            refreshDirty=true
            if N.WM then N.WM.pending=nil N.Select.Reset() end
            if N.ClearAuraCache then N.ClearAuraCache() end
            if R.ResetNotices then R.ResetNotices() end
            R.epoch=R.epoch+1
        end
        if rosterDirty or refreshDirty then suppliesDirty=true end
        if pending then return end
        pending=true
        C_Timer.After(.4,function() pending=false
            if rosterDirty and R.PruneTeam and not InCombatLockdown() then R.Guard("Roster",R.PruneTeam) rosterDirty=nil end
            if R.ObserveRoster then R.Guard("Roster",R.ObserveRoster,resetRoster) resetRoster=nil end
            switch()
            if R.RefreshTracker then R.RefreshTracker() R.Guard("Session",R.SessionChanged) end
            if suppliesDirty and R.CheckSupplies and not InCombatLockdown() then suppliesDirty=nil R.Guard("Supplies",R.CheckSupplies) end
            if N.WM and N.WM.strip and not InCombatLockdown() and refreshDirty then
                refreshDirty=nil
                N.WM:RefreshStrip()
            end
            R.UpdateDisplays() end)
    end)
    if R.Listen then R.Guard("Role sharing",R.Listen) end
    if R.RefreshTracker then R.RefreshTracker() end
    R.InitDisplays()
    if R.Ready then R.Ready() end
end
