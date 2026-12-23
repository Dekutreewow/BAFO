local _,R=...
local N,W=R.WellMet,R.WellMet.WM
local function plain(v) if not issecretvalue(v) then return v end end
local function build()
    if R.SafeMode() or InCombatLockdown() or not N.AurasReadable() or not IsInGroup() then return "Join a group outside combat to preview." end
    local roster,manual,peers,suggest=R.TeamData()
    local lines,plan,counts,roles={}, {},{},{}
    local providers,conflicts=0,0
    local req=N.Requests.Active() or {}
    for id,c in pairs(roster) do
        if c.class=="PALADIN" then
            providers=providers+1
            local p=peers[id]
            if p and GetTime()-p.at<300 then
                local k=p.key:gsub("^GREATER_","")
                if roles[k] then conflicts=conflicts+1 end
                roles[k]=true
            end
        end
    end
    for id,c in pairs(roster) do
        if not plain(UnitIsUnit("player",c.unit)) and c.class and plain(UnitIsConnected(c.unit)) and plain(UnitIsDeadOrGhost(c.unit))==false then
            local key,why=suggest(c,roster)
            local explicit=manual[id] or R.SavedBuff and R.SavedBuff(id)
            local note=explicit and "Manual · "..explicit or req[id] and "Request · "..req[id].buff
            local current=N.AssignValue(W.db.party,"assign",c.class)
            if not note and current=="NONE" then note="Skipped by class rule" end
            if not note then
                for _,field in ipairs(N.RankedBlessingFields) do
                    if W.db.party[field] and W.db.party[field][c.class]~=nil then
                        note="Custom grid · "..current
                        break
                    end
                end
            end
            if not note and key then
                plan[id]=key
                local group=c.class.."/"..key
                counts[group]=(counts[group] or 0)+1
                note=current.." > "..key
                if roles[(current:gsub("^GREATER_",""))] then note=note.."  (overlap)" conflicts=conflicts+1 end
            end
            lines[#lines+1]=(c.name or c.unit).."    "..(note or why or "No eligible blessing")
        end
    end
    table.sort(lines)
    for group,count in pairs(counts) do
        local k=group:match("/(.+)")
        local b=W.caster.buffs["GREATER_"..k]
        if count>=3 and b and N.IsKnown(b) and C_Spell.GetSpellCastCount and (plain(C_Spell.GetSpellCastCount(b.name)) or 0)>0 then
            table.insert(lines,1,"Consider "..b.name.." for "..group:match("^[^/]+").." ("..count..")")
        end
    end
    table.insert(lines,1,providers.." Paladins   ·   "..conflicts.." possible overlaps")
    return table.concat(lines,"\n"),plan
end
R.BlessingPlan=build
R.ExtraKeywords.optimize="greater blessings kings might wisdom paladin overlap"
R.SuitePage("optimize","Optimize assignments",2.18,1430,function(f,text,b,cycle)
    local preview,plan,status=nil,nil,""
    b(18,58,180,"Preview",function() preview,plan=build() status="" end)
    b(206,58,180,"Apply preview",function()
        local current,checked=build()
        if not plan or not checked or preview~=current then status="Preview again. The group or coverage changed." return end
        for id,key in pairs(plan) do if checked[id]~=key then status="Roster changed. Preview again." return end end
        local _,manual=R.TeamData()
        for id,key in pairs(plan) do manual[id]=key end
        status="Applied to this group only." plan=nil R.RefreshHUD()
    end)
    b(394,58,184,"Assignment grid",function() R.OpenGrid("party") end)
    text(18,105,564,"Temporary suggestions keep requests, manual overrides and custom grid choices. Greater Blessings are advisory. Choose a preferred blessing per class below.")
    for i,class in ipairs(N.TargetClasses) do
        local function get()
            local c=R.Config()
            if type(c.blessingFirst)~="table" then c.blessingFirst={} end
            return c.blessingFirst
        end
        cycle(18+(i-1)%2*288,184+math.floor((i-1)/2)*38,280,class,get,class,{"Auto","KINGS","MIGHT","WISDOM"},"Auto",function() plan=nil preview=nil end)
    end
    text(18,390,564,function() return status end,"GameFontNormal")
    text(18,425,564,function() return preview or "Click Preview to check this group." end)
    f:HookScript("OnHide",function() preview=nil plan=nil end)
end,function() return W and W.classToken=="PALADIN" end)

