local _,R=...
local N,W=R.WellMet,R.WellMet.WM
local assignments,peers={},{}
local preferred,registered,lastSend
local function plain(v) if not issecretvalue(v) then return v end end
local function roster()
    local units={}
    local raid=IsInRaid()
    for i=raid and 1 or 0,GetNumGroupMembers()-(raid and 0 or 1) do
        local unit=i==0 and "player" or (raid and "raid" or "party")..i
        local id=plain(UnitGUID(unit))
        if id then
            units[id]={unit=unit,guid=id,name=plain(GetUnitName(unit,true)),class=plain(select(2,UnitClass(unit)))}
        end
    end
    return units
end
function R.ResetTeam()
    if R.ResetDuties then R.ResetDuties() end
    if R.ResetBrief then R.ResetBrief() end
    preferred=nil
    wipe(assignments) wipe(peers)
end
function R.PruneTeam()
    if not IsInGroup() then R.ResetTeam() return end
    if not preferred and not next(assignments) and not next(peers) and not R.Config().raidShare then return end
    local all=roster()
    local size=0
    for _ in pairs(all) do size=size+1 end
    if size<GetNumGroupMembers() then return end
    if R.PruneDuties then R.PruneDuties(all) end
    for id in pairs(assignments) do if not all[id] then assignments[id]=nil end end
    for id in pairs(peers) do if not all[id] then peers[id]=nil end end
    if not all[preferred] then preferred=nil end
end
function R.Override(c)
    if c.tier==1 and c.guid and not R.SafeMode() then return assignments[c.guid] or R.SavedBuff and R.SavedBuff(c.guid) or R.RoleChoice and R.RoleChoice(c) end
end
function R.Preferred(c) return preferred~=nil and preferred==c.guid and not R.SafeMode() end
function R.Marker(c)
    local req=W and W.db and N.Requests.Active()
    return (R.Preferred(c) and "|cffffd16a> |r" or "")..(req and req[c.guid] and "? " or "")..
        (R.Owed(c.guid) and "+ " or "")..(R.Override(c) and "* " or "")
end
local function valid(c)
    return not InCombatLockdown() and not R.SafeMode() and c.guid and plain(UnitGUID(c.unit))==c.guid
