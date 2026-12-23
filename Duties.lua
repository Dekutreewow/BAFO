local _,R=...
local N,W=R.WellMet,R.WellMet.WM
local cfg=R.Config
local inbox,active,shared={},{},{}
local tag,registered,nextSend="BAFO4",false,0
local listener=CreateFrame("Frame")
local function plain(x) if not issecretvalue(x) then return x end end
local function allowed()
    return W and W.caster and not W.caster.selfOnly and cfg().raidShare==true and not R.SafeMode()
end
local function enabled() return allowed() and IsInGroup() and not InCombatLockdown() end
local function valid(c,key)
    local def=c and N.CasterData[c.class]
    if def then for _,k in ipairs(def.order) do if key==k then return true end end end
end
function R.ResetDuties() wipe(inbox) wipe(active) wipe(shared) end
function R.ListenDuties()
    if allowed() then
        if not registered then C_ChatInfo.RegisterAddonMessagePrefix(tag) registered=true end
        listener:RegisterEvent("CHAT_MSG_ADDON")
    else listener:UnregisterEvent("CHAT_MSG_ADDON") R.ResetDuties() end
end
local function fresh(v,roster)
    return GetTime()-v.at<900 and roster[v.owner] and roster[v.sender] and (not v.primary or roster[v.primary])
end
function R.PruneDuties(roster)
    for _,list in ipairs({inbox,active,shared}) do
        for k,v in pairs(list) do
            if not fresh(v,roster) or list~=shared and not plain(UnitIsGroupLeader(roster[v.sender].unit))
                or not IsInRaid() and v.group~=1 or not valid(roster[v.owner],v.key) then list[k]=nil
            elseif v.primary then v.standby=plain(UnitIsConnected(roster[v.primary].unit))~=false end
        end
    end
end
local function signature(v) return v.owner.."/"..v.group.."/"..v.key end
local function receive(_,_,prefix,msg,channel,sender)
    if not enabled() or issecretvalue(prefix) or issecretvalue(msg) or issecretvalue(sender) or issecretvalue(channel) then return end
    if prefix~=tag or channel~=(IsInRaid() and "RAID" or "PARTY") or type(msg)~="string" or #msg>220 or not sender then return end
    local op,id,group,key,backup=msg:match("^([OS])|([%w%-]+)|([1-8])|([A-Z_]+)|([%w%-]*)$")
    if not op or not IsInRaid() and group~="1" then return end
    local roster=R.TeamData()
    local me=plain(UnitGUID("player"))
    local source
    for guid,c in pairs(roster) do
        if c.name and (c.name==sender or c.name.."-"..GetNormalizedRealmName()==sender) then source=guid break end
    end
    if not source or source==me or not valid(roster[id],key) then return end
    if backup~="" and (backup==id or not valid(roster[backup],key)) then return end
    local v={sender=source,owner=id,group=tonumber(group),key=key,at=GetTime()}
    if op=="S" and id==source then
        shared[signature(v)]=v
    elseif op=="O" and (id==me or backup==me) and plain(UnitIsGroupLeader(roster[source].unit)) then
        if backup==me then v.primary=id v.owner=me v.standby=true end
        inbox[signature(v)]=v
    end
end
listener:SetScript("OnEvent",function(...) R.Guard("Raid duties",receive,...) end)
R.ReceiveDuty=receive
function R.DutyPriority(entry)
    if not next(active) or not enabled() or entry.cand.tier~=1 then return false end
    for _,v in pairs(active) do
        if not v.standby and v.key==entry.buff.key and GetTime()-v.at<900 and R.Subgroup(entry.cand)==v.group then return true end
    end
    return false
end
local function send(op,id,g,k,backup)
    if not enabled() then return "Enable sharing and join a group first." end
    if GetTime()<nextSend then return "Wait five seconds between messages." end
    local roster=R.TeamData()
    if not valid(roster[id],k) or not IsInRaid() and g~=1 then return "Check recipient, subgroup and spell." end
    if backup and (id==backup or not valid(roster[backup],k)) then return "Choose a different compatible backup." end
    if op=="O" and not plain(UnitIsGroupLeader("player")) then return "Only the group leader can offer duties." end
    local msg=table.concat({op,id,g,k,backup or ""},"|")
    nextSend=GetTime()+5
    local result=C_ChatInfo.SendAddonMessage(tag,msg,IsInRaid() and "RAID" or "PARTY")
    if result==0 and op=="S" then
        local own={sender=id,owner=id,group=g,key=k,at=GetTime()}
        shared[signature(own)]=own
    end
    return result==0 and "Sent to group. Offers require local acceptance." or "Unable to send."
