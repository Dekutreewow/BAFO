local _,R=...
local T,N=R.TFTB,R.WellMet
local W=N.WM
local copy=R.CopyInto
local cfg=R.Config
local first,upgrade
local function clone(t) if type(t)=="table" then return copy({},t) end end
function R.Backup()
    first=not (type(TFTBDB)=="table" or type(WellMetDB)=="table")
    local v=type(BAFOData)=="table" and BAFOData.version
    upgrade=not first and v~=R.version
    if upgrade then
        BAFOBackup={from=v or "Pre-2.4",to=R.version,profiles=clone(TFTBDB),helper=clone(WellMetDB),data=clone(BAFOData)}
    end
end
local function restore()
    if type(BAFOBackup)~="table" then return "No upgrade backup" end
    local old=BAFOBackup.profiles
    local name=T.db:GetCurrentProfile()
    local p=old and type(old.profiles)=="table" and clone(old.profiles[name])
    if not p then return "No backup for this profile" end
    if not p.bafoHelper and BAFOBackup.helper then p.bafoHelper=clone(BAFOBackup.helper.profile) end
    R.Sanitize(p.bafoHelper)
    local k="Recovered "..name:sub(1,28)
    if T.db.profiles[k] then return "Recovery copy already exists" end
    T.db.profiles[k]=p
    return "Select "..k.." under Profiles"