end
local function suggest(c,all)
    if W.classToken~="PALADIN" or not N.AurasReadable() then return end
    local role=UnitGroupRolesAssigned and plain(UnitGroupRolesAssigned(c.unit))
    local first=role=="TANK" and "KINGS" or role=="HEALER" and "WISDOM"
        or (c.class=="ROGUE" or c.class=="WARRIOR" or c.class=="HUNTER") and "MIGHT" or "WISDOM"
    local options=R.Config().blessingFirst
    local custom=type(options)=="table" and options[c.class]
    if custom=="KINGS" or custom=="MIGHT" or custom=="WISDOM" then first=custom end
    local held={}
    local states={}
    for _,key in ipairs({"MIGHT","KINGS","WISDOM"}) do
        local b=W.caster.buffs[key]
        states[key]=N.AuraState(c.unit,b)
        if not states[key] then return nil,"Unknown" end
        if states[key]=="mine" then return nil,"Maintaining "..key end
    end
    for id,p in pairs(peers) do
        if all[id] and GetTime()-p.at<300 then held[(p.key:gsub("^GREATER_",""))]=true end
    end
    local order={first,"KINGS"}
    if c.class~="ROGUE" and c.class~="MAGE" and c.class~="PRIEST" and c.class~="WARLOCK" then order[#order+1]="MIGHT" end
    if c.class~="ROGUE" then order[#order+1]="WISDOM" end
    for _,k in ipairs(order) do
        local spell=W.caster.buffs[k]
        if not held[k] and N.IsKnown(spell) and states[k]=="absent" then return k end
    end
end
function R.TeamData() return roster(),assignments,peers,suggest end
local function choose(c,key)
    if not valid(c) or c.tier~=1 then return end
    assignments[c.guid]=key
    R.RefreshHUD()
end
local function click(self,button)
    local c=self.recipient
    if not valid(c) then return end
    if button=="LeftButton" then
        if preferred==c.guid then preferred=nil else preferred=c.guid end
        R.RefreshHUD()
    elseif c.tier==1 then
        MenuUtil.CreateContextMenu(self,function(_,menu)
            menu:CreateTitle(c.name or c.unit)
            local function option(label,key)
                menu:CreateRadio(label,function() return assignments[c.guid]==key end,function() choose(c,key) end)
            end
            option("Default",nil)
            local rec=suggest(c,roster())
            for _,key in ipairs(W.caster.order) do
                local spell=W.caster.buffs[key]
                if not spell.independent and not spell.selfOnly and N.IsKnown(spell) then
                    option(spell.name..(rec==key and "  (suggested)" or ""),key)
                end
            end
            option("Exclude from this group","NONE")
        end)
    end
end
local function hover(self)
    local c=self.recipient
    GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
    GameTooltip:AddLine(c.name or c.unit)
    if R.RebuffReason and R.RebuffReason(c) then GameTooltip:AddLine(R.RebuffReason(c),.4,1,.65) end
    for _,row in ipairs(self.entries) do
        local a=row.b and valid(c) and N.AurasReadable() and N.AuraTimes(c.unit,row.b)
        GameTooltip:AddDoubleLine(row.b and row.b.name or "Status",row.state..(row.left and "  "..R.Clock(row.left) or ""))
        if a then
            GameTooltip:AddLine("Current   "..(a.name or "Buff").."   ·   "..(a.caster or a.source or "Unknown"))
            if type(a.left)=="number" then GameTooltip:AddLine("Remaining   "..R.Clock(a.left)) end
        end
        local action=({"Eligible on keypress","Renew soon","Skip until resolved","Keep current buff","Review class assignments"})[row.rank]
        GameTooltip:AddLine(action or row.state,.84,.84,.84)
    end
    if valid(c) then
        GameTooltip:AddLine("Left-click to toggle priority",1,.8,.4)
        if c.tier==1 then GameTooltip:AddLine("Right-click to assign or exclude",1,.8,.4) end
    end
    GameTooltip:Show()
end
function R.BindRow(parent,button,c,entries,y)
    if not button then
        button=CreateFrame("Button",nil,parent)
        if y then button:SetPoint("TOPLEFT",10,-y) button:SetSize(454,22) else button:SetAllPoints() end
        button:RegisterForClicks("LeftButtonUp","RightButtonUp")
        button:SetScript("OnClick",click)
        button:SetScript("OnEnter",hover)
        button:SetScript("OnLeave",function(s) if GameTooltip:IsOwned(s) then GameTooltip:Hide() end end)
    end
    button.recipient=c button.entries=entries
    button:SetShown(c~=nil and not R.Config().through and not R.moving)
    return button
end
local prefix="BAFO3"
local listener=CreateFrame("Frame")
local function receive(_,_,tag,key,channel,sender)
    if R.Config().shareRole~=true or R.SafeMode() or InCombatLockdown() then return end
    if issecretvalue(tag) or issecretvalue(key) or issecretvalue(channel) or issecretvalue(sender) then return end
    if tag~=prefix or (channel~="PARTY" and channel~="RAID") or type(key)~="string" or #key>32 or not sender then return end
    for id,c in pairs(roster()) do
        if c.name and (c.name==sender or c.name.."-"..GetNormalizedRealmName()==sender) and id~=plain(UnitGUID("player")) then
            local def=N.CasterData[c.class]
            if def then
                for _,k in ipairs(def.order) do if key==k then peers[id]={key=k,at=GetTime()} return end end
            end
        end
    end
end
listener:SetScript("OnEvent",function(...) R.Guard("Coordination",receive,...) end)
function R.Listen()
    if R.ListenDuties then R.ListenDuties() end
    if W and R.Config().shareRole==true and not R.SafeMode() then
        if not registered then C_ChatInfo.RegisterAddonMessagePrefix(prefix) registered=true end
        listener:RegisterEvent("CHAT_MSG_ADDON")
    else listener:UnregisterEvent("CHAT_MSG_ADDON") wipe(peers) end
end
local function report()
    if R.SafeMode() or InCombatLockdown() or not N.AurasReadable() then return "Coverage paused." end
    if not IsInGroup() then return "Join a party or raid to see providers and missing buffs." end
    local all,providers,lines=roster(),{},{}
    for id,c in pairs(all) do
        if c.class==W.classToken then
            local p=peers[id]
            providers[#providers+1]=(c.name or c.unit)..(p and GetTime()-p.at<300 and " ("..p.key..")" or "")
        end
    end
    table.sort(providers)
    lines[1]="Same class   "..table.concat(providers,", ")
    for _,k in ipairs(W.caster.order) do
        local b=W.caster.buffs[k]
        if not b.greater and N.IsKnown(b) then
            local missing,unknown,seen,names=0,0,{},{}
            for _,c in pairs(all) do
                if not plain(UnitIsConnected(c.unit)) or plain(UnitIsDeadOrGhost(c.unit))~=false then unknown=unknown+1
                else
                    local a=N.AuraTimes(c.unit,b)
                    if a then
                        local who=a.caster or a.source or "unknown"
                        if not seen[who] then names[#names+1]=who seen[who]=true end
                    elseif N.AuraState(c.unit,b)=="absent" then missing=missing+1 else unknown=unknown+1 end
                end
            end
            table.sort(names)
            lines[#lines+1]=b.name.."   "..missing.." without   "..unknown.." unknown   "..table.concat(names,", ")
        end
    end
    return table.concat(lines,"\n\n")
end
R.ExtraKeywords.coordination="paladin provider coverage roles might wisdom kings exclusion"
R.SuitePage("coordination","Group coordination",8.1,750,function(f,text,b,cycle)
    local cfg=R.Config
    cycle(18,58,278,"Protect existing buffs",cfg,"protect",{false,true},false,R.RefreshHUD)
    cycle(305,58,278,"Lock panels",cfg,"lockPanels",{false,true},false,R.RefreshHUD)
    b(18,100,278,"Monitor settings",function() R.OpenOptionsWindow("displays") end)
    b(305,100,278,"Clear group overrides",function() R.ResetTeam() R.RefreshHUD() end)
    text(18,149,558,"Left-click a monitor row to prefer that player (>). Right-click for a temporary assignment (*) or exclusion. Requests (?) and recent buffers (+) are marked. A request for no buffs always wins.")
    text(18,231,560,"Optional BAFO role sharing   ·   Group only, expires in 5 minutes","GameFontNormal")
    if W.classToken=="PALADIN" then b(18,685,270,"Optimize Assignments",function() R.OpenOptionsWindow("optimize") end) end
    local status=""
    cycle(18,266,180,"Enable sharing",cfg,"shareRole",{false,true},false,R.Listen)
    cycle(204,266,220,"Role",cfg,"roleKey",W.caster.order,W.caster.order[1])
    b(430,266,150,"Share my role",function()
        local key=cfg().roleKey or W.caster.order[1]
        if cfg().shareRole~=true or R.SafeMode() or not IsInGroup() then status="Enable sharing and join a group first." return end
        if not W.caster.buffs[key] or W.caster.buffs[key].selfOnly or not N.IsKnown(W.caster.buffs[key]) then status="Choose a learned spell." return end
        if lastSend and GetTime()-lastSend<10 then status="Wait 10 seconds between updates." return end
        lastSend=GetTime()
        local result=C_ChatInfo.SendAddonMessage(prefix,key,IsInRaid() and "RAID" or "PARTY")
        status=result==0 and "Shared "..key or "Could not share this role."
    end)
    text(18,309,560,function() return status~="" and status or "Only Share my role sends a spell key. Received roles are suggestions." end)
    local nextRead,summary=0,""
    f:HookScript("OnShow",function() nextRead=0 end)
    text(18,355,560,function()
        if R.SafeMode() or InCombatLockdown() then return "Coverage paused." end
        if GetTime()>=nextRead then summary=report() nextRead=GetTime()+4 end
        return summary
    end)
end,function() return W and W.caster and not W.caster.selfOnly end)

