local _,root=...
local ns,t=root.WellMet,root.TFTB
local wm=ns.WM
local history,thanked={},{}
root.history=history
root.epoch=0
root.mutedUntil=0

-- Keep references held by the lazy helper pages valid across AceDB switches.
local function replace(dst,src)
    for k in pairs(dst) do if src[k]==nil then dst[k]=nil end end
    for k,v in pairs(src) do
        if type(v)=="table" then
            if type(dst[k])~="table" then dst[k]={} end
            replace(dst[k],v)
        else dst[k]=v end
    end
    return dst
end
function root.Config()
    if not t.db then return {} end
    local p=t.db.profile
    if type(p.bafo)~="table" then p.bafo={} end
    return p.bafo
end
root.CopyInto=replace
local function save()
    if wm and wm.db then t.db.profile.bafoHelper=replace({},wm.db) end
end
local function apply()
    wm:InitSelfSpecs()
    if wm.strip then
        wm:ApplyRequests()
        wm:ApplyBuffBack()
        wm:ApplyChatProbe()
        wm:Preview(nil)
        wm:ApplyStrip()
        wm.reposition()
        wm.minimap:SetShown(not wm.db.minimap.hide)
        if wm.refreshOptions then wm.refreshOptions() end
        if wm.refreshSelfOptions then wm.refreshSelfOptions() end
        root.RefreshOptionsNavigation()
    end
end
function root.SyncProfile(event)
    root.epoch=root.epoch+1
    if root.ProfileChanged then root.ProfileChanged(event) end
    if root.Received then root.ClearRecent() end
    wipe(history)
    if not wm or not wm.db then return end
    local p=t.db.profile
    local source=p.bafoHelper
    if type(source)~="table" then
        source=event=="OnProfileReset" and {} or WellMetDB.profile
    end
    replace(wm.db,source)
    ns.applyDefaults(wm.db,ns.HelperDefaults)
    apply()
    save()
end
function root.BindProfiles()
    if not wm or not wm.db then return end
    -- WellMetDB.profile remains an independent migration snapshot.
    wm.db=replace({},wm.db)
    root.SyncProfile()
    t.db.RegisterCallback(root,"OnProfileShutdown",save)
    t.db.RegisterCallback(root,"OnDatabaseShutdown",save)
end
function root.ResetSection(key)
    if wm and ns.HelperDefaults[key] then
        replace(wm.db[key],ns.HelperDefaults[key])
        if key=="self" then
            for id,setups in pairs(wm.db.selfSpecs or {}) do
                if setups==wm.selfSpecs then wm.db.selfSpecs[id]=nil break end
            end
        end
        apply()
    elseif t.DATABASE_DEFAULTS.profile[key] then
        replace(t.db.profile[key],t.DATABASE_DEFAULTS.profile[key])
        root.epoch=root.epoch+1
        for _,name in pairs(t.OPTIONS_REGISTRY) do LibStub("AceConfigRegistry-3.0"):NotifyChange(name) end
    elseif key=="social" then
        local cfg=root.Config()
        for _,k in ipairs({"once","strict","combine","friends","guild","group","strangers"}) do cfg[k]=nil end
        root.epoch=root.epoch+1
    elseif key=="caster" then
        local cfg=root.Config()
        cfg.icons,cfg.prefix,cfg.details=nil,nil,nil
    end
end
function root.CasterLabel(person)
    local cfg=root.Config()
    local c=cfg.icons and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[person.class]
    local icon=c and ("|TInterface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES:14:14:0:0:256:256:%d:%d:%d:%d|t "):format(c[1]*256,c[2]*256,c[3]*256,c[4]*256) or ""
    return (cfg.prefix or "Cast by:").." "..icon..person.name
end
function root.Record(guid,name,id)
    if issecretvalue(guid) or issecretvalue(name) or issecretvalue(id) or not guid or not id then return end
    if root.Received then root.Received(guid,id) end
    if root.LogBuff and root.Config().analytics and not issecretvalue(id) and id then root.LogBuff("received",name,C_Spell.GetSpellName(id)) end
    if not root.Config().history or not guid or not name then return end
    local spell=C_Spell.GetSpellName(id)
    if not t.IsPlain(spell) then return end
    local token
    if GetPlayerInfoByGUID and not InCombatLockdown() and not issecretvalue(guid) then
        local ok,_,class=pcall(GetPlayerInfoByGUID,guid)
        if ok and not issecretvalue(class) then token=class end
    end
    table.insert(history,1,{class=token,at=GetTime(),clock=date("%H:%M:%S"),guid=guid,name=name,id=id,spell=spell or tostring(id)})
    if #history>50 then table.remove(history) end
end
local function mark(guid,key,ids)
    local seen={}
    if not guid then return end
    for _,r in ipairs(history) do
        if r.guid==guid and not seen[r.id] and (not ids or ids[r.id]) and GetTime()-r.at<120 then
            r[key]=true
            seen[r.id]=true
            if not ids then break end
        end
    end
end
function root.Returned(guid) mark(guid,"returned") end
function root.Thanked(guid,ids)
    if root.Count then root.Count("thanks") end
    if root.NoteResponse then root.NoteResponse(guid) end
    thanked[guid]=true
    mark(guid,"thanks",ids)
end
function root.Mute(minutes)
    root.mutedUntil=GetTime()+minutes*60
    root.epoch=root.epoch+1
end
local function matches(fn,guid)
    if not fn then return false end
    local ok,v=pcall(fn,guid)
    return ok and t.IsPlain(v) and v
end
function root.Audience(guid,group)
    return matches(C_FriendList and C_FriendList.IsFriend,guid) and "friends"
        or matches(IsGuildMember,guid) and "guild" or group and "group" or "strangers"
end
function root.Allows(guid,group)
    if root.CanRespond and not root.CanRespond(guid) then return false end
    local cfg=root.Config()
    if root.Quiet and (root.Quiet() or root.Excluded(guid)) then return false end
    if not guid or GetTime()<root.mutedUntil or (cfg.once and thanked[guid]) then return false end
    local key=root.Audience(guid,group)
    return cfg[key]~=false
end
