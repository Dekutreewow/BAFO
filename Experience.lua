local _,R=...
local cfg,map=R.Config,R.Map
local function open(k) return function() R.OpenOptionsWindow(k) end end
local function entry(f,x,y,w)
    local e=CreateFrame("EditBox",nil,f,"InputBoxTemplate")
    e:SetAutoFocus(false) e:SetSize(w,29) e:SetPoint("TOPLEFT",x,-y)
    e:SetScript("OnEscapePressed",function() e:ClearFocus() end)
    return e
end
local sent={}
function R.CanRespond(guid)
    if issecretvalue(guid) or not guid or R.PausedThanks() then return false end
    local character=R.Character()
    local block=character and character.dnd
    if type(block)=="table" and block[guid] then return false end
    return not sent[guid] or GetTime()-sent[guid]>=math.max(cfg().dedupe11==false and 0 or 10,tonumber(cfg().replyDelay) or 0)
end
function R.NoteResponse(guid)
    for id,t in pairs(sent) do if GetTime()-t>3600 then sent[id]=nil end end
    sent[guid]=GetTime()
end
local function pool(key)
    local t=cfg().messages8
    if type(t)~="table" or type(t[key])~="string" then return end
    local choices={}
    for part in t[key]:gmatch("[^/]+") do
        local s=part:match("^%s*(.-)%s*$")
        if s~="" and #s<=120 and not s:find("[|%c]") then choices[#choices+1]=s end
    end
    if #choices>0 then return choices[math.random(#choices)] end
end
function R.ReplyText(key,id)
    return id and pool("spell"..id) or pool(key) or pool("All")
end
function R.CustomReply(guid,group,id)
    if cfg().customThanks~=true then return end
    return R.ReplyText(R.Audience(guid,group),id) or (cfg().classReply11 and R.ThemeReply() or nil)
end
function R.ReplyChannel(group)
    if group and cfg().partyThanks==true and IsInGroup() and not IsInRaid() and not InCombatLockdown() then return "PARTY" end
    return "WHISPER"
end
R.ExtraKeywords.etiquette="social dnd cooldown templates whisper party thanks messages random"
R.SuitePage("etiquette","Thank-you messages",3.21,1130,function(f,text,b,cycle)
    R.ThanksTools(text,b,cycle)
    local opt={audience="All"}
    local preview=""
    cycle(18,56,275,"Custom replies",cfg,"customThanks",{false,true},false)
    cycle(306,56,277,"Cooldown (sec)",cfg,"replyDelay",{0,30,60,120,300,600,1800,3600},0)
    cycle(18,99,275,"Party instead of whisper",cfg,"partyThanks",{false,true},false)
    cycle(306,99,277,"Return buff hint",cfg,"returnHint",{false,true},false)
    text(18,151,565,"Existing whisper and emote rules still apply. Party routing applies only to eligible teammate replies in a party outside combat. Keep it off for private replies.")
    local id=entry(f,319,233,250)
    id:SetNumeric(true) id:SetMaxLetters(8)
    local message=entry(f,26,309,548) message:SetMaxLetters(360)
    local function key()
        local n=tonumber(id:GetText())
        return n and n>0 and "spell"..n or opt.audience
    end
    local function load()
        local v=map(cfg(),"messages8")[key()]
        message:SetText(type(v)=="string" and v or "")
    end
    cycle(18,232,275,"For",function() return opt end,"audience",{"All","friends","guild","group","strangers"},"All",load)
    id:HookScript("OnTextChanged",load)
    text(18,277,565,"Optional spell ID above overrides audience. Separate phrases with /")
    b(18,360,176,"Save phrases",function()
        local v=message:GetText()
        if v:find("[|%c]") then preview="Use plain text only." return end
        for part in v:gmatch("[^/]+") do if #part>120 then preview="Use at most 120 bytes per phrase." return end end
        map(cfg(),"messages8")[key()]=v~="" and v or nil
        R.epoch=R.epoch+1 preview="Saved. The buff link is appended." message:ClearFocus()
    end)
    b(205,360,175,"Preview saved",function()
        local phrase=pool(key()) or pool("All") or (cfg().classReply11 and R.ThemeReply())
        preview=(phrase or "Default thank-you").."   [Buff link]"
    end)
    b(390,360,190,"Social settings",open("social"))
    text(18,415,560,function() return preview end,"GameFontNormal")
    b(18,502,275,"Toggle DND for target",function() preview=R.TargetRule("dnd") R.epoch=R.epoch+1 end)
    b(306,502,277,"Provider history",open("history"))
    text(18,557,563,function() return "Do not disturb    "..R.Rules("dnd") end)
    for i=1,5 do
        text(18,665+i*33,565,function()
            local r=R.history[i]
            if not r then return "" end
            local color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[r.class]
            local tag=color and ("|cff%02x%02x%02x"):format(color.r*255,color.g*255,color.b*255) or "|cffffffff"
            return tag..r.name.."|r    "..r.spell..(cfg().returnHint and R.Owed(r.guid) and "    Return buff?" or "")
        end)
    end
    f:HookScript("OnShow",load)
end)
local function memory()
    local f=GetAddOnMemoryUsage or C_AddOns and C_AddOns.GetAddOnMemoryUsage
    if f then local ok,n=pcall(f,"BAFO") if ok and type(n)=="number" then return math.floor(n).." KiB cached" end end
    return "Memory unavailable"
