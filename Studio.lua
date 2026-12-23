local _,R=...
local W,T=R.WellMet.WM,R.TFTB
local cfg=R.Config
local function history()
    if type(BAFOData.profileHistory)~="table" then BAFOData.profileHistory={} end
    return BAFOData.profileHistory
end
function R.Snapshot()
    if InCombatLockdown() then return end
    local profile=R.CopyInto({},T.db.profile)
    if W then profile.bafoHelper=R.CopyInto({},W.db) end
    local list=history()
    table.insert(list,1,{profile=profile,name=T.db:GetCurrentProfile(),stamp=date("%Y-%m-%d %H:%M")})
    list[6]=nil
end
function R.RestoreSnapshot(i)
    local v=history()[i]
    if InCombatLockdown() or not v or type(v.profile)~="table" then return "Choose a snapshot first." end
    local name="Snapshot "..v.name
    local n=1
    while T.db.profiles[name] do n=n+1 name="Snapshot "..v.name.." "..n end
    T.db.profiles[name]=R.CopyInto({},v.profile)
    return "Created "..name..". Open Profiles to compare."
end
function R.LayoutCode()
    return "BAFOL4-"..C_EncodingUtil.EncodeBase64(C_EncodingUtil.SerializeCBOR(R.LayoutData(cfg())))
