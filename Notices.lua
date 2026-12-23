local _,R=...
local W=R.WellMet.WM
local categories={{"self","Missing Self"},{"group","Missing group"},{"expiring","Expiring"},{"mana","Low mana"},{"request","Request"},{"stronger","Stronger buff"}}
local last,active={},{}
function R.ResetNotices() wipe(last) wipe(active) end
local function settings(k)
    local c=R.Config()
    if type(c.notifications)~="table" then c.notifications={} end
    if type(c.notifications[k])~="table" then c.notifications[k]={} end
    return c.notifications[k]
end
local function notify(k,msg)
    if (R.Silent and R.Silent()) or R.Quiet() or R.mutedUntil>GetTime() then return end
    local s=settings(k)
    if not (s.chat or s.screen or s.sound) or InCombatLockdown() and s.combat~=false then return end
    local now=GetTime()
    if last[k] and now-last[k]<math.max(5,tonumber(s.delay) or 30) then return end
    last[k]=now
    if s.chat then print("|cffffd16aBAFO|r  "..msg) end
    if s.screen then UIErrorsFrame:AddMessage("BAFO   "..msg,1,.8,.35) end
    if s.sound then PlaySoundFile("Interface\\AddOns\\BAFO\\Modules\\TFTB\\Includes\\Sounds\\Buff.ogg","SFX") end
    return true
end
function R.Notify(k,msg) R.Guard("Notifications",notify,k,msg) end
function R.NeedsScan()
    if R.SafeMode() then return false end
    local items=R.Config().notifications
    if type(items)~="table" then return false end
    for _,k in ipairs({"self","group","expiring","mana"}) do
        local v=items[k]
        if type(v)=="table" and (v.chat or v.screen or v.sound) then return true end
    end
end
function R.CheckNotices(model)
    if InCombatLockdown() or not R.NeedsScan() or not R.WellMet.AurasReadable() then return end
    local current={}
    local function check(key,message,players)
        if not message then return end
        local identity=message
        if players then table.sort(players) identity=message.."|"..table.concat(players,",") end
        if active[key]==identity or notify(key,message) then current[key]=identity end
    end
    local expiring,ids=0,{}
    for _,m in ipairs(model) do
        local need=m.missing or m.count-m.refresh
        if need>0 then check(m.key,m.label.."   "..need.." missing",m.missingIds) end
        for _,id in ipairs(m.refreshIds or {}) do ids[#ids+1]=id end
        expiring=expiring+m.refresh
    end
    if expiring>0 then check("expiring",expiring.." expiring soon",ids) end
    local reason=R.ManaWarning()
    if reason then check("mana",reason) end
    active=current
end
R.ExtraKeywords.notices="notification sound warning chat mana stronger cooldown"
R.SuitePage("notices","Notifications",8.4,565,function(f,text,b,cycle)
    text(18,60,568,"Choose any combination for each event. All channels start off. Delay is in seconds. Quiet zones, mute and safe mode take precedence.")
    for i,v in ipairs(categories) do
        local key=v[1]
        local get=function() return settings(key) end
        local y=132+(i-1)*47
        text(18,y+7,124,v[2],"GameFontNormal")
        for j,name in ipairs({"Chat","Screen","Sound","Peace"}) do
            cycle(139+(j-1)*87,y,84,name,get,j==4 and "combat" or name:lower(),{false,true},j==4,R.RefreshHUD)
        end
        cycle(489,y,104,"",get,"delay",{5,15,30,60,120,300},30)
    end
    text(18,433,568,"Peace silences this category during combat. Aura scans resume after combat. Low mana uses the reserve under Strategy. Existing reminder sounds are controlled separately.")
    b(18,510,260,"Test missing Self",function() R.Notify("self","Self reminder test") end)
end,function() return W~=nil end)

