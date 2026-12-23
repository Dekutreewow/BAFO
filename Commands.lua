local addon, root = ...
local function say(s) print("|cff55dd88BAFO:|r " .. s) end
-- Match Blizzard's AddOnList refresh interval. Never poll from a timer.
local lastSample, memoryKB
local function memory()
    if InCombatLockdown() then say("Check memory after combat.") return end
    local now = GetTime()
    local cached = lastSample and now - lastSample < 15
    if not cached then
        local ok = type(UpdateAddOnMemoryUsage) == "function" and pcall(UpdateAddOnMemoryUsage)
        if not ok then say("Memory reporting unavailable.") return end
        local read, kb = pcall(GetAddOnMemoryUsage, addon)
        if not read or type(kb) ~= "number" then say("Memory reporting unavailable.") return end
        lastSample, memoryKB = now, kb
    end
    say(("%s  •  %.1f KB%s"):format(root.version, memoryKB,
        cached and ("  (cached, %ds old)"):format(math.floor(now-lastSample)) or ""))
end
SLASH_BAFO1 = "/bafo"
SlashCmdList.BAFO = function(input)
    local command, rest = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    if command == "" then
        root.OpenOptionsWindow()
        return
    end
    if command=="hands" then
        if InCombatLockdown() then say("Move timers after combat.") return end
        local c=root.Config()
        if rest:lower()=="together" then c.separateHands=false say("Weapon timers grouped.")
        elseif rest=="" then
            c.separateHands=true
            say(root.Panel11("weaponPos").locked and "Unlock Weapons in /bafo hudstyle to drag." or "Drag each weapon timer. For click-through use /bafo move. Group with /bafo hands together.")
        else say("/bafo hands or /bafo hands together") return end
        root.RefreshTracker() return
    end
    local handler
    if ({check=true,loadouts=true,poisons=true,hudstyle=true,shopping=true,pull=true,themes=true,summary=true,home=true,preferences=true,alerts=true,effects=true,rules=true,supplies=true,batch=true,why=true,etiquette=true,performance=true,library=true,weapons=true,dash=true,panels=true,raidplan=true,sections=true,details=true,news=true,help7=true})[command] then root.OpenOptionsWindow(command) return
    elseif command=="safe" then say(root.ToggleSafe()) return
    elseif command=="practice" or command=="manager" or command=="tracker" or command=="center" or command=="insights" or command=="modules" or command=="workshop" then root.OpenOptionsWindow(command) return
    elseif command=="hud" then root.OpenOptionsWindow("floating") return
    elseif command=="duties" or command=="archive" or command=="guide" or command=="personal" or command=="readiness" or command=="classic" then root.OpenOptionsWindow(command) return
    elseif command=="layout" then root.OpenOptionsWindow("monitor") return
    elseif command=="optimize" or command=="assistant" or command=="health" or command=="designer" or command=="templates" or command=="coordination" or command=="notices" then
        root.OpenOptionsWindow(command) return
    elseif command=="grid" then
        local wm=root.WellMet.WM
        if wm and wm.caster and not wm.caster.selfOnly then root.OpenGrid(rest:lower())
        else say("The assignment grid requires group buffs.") end
        return
    elseif command=="redo" then say(root.Redo()) return
    elseif command=="compare" then root.OpenOptionsWindow("compare") return
    elseif command=="undo" then say(root.Undo()) return
    elseif command=="recovery" or command=="report" then root.OpenOptionsWindow("tools24") return
    elseif command=="setup" or command=="visual" or command=="strategy" or command=="tools24" then root.OpenOptionsWindow(command) return
    elseif command=="self" or command=="party" or command=="raid" or command=="others" then
        local wm=root.WellMet.WM
        local key=command=="raid" and "party" or command
        if key=="self" and root.easySelf then
            root.OpenOptionsWindow("self")
        elseif wm and wm.optionsSub and wm.optionsSub[key] then
            wm:OpenOptions(key)
        elseif wm and wm.caster and wm.caster.selfOnly then
            say("This class supports self buffs only. Use /bafo self.")
        else
            say("Buff Helper is unavailable for this class or is still initializing.")
        end
        return
    elseif command=="expand" then root.Config().collapsed=false root.RefreshHUD() return
    elseif command=="move" then root.Position() return
    elseif command=="stats" or command=="displays" or command=="sharing" or command=="situations" or command=="people" then root.OpenOptionsWindow(command) return
    elseif command=="history" then root.OpenOptionsWindow("history") return
    elseif command=="reminders" then root.OpenOptionsWindow("reminders") return
    elseif command=="mute" then
        local n=tonumber(rest)
        if n==0 or n==15 or n==30 or n==60 then root.Mute(n) say(root.MuteText())
        else say("/bafo mute 0 / 15 / 30 / 60") end
        return
    elseif command == "wellmet" then handler = SlashCmdList.WELLMET
    elseif command == "tftb" then handler = SlashCmdList.TFTB
    elseif command == "nbwd" then handler = SlashCmdList.NEWBUFFWHODIS
    elseif command == "memory" then memory() return
    elseif command == "status" then
        root.Status()
        say(root.version .. " | Thanks & Alerts " .. (root.TFTB.db and "initialized" or "waiting for login") ..
            " | Buff Helper " .. (root.WellMet.supported and "supported class" or "inactive on this class"))
        return
    else
        say("/bafo hands | home | check | preferences | rules | alerts | effects | supplies | batch | why | etiquette | performance")
        say("/bafo library | weapons | dash | panels | raidplan | sections | details | news | help7")
        say("/bafo recovery | /bafo report")
        say("/bafo grid [party or others] | /bafo undo | /bafo setup | /bafo visual | /bafo strategy")
        say("/bafo self | /bafo party | /bafo raid | /bafo others")
        say("/bafo practice | manager | tracker | center | workshop | modules | insights")
        say("/bafo hud | readiness | duties | personal | archive | guide | classic")
        say("/bafo assistant | optimize | layout | compare | undo | redo")
        say("/bafo designer | templates | coordination | notices | health | safe")
        say("/bafo move | displays | situations | people | stats | sharing")
        say("/bafo history | /bafo reminders | /bafo mute [minutes]")
        say("/bafo status | /bafo memory | /bafo wellmet [command] | /bafo tftb | /bafo nbwd [command]")
        say("Original commands, macros and settings are retained. Key Bindings > Buff Around and Find Out.")
        return
    end
    if handler then handler(rest) else say("Buff Helper is unavailable for this class or is still initializing.") end
end

root.RegisterOptionsLauncher()