end
function R.LoadLayout(code)
    assert(not InCombatLockdown() and type(code)=="string" and #code<24000 and code:sub(1,7)=="BAFOL4-")
    local data=C_EncodingUtil.DeserializeCBOR(C_EncodingUtil.DecodeBase64(code:sub(8)))
    if R.SaveLayout7 then R.SaveLayout7() end
    R.LayoutData(data,true)
end
R.ExtraKeywords.archive="save layout backup copy restore snapshot import export"
R.SuitePage("archive","Layouts & backups",7.45,700,function(f,text,b)
    local index,status=1,""
    text(18,60,566,"Keep up to five local snapshots across profiles. Restoring creates an inactive copy. Your original profile stays selected.")
    b(18,128,177,"Save snapshot",function() R.Snapshot() index=1 status="Saved locally." end)
    b(207,128,177,"Browse older",function() index=index%math.max(1,#history())+1 end)
    b(396,128,177,"Restore a copy",function() status=R.RestoreSnapshot(index) end)
    text(18,186,564,function()
        local v=history()[index]
        return v and (index.."   "..v.stamp.."    "..v.name) or "No snapshots."
    end,"GameFontNormal")
    text(18,247,565,"Layout code   ·   Copy or paste below","GameFontNormal")
    text(18,285,566,"Shares HUD settings, monitor styling, colors, icon order and panel positions. Applying replaces these layout preferences. Assignments, player data and communication settings stay local.")
    local e=CreateFrame("EditBox",nil,f,"InputBoxTemplate")
    e:SetSize(538,30) e:SetPoint("TOPLEFT",27,-375) e:SetMaxLetters(24000) e:SetAutoFocus(false)
    e:SetScript("OnEscapePressed",function() e:ClearFocus() end)
    b(18,427,179,"Export layout",function() e:SetText(R.LayoutCode()) e:SetFocus() e:HighlightText() status="Use Ctrl+C to copy." end)
    b(207,427,179,"Apply pasted layout",function()
        status=pcall(R.LoadLayout,e:GetText()) and "Applied. Undo restores the previous layout." or "Check your layout code."
    end)
    b(396,427,179,"Compare profiles",function() R.OpenOptionsWindow("compare") end)
    text(18,494,565,function() return status end,"GameFontNormal")
    b(18,556,264,"Full profile sharing",function() R.OpenOptionsWindow("sharing") end)
end)
R.ExtraKeywords.personal="performance lightweight dashboard customization color theme appearance scale"
R.SuitePage("personal","Dashboard & style",2.17,590,function(f,text,b,cycle)
    cycle(18,60,275,"Lower panel",cfg,"overviewPanel",{"Recent buffs","Assignments","Queue"},"Recent buffs")
    cycle(305,60,275,"Lightweight mode",cfg,"lightweight",{false,true},false,R.RefreshHUD)
    cycle(18,101,275,"Theme",cfg,"skin",{"Gold","Black","Classic","Class","Midnight","Minimal","Frost","Shadow","Custom"},"Black",function() R.AppearanceChanged() R.RefreshHUD() end)
    cycle(305,101,275,"Reagent warning",cfg,"warnSupplies",{false,true},false)
    text(18,164,565,"Lightweight mode slows background panel updates and periodic reminder scans. Buff key checks and aura events remain immediate. Reagent warnings are local and run on group or zone changes.")
    for i,v in ipairs({{"Fonts and sizing","appearance"},{"Display styles","visual"},{"Live editing","designer"},{"Setup wizard","setup"},{"Layouts & backups","archive"},{"Profiles","compare"},{"Help center","guide"},{"Health report","health"}}) do
        if W or v[2]~="designer" then b(18+(i-1)%2*288,267+math.floor((i-1)/2)*43,277,v[1],function() R.OpenOptionsWindow(v[2]) end) end
    end
end)
local previous,at=nil,-300
function R.CheckSupplies()
    if not W or not cfg().warnSupplies or not IsInGroup() or R.Quiet() or InCombatLockdown() then return end
    local msg=R.ReagentReport()
    if msg:find("^Check supplies") then
        if msg~=previous or GetTime()-at>300 then print("|cffffd16aBAFO|r   "..msg) previous=msg at=GetTime() end
    else previous=nil end
end
local topics={
    {"Simulate casting","Change a fictional player to Missing, then simulate a cast. Try a restricted roster to see why an unknown buff stays unassigned.","practice"},
    {"Track your buffs","Pick a buff, turn on Track selected and Show personal buffs. Enable Raid check separately to include it in a group report.","tracker"},
    {"Pick buffs","Self changes the active specialization. Party / Raid and Others use separate assignments. Open Grid to rank blessings or toggle spells.","grid"},
    {"Test without a group","Open Monitor layout, choose Simulate raid and click a subgroup header. Simulations never assign real players or send chat.","monitor"},
    {"Try reminders","Choose a missing, expiring or unavailable example. End preview to return to live data.","reminders"},
    {"Why was someone skipped?","Hover their monitor row for range, stronger buffs, exclusions and caster details. Open readiness to review outstanding assignments.","readiness"},
    {"Position displays","Enable the floating assistant. Use /bafo move, drag panels until guides align and run /bafo move again.","floating"},
    {"Raid duties","Enable sharing only if you want to receive offers. Select a recipient and spell. Leaders can offer a subgroup duty. Accept or reject locally.","duties"},
    {"Protect your profile","Save a snapshot, edit settings and try Undo. Restore a snapshot to a separate profile before comparing it.","archive"},
    {"Recover from errors","Use /bafo safe to pause optional modules. Copy the local error report from Health. Run the command again to resume.","health"}
}
R.ExtraKeywords.guide="tutorial help testing mode simulated raid safe setup instructions"
R.SuitePage("guide","Help & practice",7.46,824,function(f,text,b)
    local q,step="",1
    local input=CreateFrame("EditBox",nil,f,"InputBoxTemplate")
    input:SetSize(545,27) input:SetPoint("TOPLEFT",26,-65) input:SetAutoFocus(false)
    input:SetScript("OnEscapePressed",function() input:ClearFocus() end)
    input:SetScript("OnTextChanged",function(self) q=self:GetText():lower() step=1 f.refresh() end)
    local function matches()
        local list={}
        for _,v in ipairs(topics) do
            if table.concat(v," "):lower():find(q,1,true) and (W or v[3]=="tracker" or v[3]=="practice" or v[3]=="archive" or v[3]=="health") and
                not (W and W.caster.selfOnly and (v[3]=="duties" or v[3]=="grid" or v[3]=="monitor")) then list[#list+1]=v end
        end
        return list
    end
    text(18,121,568,function()
        local items=matches()
        return items[step] and ("Lesson "..step.." of "..#items.."    "..items[step][1]) or "No matches. Clear the search field."
    end,"GameFontNormal")
    text(18,160,564,function() local v=matches()[step] return v and v[2] or "" end)
    b(18,263,177,"Back",function() step=math.max(1,step-1) end)
    b(207,263,177,"Try this step",function() local v=matches()[step] if v then R.OpenOptionsWindow(v[3]) end end)
    b(396,263,177,"Next",function() step=step%math.max(1,#matches())+1 end)
    text(18,341,563,"Search above or select a lesson. Return to Help & practice after trying a step.","GameFontNormal")
    for i=1,#topics do
        b(18+(i-1)%2*288,417+math.floor((i-1)/2)*42,278,function() local v=matches()[i] return v and v[1] or "—" end,function() if matches()[i] then step=i end end)
    end
end)

