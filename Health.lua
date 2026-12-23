local _,R=...
local W=R.WellMet.WM
local errors={}
local start=GetTime()
local function performance()
    local s=R.WellMet.stripStats
    if not s then return "Reminder engine inactive" end
    local mem=GetAddOnMemoryUsage and GetAddOnMemoryUsage("BAFO")
    return ("Reminders   %.1f scans/min   %.2f ms/scan   %d reused   %s"):format(
        60*s.scans/math.max(1,GetTime()-start),(s.ms or 0)/math.max(1,s.scans),s.reused,
        type(mem)=="number" and ("%.0f KB cached"):format(mem) or "Memory unavailable")
end
function R.LogError(area,err)
    local msg=issecretvalue(err) and "Restricted value" or tostring(err):gsub("|","/"):sub(1,420)
    local key=area.."  "..msg
    if errors[1] and errors[1].key==key then errors[1].n=errors[1].n+1 return end
    table.insert(errors,1,{key=key,n=1,at=math.floor(GetTime())})
    errors[21]=nil
end
function R.Guard(area,fn,...)
    local started=R.Budget and debugprofilestop and debugprofilestop()
    local ok,res=pcall(fn,...)
    if started and (area=="Personal tracker" or area=="Readiness" or area=="Spell strips" or area=="Roster" or area=="Buff history") then R.Budget(area,math.max(0,debugprofilestop()-started)) end
    if not ok then R.LogError(area,res) return false end
    return true,res
end
function R.SafeMode()
    local c=R.Character()
    return c and c.safeMode==true or false
end
function R.ToggleSafe()
    if InCombatLockdown() or not R.Character() then return "Available after login and combat." end
    R.Character().safeMode=not R.SafeMode()
    R.epoch=R.epoch+1
    R.moving=false
    R.ResetTeam()
    R.Listen()
    R.RefreshHUD()
    return R.SafeMode() and "Safe mode enabled. /bafo safe to resume." or "Safe mode off."
end
function R.ErrorCount8() local n=0 for _,r in ipairs(errors) do n=n+r.n end return n end
function R.ErrorReport()
    local rows={"BAFO "..R.version.."  |  Safe mode "..(R.SafeMode() and "on" or "off"),"Related addons  "..R.Diagnostics()}
    for _,e in ipairs(errors) do rows[#rows+1]=("%ds  x%d  %s"):format(e.at,e.n,e.key) end
    rows[#rows+1]=performance()
    if #errors==0 then rows[#rows+1]="No captured errors this session." end
    return table.concat(rows,"\n")
end
R.ExtraKeywords.health="safe mode elvui diagnostic local log error"
R.SuitePage("health","Health & safe mode",8.9,660,function(f,text,b)
    b(18,58,273,function() return R.SafeMode() and "Leave safe mode" or "Enable safe mode" end,function() print("BAFO",R.ToggleSafe()) end)
    b(305,58,273,"Retry displays",R.RefreshHUD)
    text(18,108,563,"Safe mode keeps your buff key and basic reminder. It pauses extra displays, group overrides, automatic profile switching, BAFO alerts and automatic social responses for this character.")
    text(18,201,565,function() return "Related addons   "..R.Diagnostics() end,"GameFontNormal")
    text(18,244,560,function() return #errors.." recent errors in BAFO's guarded features. Session only. Use Ctrl+C after selecting the report." end)
    local e=CreateFrame("EditBox",nil,f,"InputBoxTemplate")
    e:SetSize(534,30) e:SetPoint("TOPLEFT",29,-316) e:SetAutoFocus(false)
    e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    b(18,370,273,"Select report",function() e:SetText((R.ErrorReport():gsub("\n","   /   "))) e:SetFocus() e:HighlightText() end)
    b(305,370,273,"Clear log",function() wipe(errors) e:SetText("") end)
    b(18,423,273,"Recovery & reports",function() R.OpenOptionsWindow("tools24") end)
    text(18,562,564,performance,"GameFontNormal")
    text(18,480,562,"If another UI skin changes how panels look, try the Black theme and adjust the BAFO font and scale under Appearance.")
end)