end
function R.SafeReport()
    local lines={"BAFO "..R.version,"Class "..(select(2,UnitClass("player")) or "?"),memory(),R.AuraStats(),
        "Combat "..tostring(InCombatLockdown()==true),"Restricted scans "..(R.restricted8 or 0),"Guarded errors "..R.ErrorCount8(),
        "Roster size "..GetNumGroupMembers(),"Safe mode "..tostring(R.SafeMode()==true)}
    if R.Kit then
        local _,name=R.Kit()
        lines[#lines+1]="Loadout "..(name and "active" or "base")
        lines[#lines+1]="Merchant prices "..(C_MerchantFrame and C_MerchantFrame.GetItemInfo and "supported" or "unavailable")
        lines[#lines+1]="Weapon details "..(C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo and "supported" or "fallback")
        lines[#lines+1]="Repaired loadouts "..(R.repaired10 or 0)
    end
    lines[#lines+1]="Settings notes "..#R.SettingsCheck().." / Tracker "..(cfg().personal and "on" or "off").." / "..R.PlayContext()
    for i,v in ipairs(R.Timings8()) do lines[#lines+1]=v.label end
    return table.concat(lines,"   /   ")
end
function R.LibraryAudit()
    if InCombatLockdown() then return "Check after combat." end
    local ids,missing,icons=0,0,0
    for _,v in ipairs(R.Catalog()) do
        if v.id then
            ids=ids+1
            if not C_Spell.GetSpellInfo(v.id) then missing=missing+1 end
        end
        if v.placeholder or v.icon==134400 then icons=icons+1 end
    end
    return ("%d spell IDs   %d unresolved   %d placeholder icons"):format(ids,missing,icons)
end
R.ExtraKeywords.performance="cpu memory diagnostics report privacy errors scan analytics"
R.SuitePage("performance","Performance",7.65,785,function(f,text,b,cycle)
    local rows={}
    text(18,57,565,function()
        rows=R.Timings8()
        return memory().."    "..R.AuraStats()
    end)
    text(18,99,565,function() return "Restricted scans   "..(R.restricted8 or 0).."     Guarded errors   "..R.ErrorCount8() end)
    for i=1,6 do
        local meter=R.Meter(f,305,133+34*i,255,.36,.77,.67)
        text(18,129+34*i,285,function()
            local v=rows[i]
            meter(v and v.ms/math.max(.01,rows[1].ms) or 0)
            return v and v.label or ""
        end)
    end
    text(18,376,560,"Average execution time by module. Copy the selected text with Ctrl+C. Names, chat, spell lists, file paths and raw error messages are excluded.")
    local box=entry(f,28,466,545)
    b(18,512,273,"Select report for Ctrl+C",function() box:SetText(R.SafeReport()) box:SetFocus() box:HighlightText() end)
    b(305,512,276,"Local error log",open("health"))
    b(18,556,273,"Buff analytics",open("insights"))
    b(305,556,276,"Module budget",open("modules"))
    local audit=""
    b(18,671,273,"Check library",function() audit=R.LibraryAudit() end)
    text(18,723,560,function() return audit end)
    text(18,621,563,function()
        local n=0 for _,count in pairs(R.UsedSupplies) do n=n+count end
        return "Tracked item spell casts this session   "..n
    end)
end)
R.ExtraKeywords.preferences="basic advanced modern minimal classic settings links reminder sound color size"
R.SuitePage("preferences","Settings",.99,789,function(f,text,b,cycle)
    cycle(18,58,275,"Basic navigation",cfg,"basic",{false,true},false,R.RefreshOptionsNavigation)
    cycle(306,58,275,"Resume last page",cfg,"resumePage",{false,true},false)
    cycle(18,101,275,"Theme",cfg,"skin",{"Modern","Classic","Minimal","Black","Gold","Class","Midnight","Frost","Shadow","Custom"},"Modern",function() R.AppearanceChanged() R.RefreshHUD() end)
    cycle(306,101,275,"Compact menu",cfg,"compactNav",{false,true},false,R.RefreshOptionsNavigation)
    local preview=CreateFrame("Frame",nil,f,"BackdropTemplate")
    preview:SetPoint("TOPLEFT",308,-163) preview:SetSize(274,128)
    local bar=R.Meter(preview,14,95,241,.43,.87,.64)
    local sample=preview:CreateFontString(nil,"OVERLAY","GameFontNormal")
    sample:SetPoint("TOPLEFT",14,-18) sample:SetWidth(242)
    text(18,169,268,function()
        R.Theme.paint(preview,"panel")
        sample:SetText("|T135987:26:26|t  Fortitude    21:43")
        bar(.72)
        return "Preview    "..(cfg().skin or "Modern").."\n\nWindow scale and text size are independent. Use the footer to adjust both."
    end)
    local groups={{"Dashboard","dash"},{"Floating panels","panels"},{"Reminder rules","rules"},{"Timer groups","effects"},{"Consumables","supplies"},{"Thanks and DND","etiquette"},{"Profiles","compare"},{"Diagnostics","performance"},{"Advanced style","workshop"},{"Backup and restore","archive"},{"Search help","help7"},{"Setup wizard","setup"}}
    for i,v in ipairs(groups) do
        b(18+(i-1)%2*288,326+math.floor((i-1)/2)*42,276,v[1],open(v[2]))
    end
    cycle(18,681,276,"Colorblind labels",cfg,"clearStatus12",{false,true},false,function() R.Recolor() R.RefreshTracker() end)
    b(306,681,276,"Check my settings",open("check"))
    text(18,609,562,"Use the search box to find hidden pages. Right-click a page to pin it. Back and Next revisit pages. Use Home to return to Overview.")
end)

-- Build the same anonymous findings for the player and the support summary.
function R.SettingsCheck()
    local c=cfg()
    local findings={}
    local function add(label,page)
        findings[#findings+1]={label=label,page=page}
    end
    if R.SafeMode() then add("Safe mode is active. Review recovery options.","health") end
    if R.ErrorCount8()>0 then add("Captured errors are available in the local log.","health") end
    if not R.AnyTracked() then add("No effects selected. Start guided setup.","setup")
    elseif not c.personal then add("Effects selected, but the tracker is off.","tracker") end
    if c.auto10 then
        local route=type(c.routes10)=="table" and c.routes10[R.PlayContext()]
        if R.SessionKit(c) then add("A session override takes priority over automatic switching.","loadouts")
        elseif route and not R.Kits()[route] then add("The current automatic route needs a saved set.","loadouts") end
    end
    local book=R.ReminderBook()
    for _,name in ipairs({"Main hand enhancement","Off hand enhancement"}) do
        local p=book[name]
        if type(p)=="table" and p.enabled and p.unit=="Percent" then
            add("Weapon percentage uses 1 minute when duration is unknown.","effects")
            break
        end
    end
    if c.onlyMissing and c.personal then add("Only missing is on. Expiring timers are hidden.","effects") end
    if c.personal and (c.quietWeapon or c.quietPersonal or c.quietSupplies) then
        add("Some reminder categories are silenced.","rules")
    end
    if R.WellMet.WM and not GetBindingKey(R.WellMet.CLICK_ACTION) then add("Buff key is optional and currently unbound.","helper") end
    return findings
end
function R.LoadoutDelta(target)
    local current=R.ReminderBook()
    local plus,minus,changed=0,0,0
    local function on(p) return type(p)=="table" and p.enabled end
    for n,p in pairs(target.effects) do
        local old=current[n]
        if on(p) then
            if not on(old) then plus=plus+1
            elseif p.unit~=old.unit or p.threshold~=old.threshold or p.sound~=old.sound or p.delay11~=old.delay11 then changed=changed+1 end
        end
    end
    for n,p in pairs(current) do if on(p) and not on(target.effects[n]) then minus=minus+1 end end
    return ("Add %d    Remove %d    Alert changes %d    Supplies %s"):format(plus,minus,changed,target.supplyMode or "Auto")
end
R.ExtraKeywords.check="settings health conflicts troubleshoot support diagnostics"
R.SuitePage("check","Settings check",7.64,642,function(f,text,b)
    local rows={}
    text(18,55,563,function()
        rows=R.SettingsCheck()
        return #rows>0 and "Select a note to review it. Your settings stay unchanged." or "No settings conflicts found."
    end,"GameFontNormal")
    for i=1,8 do
        local btn
        btn=b(18,94+(i-1)*39,562,function()
            btn:SetShown(rows[i]~=nil)
            return rows[i] and rows[i].label or ""
        end,function() if rows[i] then R.OpenOptionsWindow(rows[i].page) end end)
    end
    text(18,418,562,function()
        local first=R.Timings8()[1]
        return (first and "Slowest average    "..first.label or "Collecting timing samples").."    /    "..memory()
    end)
    b(18,460,272,"Performance",open("performance"))
    local box=entry(f,26,514,545)
    b(306,460,275,"Prepare support report",function()
        box:SetText(R.SafeReport()) box:SetFocus() box:HighlightText()
    end)
    text(18,559,562,"Press Ctrl+C to copy the selected report. No player names, chat or raw errors are included. Nothing is sent automatically.")
end)