end
local function accept(v)
    if not v or not enabled() then return "No active offer." end
    local roster=R.TeamData()
    if not fresh(v,roster) or not plain(UnitIsGroupLeader(roster[v.sender].unit)) then return "Offer expired." end
    if not N.IsKnown(W.caster.buffs[v.key]) then return "Spell not learned." end
    local id=signature(v)
    active[id]=v inbox[id]=nil
    R.PruneDuties(roster) R.RefreshHUD()
    return "Accepted locally. Share separately to announce."
end
function R.AcceptDuty(v)
    if not v then local _,first=next(inbox) v=first end
    if not v or inbox[signature(v)]~=v then return "No active offer." end
    return accept(v)
end
function R.Acknowledge()
    if not enabled() then return "Enable sharing and join a group first." end
    local roster=R.TeamData()
    R.PruneDuties(roster)
    local latest
    for _,v in pairs(active) do
        if not v.primary and (not latest or latest.at<v.at) then latest=v end
    end
    if not latest then return "No accepted primary duty." end
    return send("S",latest.owner,latest.group,latest.key)
end
R.ExtraKeywords.duties="leader backup subgroup accept reject raid assignments"
R.SuitePage("duties","Raid duties",2.19,1080,function(f,text,b,cycle)
    local recipient,backup,key,status=nil,nil,nil,""
    local group=1
    local function browse(previous,empty)
        local list={}
        for id,c in pairs(R.TeamData()) do
            local def=N.CasterData[c.class]
            if def and not def.selfOnly then list[#list+1]=id end
        end
        table.sort(list)
        for i,id in ipairs(list) do if previous==id then return list[i+1] or (not empty and list[1] or nil) end end
        return list[1]
    end
    local function name(id)
        local c=R.TeamData()[id]
        return c and c.name or "—"
    end
    local function chooseSpell()
        local c=R.TeamData()[recipient]
        local def=c and N.CasterData[c.class]
        if not def then key=nil return end
        for i,k in ipairs(def.order) do if k==key then key=def.order[i%#def.order+1] return end end
        key=def.order[1]
    end
    cycle(18,56,270,"Enable duty sharing",cfg,"raidShare",{false,true},false,R.ListenDuties)
    b(304,56,277,"Local readiness report",function() R.OpenOptionsWindow("readiness") end)
    text(18,105,567,"Offer, Share and Acknowledge send a group message with player IDs, spell and subgroup. Received duties require acceptance. They prioritize eligible assignments for 15 minutes and preserve class choices. Backups take priority when the primary disconnects.")
    b(18,208,270,function() return "Recipient    "..name(recipient) end,function() recipient=browse(recipient) key=nil chooseSpell() end)
    b(304,208,277,function() return "Backup    "..name(backup) end,function() backup=browse(backup,true) end)
    b(18,248,270,function() return key or "Choose a recipient" end,chooseSpell)
    b(304,248,277,function() return "Subgroup    "..group end,function() group=group%8+1 end)
    b(18,292,270,"Offer as leader",function() status=send("O",recipient,group,key,backup) end)
    b(304,292,277,"Share my selected duty",function()
        if not key or not W.caster.buffs[key] or not N.IsKnown(W.caster.buffs[key]) then status="Select your learned spell first." return end
        status=send("S",plain(UnitGUID("player")),group,key)
    end)
    text(18,346,565,function() return status end,"GameFontNormal")
    local current
    text(18,393,565,function()
        if not enabled() then return "Sharing is paused." end
        local roster=R.TeamData()
        R.PruneDuties(roster)
        local _,v=next(inbox)
        current=v
        return v and ("Offer from "..name(v.sender).."    "..v.key.."    Group "..v.group..(v.primary and "    Backup" or "")) or "No pending offer."
    end)
    b(18,449,180,"Accept",function() if current and inbox[signature(current)]==current then status=R.AcceptDuty(current) end end)
    b(208,449,180,"Reject",function() if current then inbox[signature(current)]=nil status="Rejected locally." end end)
    b(398,449,180,"Clear local duties",function() R.ResetDuties() R.RefreshHUD() end)
    b(18,497,565,"Acknowledge latest primary duty to group",function() status=R.Acknowledge() end)
    text(18,544,566,function()
        if not enabled() then return "" end
        local roster=R.TeamData()
        local lines,seen={},{}
        for _,list in ipairs({active,shared}) do
            for _,v in pairs(list) do
                local k=v.key:gsub("^GREATER_","").."  ·  Group "..v.group
                local who=roster[v.owner]
                if who then
                    local note=v.standby and "   Standby" or seen[k] and seen[k]~=v.owner and "   Overlap" or ""
                    if not v.standby then seen[k]=v.owner end
                    lines[#lines+1]=(who.name or who.unit).."   "..k..note
                end
            end
        end
        table.sort(lines)
        return #lines>0 and table.concat(lines,"\n") or "No accepted or shared duties yet."
    end)
end,function() return W and W.caster and not W.caster.selfOnly end)