end
-- Only watch configuration while the options window is open. Keep volatile
-- requests, statistics, history and profile changes outside the undo record.
local baseline,profile
local past,future={},{}
local function push(stack,s)
    stack[#stack+1]=s
    if #stack>10 then table.remove(stack,1) end
end
local function current()
    local t={profile={},helper={},character={}}
    for k,v in pairs(T.db.profile) do if k~="bafoHelper" then t.profile[k]=v end end
    if W and W.db then
        for k,v in pairs(W.db) do if k~="requests" then t.helper[k]=v end end
        t.requests=W.db.requests.enabled
    end
    for k,v in pairs(R.Character() or {}) do
        if k~="stats" and k~="index" then t.character[k]=v end
    end
    return t
end
local function equal(a,b)
    if a==b then return true end
    if type(a)~="table" or type(b)~="table" then return false end
    for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
function R.Track(open)
    if not T.db or not R.Character() or InCombatLockdown() then return end
    local s=current()
    if profile~=T.db:GetCurrentProfile() then
        profile=T.db:GetCurrentProfile()
        wipe(past) wipe(future) baseline=nil
    end
    if open or not baseline then baseline=clone(s)
    elseif not equal(s,baseline) then push(past,baseline) wipe(future) baseline=clone(s) end
end
local function travel(redo)
    if InCombatLockdown() then return "Available after combat" end
    R.Track()
    local stack=redo and future or past
    if #stack==0 then return redo and "No change to redo" or "No change to undo" end
    push(redo and past or future,baseline)
    local p=T.db.profile
    local character=R.Character()
    local saved=table.remove(stack)
    local function merge(dst,src,keep)
        for k in pairs(dst) do if not keep[k] and src[k]==nil then dst[k]=nil end end
        for k,v in pairs(src) do
            if type(v)=="table" then dst[k]=copy(type(dst[k])=="table" and dst[k] or {},v) else dst[k]=v end
        end
    end
    merge(p,saved.profile,{bafoHelper=true})
    merge(character,saved.character,{stats=true,index=true})
    if W then
        merge(W.db,saved.helper,{requests=true})
        W.db.requests.enabled=saved.requests
        W:InitSelfSpecs()
        W:ApplyRequests()
        W:ApplyBuffBack()
        W:ApplyChatProbe()
        W.minimap:SetShown(not W.db.minimap.hide)
        W.reposition()
        W.refreshOptions()
    end
    R.epoch=R.epoch+1
    if R.Listen then R.Listen() end
    R.AppearanceChanged()
    R.RefreshOptionsNavigation()
    R.RefreshHUD()
    R.ResizeMini()
    if T.ReconcileMacros then T.ReconcileMacros() end
    for _,key in pairs(T.OPTIONS_REGISTRY) do LibStub("AceConfigRegistry-3.0"):NotifyChange(key) end
    R.Track(true)
    return redo and "Settings change redone" or "Last settings change undone"
end
function R.Undo() return travel(false) end
function R.Redo() return travel(true) end
function R.ResizeMini()
    if R.ShopMini then R.ShopMini() end
    if W and W.minimap then W.minimap:SetScale((tonumber(cfg().miniSize) or 100)/100) end
end
local function broker()
    if R.launcher or not LibStub then return end
    local lib=LibStub("LibDataBroker-1.1",true)
    if not lib then return end
    R.launcher=lib:NewDataObject("BAFO",{
        type="launcher",label="BAFO",icon="Interface\\AddOns\\BAFO\\Media\\BAFO-Icon",
        OnClick=function(owner,button)
            if button=="RightButton" then R.QuickMenu(owner) else R.OpenOptionsWindow() end
        end,
        OnTooltipShow=function(tip)
            tip:AddLine("Buff Around and Find Out  "..R.version)
            tip:AddLine("Left-click for settings")
            tip:AddLine("Right-click for quick menu")
        end})
end
function R.Ready()
    BAFOData.version=R.version
    broker()
    local e=CreateFrame("Frame")
    e:RegisterEvent("PLAYER_ENTERING_WORLD")
    e:SetScript("OnEvent",function(self)
        self:UnregisterAllEvents()
        broker()
        R.ResizeMini()
        if (first or upgrade) and not cfg().skipNews then
            C_Timer.After(2,function()
                if not InCombatLockdown() and not (BAFOOptionsWindow and BAFOOptionsWindow:IsShown()) then
                    R.OpenOptionsWindow(first and "setup" or "news")
                end
            end)
        end
    end)
end
R.ExtraKeywords.grid="buff assignment class priest mage druid paladin preset pve pvp"
R.ExtraKeywords.visual="appearance color theme grid countdown expire warning border font opacity"
R.ExtraKeywords.strategy="priority tank healer mana reagent group cast"
R.ExtraKeywords.tools24="undo recovery backup diagnostic minimap broker conflict"
R.ExtraKeywords.setup="wizard setup"
local page=R.SuitePage
page("guide11","Advanced setup",7.11,440,function(f,text,b)
    local step=1
    local steps={{"Choose a profile","Select an existing profile or create one for this character.",T.OPTIONS_REGISTRY.Profiles}}
    table.insert(steps,{"Class suggestions","Use Suggested in Library to review learned effects. Track class suggestions adds them to this set.","library"})
    table.insert(steps,{"Weapon effects","Inspect both hands and choose reminders for poison, oils or imbues.","weapons"})
    if W then
        local tips={PALADIN="Review your aura and blessing priorities. Preview Optimize assignments before a raid.",MAGE="Choose your armor and Intellect targets. Check Dampen and Amplify exclusions.",PRIEST="Review Inner Fire and Fortitude. Check reagents before enabling group spells.",DRUID="Set Mark of the Wild and select who should receive Thorns.",SHAMAN="Choose a weapon imbue and a shield for each specialization."}
        table.insert(steps,{"Your "..W.classToken.." setup",tips[W.classToken] or "Review your self buffs.","self"})
        table.insert(steps,{"Bind the buff key","Assign the key you will press to cast a buff.","helper"})
        table.insert(steps,{"Try the floating assistant","Choose a solo layout and preview your live spells.","floating"})
        if not W.caster.selfOnly then table.insert(steps,{"Choose group buffs","Review Party / Raid and Others separately. New assignments are saved immediately.","grid"}) end
        table.insert(steps,{"Choose reminders","Preview reminders and set the icon size.","reminders"})
    end
    table.insert(steps,{"Reminders and snoozes","Choose when alerts should pause. Pick sounds for individual effects in Library.","rules"})
    table.insert(steps,{"Prepare supplies","Set minimum bag counts by item ID. Merchant reminders are optional.","supplies"})
    table.insert(steps,{"Arrange timers","Set timer groups, size and colors. Shift-drag to position a group.","effects"})
    table.insert(steps,{"Review outgoing thanks","Choose when to whisper or use emotes. Preview your message locally.","social"})
    text(18,70,560,function() return "Step "..step.." of "..#steps.."     "..steps[step][1] end,"GameFontNormal")
    text(18,118,565,function() return steps[step][2] end)
    b(18,191,275,"Open settings",function() R.OpenOptionsWindow(steps[step][3]) end)
    local result=""
    b(304,191,277,"Create class profile",function() result=R.MakeClassProfile() end)
    text(18,246,565,function() return result~="" and result or "Create a separate starter profile with learned effects, or continue with your current settings." end)
    b(18,310,160,"Back",function() step=math.max(1,step-1) end)
    b(198,310,160,function() return step==#steps and "Finish" or "Next" end,function()
        if step==#steps then step=1 R.OpenOptionsWindow("home") else step=step+1 end
    end)
end)
page("news","What's new",7.2,428,function(f,text,b,cycle)
    text(18,68,560,"BAFO  "..R.version,"GameFontNormal")
    text(18,112,565,"Type /bafo hands and drag each weapon timer separately outside combat. Use /bafo hands together to regroup. Reset hand positions in /bafo hudstyle.")
    text(18,204,565,"Try /bafo check for settings notes or /bafo alerts for readiness. Hover over a warning for its cause. Settings now offers colorblind labels.")
    b(18,306,260,"Command Center",function() R.OpenOptionsWindow("home") end)
    b(300,306,260,"Guided setup",function() R.OpenOptionsWindow("setup") end)
    cycle(18,360,330,"Hide future release notes",cfg,"skipNews",{false,true},false)
end)
page("tools24","Recovery & reports",7.3,560,function(f,text,b,cycle)
    local status=""
    b(18,58,268,"Undo settings change",function() status=R.Undo() end)
    b(300,58,268,"Recover profile as copy",function() status=restore() end)
    text(18,108,560,function() return status end,"GameFontNormal")
    text(18,152,560,"One automatic backup is retained across an upgrade. Recovery copies a matching profile and leaves your active profile unchanged.")
    if W then cycle(18,220,268,"Minimap size (%)",cfg,"miniSize",{70,85,100,115,130,150},100,R.ResizeMini) end
    text(18,280,565,function() return "Related addons   "..R.Diagnostics() end)
    text(18,320,565,"Standalone copies of WellMet, Thanks for the Buff or NewBuffWhoDis may duplicate actions. ElvUI is supported through tooltip hooks.")
    local edit=CreateFrame("EditBox",nil,f,"InputBoxTemplate")
    edit:SetPoint("TOPLEFT",28,-456)
    edit:SetSize(540,28)
    edit:SetAutoFocus(false)
    edit:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    b(18,400,268,"Generate report",function()
        local s=N.stripStats or {}
        local msg=table.concat({"BAFO "..R.version,GetLocale(),select(2,UnitClass("player")) or "?",
            "client "..tostring(GetBuildInfo()),"related "..R.Diagnostics(),"broker "..tostring(R.launcher~=nil),
            "scans "..(s.scans or 0),"evaluated "..(s.evaluated or 0),"reused "..(s.reused or 0),
            "display "..(R.panelError or "OK")}," / ")
        edit:SetText(msg) edit:SetFocus() edit:HighlightText()
    end)
    text(18,502,565,"Press Ctrl+C to copy the report. Nothing is transmitted.")
end)
