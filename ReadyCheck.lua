local _,R=...
local cfg=R.Config
local current,preview
local function scan()
    R.ResetAuraCache()
    local set=R.ReminderBook()
    local report={rows={},ok=0,missing=0,unknown=0,at=GetTime(),set=set,
        Players={},Classes={},Subgroups={},Forecast={},Priority={},Consumables={},Unknowns={}}
    local roster,classes,groups={},{},{}
    local raid=IsInRaid()
    local function bucket(t,key)
        if not t[key] then t[key]={name=key,ok=0,missing=0,unknown=0} end
        return t[key]
    end
    for i=1,IsInGroup() and GetNumGroupMembers() or 1 do
        local unit=raid and "raid"..i or i==1 and "player" or "party"..(i-1)
        local name=R.PlainValue(UnitName(unit)) or unit
        local class=R.PlainValue(UnitClass(unit)) or "Unknown"
        local group="Group "..(R.Subgroup({unit=unit}) or "?")
        local r={guid=R.PlainValue(UnitGUID(unit)),token=R.PlainValue(select(2,UnitClass(unit))),subgroup=R.Subgroup({unit=unit}),name=name,unit=unit,ok=0,missing=0,unknown=0,class=bucket(classes,class),group=bucket(groups,group)}
        roster[i]=r
    end
    report.roster=roster
    local due={}
    for _,b in ipairs(R.Catalog()) do
        if type(set[b.name])=="table" and set[b.name].raid then
            local line={effect=b,cells={},name=b.name,icon=b.icon,missing={},missingIds={},unknown={},sources={},ok=0}
            for _,r in ipairs(roster) do
                local unit=r.unit
                local selfOnly=b.weapon or b.pet
                if selfOnly and raid and UnitIsUnit and R.PlainValue(UnitIsUnit(unit,"player")) then unit="player" end
                if R.Applicable(b,unit,set[b.name]) then
                local state,left,_,who,why=R.ReadAura(unit,b)
                line.cells[r]={state=state,left=left,who=who,reason=why}
                local key=state=="Active" and "ok" or state=="Unknown" and "unknown" or "missing"
                for _,t in ipairs({report,r,r.class,r.group}) do t[key]=t[key]+1 end
                local label=b.name.."   /   "..r.name
                if state=="Active" then
                    line.ok=line.ok+1
                    if who then line.sources[who]=true end
                    if left and left<=300 then due[#due+1]={left=left,label=label} end
                else
                    if key=='missing' and r.guid then line.missingIds[r.guid]=true end
                    line[key][#line[key]+1]=r.name
                    if key=="unknown" then
                        if not why then
                            if selfOnly then why="Personal only"
                            elseif not R.PlainValue(UnitIsConnected(unit)) then why="Offline"
                            elseif R.PlainValue(UnitIsDeadOrGhost(unit)) then why="Dead"
                            elseif not R.PlainValue(UnitIsVisible(unit)) then why="Out of sight"
                            else why="Restricted" end
                        end
                        line.cells[r].reason=why
                        table.insert(report.Unknowns,label.."   /   "..why)
                    elseif b.category=="Food" or b.category=="Elixir" or b.category=="Flask" then
                        table.insert(report.Consumables,label)
                    else table.insert(report.Priority,"Missing   "..label) end
                end
                end
            end
            report.rows[#report.rows+1]=line
        end
    end
    local function summarize(src,dst)
        for _,r in pairs(src) do
            dst[#dst+1]=("%s    %d active    %d missing    %d unknown"):format(r.name,r.ok,r.missing,r.unknown)
        end
        table.sort(dst)
    end
    summarize(roster,report.Players)
    summarize(classes,report.Classes)
    summarize(groups,report.Subgroups)
    table.sort(due,function(a,b) return a.left<b.left end)
    for _,v in ipairs(due) do
        local item=R.Countdown(v.left).."   "..v.label
        table.insert(report.Forecast,item)
        table.insert(report.Priority,"Renew   "..item)
    end
    local known=report.ok+report.missing
    report.summary=#report.rows==0 and "Select Raid check on a spell in Personal Buff Tracker."
        or ("BAFO   %s readable coverage   ·   %d missing   ·   %d unknown   ·   %d due in 5 min"):format(known>0 and math.floor(report.ok*100/known).."%" or "No",report.missing,report.unknown,#due)
    current=report preview=nil
    return report
end
function R.ScanReady()
    local ok,report=R.Guard("Readiness",scan)
    if ok then return report end
    current=nil preview=nil
    return {summary="Scan unavailable. Check /bafo health.",rows={}}
end
function R.CurrentReady() if current and current.set==R.ReminderBook() then return current end end
function R.ClearReady() current=nil preview=nil end
local frame=CreateFrame("Frame")
for _,e in ipairs({"READY_CHECK","GROUP_ROSTER_UPDATE","PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED"}) do frame:RegisterEvent(e) end
frame:SetScript("OnEvent",function(_,e)
    R.ClearReady()
    if e=="READY_CHECK" and cfg().autoReady and not R.SafeMode() and not InCombatLockdown() then
        R.Guard("Readiness",function()
            local report=R.ScanReady()
            if not R.Silent() then print(report.summary) end
        end)
    end
end)
R.ExtraKeywords.center="raid readiness ready check consumables providers share missing"
R.SuitePage("center","Readiness Center",2.13,920,function(f,text,b,cycle)
    local offset,selected,status=0,nil,""
    local view={mode="Buffs"}
    local function entries() return current and (current[view.mode] or current.rows) or {} end
    local function check()
        selected=nil offset=0 status="" R.ScanReady()
    end
    cycle(18,55,278,"Scan on ready check",cfg,"autoReady",{false,true},false)
    b(304,55,135,"Recheck",check)
    b(448,55,135,"Pick buffs",function() R.OpenOptionsWindow("tracker") end)
    text(18,104,568,function()
        if current and current.set~=R.ReminderBook() then R.ClearReady() end
        return current and current.summary.."   ("..math.floor(GetTime()-current.at).."s ago)" or "Recheck outside combat for a fresh report."
    end,"GameFontNormal")
    cycle(18,163,262,"View",function() return view end,"mode",{"Buffs","Players","Classes","Subgroups","Forecast","Priority","Consumables","Unknowns"},"Buffs",function() offset=0 selected=nil end)
    text(292,158,294,function()
        local n=#entries()
        return (n>0 and offset+1 or 0).."-"..math.min(n,offset+9).." of "..n.."    Snapshot at scan time"
    end)
    for i=1,9 do
        local button
        button=b(18,214+(i-1)*35,565,function()
            local row=entries()[offset+i]
            button:SetShown(row~=nil)
            if not row then return "" end
            if type(row)=="string" then return row end
            return "|T"..(row.icon or 134400)..":18:18|t   "..row.name.."    "..row.ok.." active    "..#row.missing.." missing    "..#row.unknown.." unknown"
        end,function() selected=offset+i end)
    end
    b(18,540,112,"Prev",function() offset=math.max(0,offset-9) end)
    b(139,540,112,"Next",function() if current and offset+9<#entries() then offset=offset+9 end end)
    b(260,540,157,"Preview report",function()
        if not current or #current.rows==0 or not IsInGroup() then status="Join a group and recheck first." return end
        local msg=current.summary
        for _,row in ipairs(current.rows) do
            local more="   "..row.name.." -"..#row.missing
            if #row.missing>0 and #msg+#more<250 then msg=msg..more end
        end
        preview=msg status=""
    end)
    b(426,540,157,"Send to group",function()
        if not preview or not current or GetTime()-current.at>60 or not IsInGroup() or R.SafeMode() then status="Recheck and preview within 60 seconds." return end
        local message=preview preview=nil
        local ok=pcall(C_ChatInfo.SendChatMessage,message,IsInRaid() and "RAID" or "PARTY")
        status=ok and "Submitted to group chat." or "Chat restricted."
    end)
    text(18,596,566,function()
        return preview or status~="" and status or "Unknowns are excluded from coverage. Priority lists missing buffs before renewals. Check food, flasks and elixirs under Consumables."
    end,"GameFontNormal")
    text(18,710,564,function()
        local v=entries()[selected]
        if type(v)=="string" then return v end
        if not v then return "Preview includes totals and missing spell counts only. No names are shared." end
        local names={}
        for k in pairs(v.sources) do names[#names+1]=k end
        table.sort(names)
        return v.name.."\nProviders    "..table.concat(names,", ").."\nMissing    "..table.concat(v.missing,", ").."\nUnknown    "..table.concat(v.unknown,", ")
    end)
    f:HookScript("OnShow",function() if not current and not InCombatLockdown() then check() end end)
    f:HookScript("OnHide",function() preview=nil end)
end)

