local _,root=...
local ns,t=root.WellMet,root.TFTB
local wm=ns.WM
local keywords={
    preferences="basic navigation resume last page compact advanced settings theme",
    effects="stack counter timer font size permanent drag color source applied received",
    rules="snooze muted adaptive afk stages alert ready check rest mounted",
    supplies="list low stock vendor shopping minimum inventory bags merchant",
    performance="cpu memory slow modules sanitized copy diagnostics",
    home="dashboard status diagnostics shortcut key binding",
    reminders="strip icons opacity scale spacing size lock pulse glow preview orientation vertical missing",
    social="mute silence delay friends guild whisper strict emote once combine message preview",
    history="recent caster class icon tooltip wording prefix returned",
    reset="default section restore",appearance="font black scale skin",helper="binding key sections pvp mounted macro",
    tools="requests chat strip reminder",priority="buff back refresh duration",
    party="group raid assignment range",self="solo spec armor aura",others="strangers range",
    StrangerBuffs="whisper sound cooldown emote delay",TeammateBuffs="whisper sound emote delay",
    ServiceAlerts="whisper sound emote delay",ThankYouButton="macro message",Profiles="copy delete"
}
function root.SearchMatch(id,label,q)
    local extra=keywords[id] or (root.ExtraKeywords and root.ExtraKeywords[id])
    local controls=root.controlWords and root.controlWords[id] or ""
    if controls:find(q,1,true) then return true end
    for k,v in pairs(t.OPTIONS_REGISTRY or {}) do if v==id then extra=keywords[k] end end
    return (label.." "..(extra or "")):lower():find(q,1,true)~=nil
end
function root.MuteText()
    local n=math.ceil((root.mutedUntil-GetTime())/60)
    return n>0 and ("Muted for "..n.." min") or "Mute off"
end
local function profile()
    return t.db and t.db:GetCurrentProfile() or "Loading"
end
local function binding()
    return ns.CLICK_ACTION and (GetBindingKey(ns.CLICK_ACTION) or "Unbound") or "Unavailable"
end
function root.Status()
    print("|cff55dd88BAFO|r  "..profile().."  ·  Buff key: "..binding().."  ·  "..root.MuteText())
    if wm then
        for _,m in ipairs(wm.stripModel or {}) do print(m.label.."  ·  "..ns.StripSummary(m)) end
        local s=ns.stripStats
        if root.Config().metrics then print(("Reminder scans %d   Evaluated %d   Reused %d"):format(s.scans,s.evaluated,s.reused)) end
    end
    SlashCmdList.NEWBUFFWHODIS("status")
    if root.AuraStats then print(root.AuraStats()) end
    print("BAFO  ·  Related addons: "..root.Diagnostics())
    if root.panelError then print("BAFO",root.panelError) end
end
local function page(id,title,order,height,build,visible)
    if root.L then title=root.L(title) end
    root.AddOptionsPage(id,title,order,function(parent)
        local f=CreateFrame("Frame",nil,parent)
        f.height=height
        local updates={}
        local function text(x,y,width,value,font)
            local l=f:CreateFontString(nil,"ARTWORK",font or "GameFontHighlight")
            l:SetPoint("TOPLEFT",x,-y)
            l:SetWidth(width)
            l:SetJustifyH("LEFT")
            root.StyleOptionsText(l,font~=nil)
            if type(value)=="function" then table.insert(updates,function() l:SetText(value()) end)
            else l:SetText(value) end
            return l
        end
        local function button(x,y,width,value,fn)
            local b=CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
            b:SetPoint("TOPLEFT",x,-y)
            b:SetSize(width,31)
            root.StyleButton(b)
            local label=b:GetFontString()
            if label then label:SetWidth(width-8) label:SetWordWrap(false) end
            if type(value)=="function" then table.insert(updates,function() b:SetText(value()) end)
            else b:SetText(value) end
            b:SetScript("OnClick",function()
                if InCombatLockdown() then return end
                if id~="practice" and root.Track then root.Track() end
                if root.Guard then
                    if not root.Guard(title,fn) then print("BAFO   See /bafo health") end
                else fn() end
                f.refresh()
            end)
            return b
        end
        local function cycle(x,y,width,label,get,key,values,default,after)
            local function value()
                local target=get()
                if not target then return default end
                local v=target[key]
                if v==nil then return default end
                return v
            end
            local function set(v)
                if InCombatLockdown() then return end
                if id~="practice" and root.Track then root.Track() end
                local target=get()
                if not target then return end
                target[key]=v
                if after then after() end
                f.refresh()
            end
            local control
            if type(default)=="boolean" then
                control=button(x,y,width,label,function() set(not value()) end)
                local check=CreateFrame("CheckButton",nil,control,"UICheckButtonTemplate")
                check:SetSize(24,24) check:SetPoint("LEFT",3,0) check:EnableMouse(false)
                local titleText=control:GetFontString()
                if titleText then
                    titleText:ClearAllPoints() titleText:SetPoint("LEFT",29,0)
                    titleText:SetWidth(math.max(10,width-34)) titleText:SetJustifyH("LEFT")
                end
                table.insert(updates,function() check:SetChecked(value() and true or false) end)
            else
                local dd=CreateFrame("DropdownButton",nil,f,"WowStyle1DropdownTemplate")
                control=dd
                dd:SetSize(width,30)
                dd:SetPoint("TOPLEFT",x,-y)
                if root.Theme and root.Theme.dropdown then root.Theme.dropdown(dd) end
                local function choices() return type(values)=="function" and values() or values end
                local function caption(v) return type(v)=="string" and choices()[v] or tostring(v) end
                dd:SetSelectionTranslator(function(o) return label.."   "..caption(o.data) end)
                dd:SetupMenu(function(_,menu)
                    local owner=get()
                    for _,v in ipairs(choices()) do
                        local option=v
                        local item=menu:CreateRadio(caption(v),function() return value()==option end,function() if owner==get() then set(option) end end,option)
                        if root.Theme and root.Theme.menu then item:AddInitializer(root.Theme.menu) end
                    end
                end)
                local last,previous
                table.insert(updates,function()
                    local target=get()
                    if target~=previous or value()~=last then previous=target last=value() dd:GenerateMenu() end
                end)
            end
            if type(f.bafoFields)~="table" then f.bafoFields={} end
            table.insert(f.bafoFields,{key=(label.." "..key):lower(),y=y})
            root.controlWords=root.controlWords or {}
            root.controlWords[id]=(root.controlWords[id] or "").." "..label:lower().." "..key:lower()
            if root.ControlHint then root.ControlHint(control,label,key,default,set,updates) end
            return control
        end
        function f.refresh()
            if f.prepareBAFO then
                if root.Guard then if not root.Guard(title,f.prepareBAFO) then return end else f.prepareBAFO() end
            end
            for _,fn in ipairs(updates) do
                if root.Guard then root.Guard(title,fn) else fn() end
            end
        end
        text(18,16,570,title,"GameFontNormalHuge")
        build(f,text,button,cycle)
        if root.InlinePreview then root.InlinePreview(id,f,text,updates) end
        local elapsed=0
        f:SetScript("OnUpdate",function(_,dt)
            elapsed=elapsed+dt
            if elapsed>=(root.Config().lightweight and 5 or order>=8 and id~="coordination" and 5 or 1) then elapsed=0 f.refresh() end
        end)
        f.refresh()
        return f
    end,visible)
end
root.SuitePage=page
local yesno={false,true}
local function go(id) return function() root.OpenOptionsWindow(id) end end
local function pauseButtons(button,y)
    for i,n in ipairs({15,30,60,0}) do
        button(18+(i-1)*145,y,138,n==0 and "Resume" or "Mute "..n.." min",function() root.Mute(n) end)
    end
end
local function classic(f,text,button,cycle)
    if root.Hero then root.Hero(f,text,button) end
    text(18,100,570,function() return "Profile   |cffffd686"..profile().."|r       Buff key   |cffffd686"..binding().."|r" end)
    if wm then
        for i,key in ipairs({"self","party","others"}) do
            if wm.optionsSub and wm.optionsSub[key] then
                local label=({self="Self",party="Party / Raid",others="Others"})[key]
                button(18+(i-1)*193,132,184,label,function() wm:OpenOptions(key) end)
            end
        end
    end
    local function state(key)
        if not wm then return "Unavailable for this class" end
        if key=="group" and wm.caster.selfOnly then return "Unavailable for this class" end
        if not wm.db[key=="group" and "party" or "self"].enabled then return "Disabled" end
        if not wm.db.strip.enabled then return "Reminders off" end
        for _,m in ipairs(wm.stripModel or {}) do if m.key==key then return ns.StripSummary(m) end end
        return key=="group" and "Solo or disabled" or "Disabled"
    end
    local rows={
        {"Self",function() return state("self") end},
        {"Party / raid",function() return state("group") end},
        {"Caster tooltips",function() return InCombatLockdown() and "Restricted in combat" or "Active  ·  Hover a player buff" end},
        {"Automatic thanks",function()
            if root.SafeMode and root.SafeMode() then return "Paused in safe mode" end
            if not t.db then return "Loading" end
            local a={}
            for _,k in ipairs({"strangers","teammates","services"}) do
                local d=t.db.profile[k]
                if d and d.enabled and (d.whisperEnabled or d.emotesEnabled) then a[#a+1]=k end
            end
            return (#a>0 and table.concat(a,", ") or "Off").."  ·  "..root.MuteText()
        end}
    }
    for i,r in ipairs(rows) do
        text(18,209+i*30,164,r[1],"GameFontNormal")
        text(184,209+i*30,408,r[2])
    end
    button(18,356,184,"Bind buff key",function() wm:OpenKeyBindings() end):SetEnabled(wm~=nil)
    button(211,356,184,"Preview reminders",go("reminders")):SetEnabled(wm~=nil)
    button(404,356,184,"Print diagnostics",root.Status)
    button(18,394,184,"Buff Helper",go("helper")):SetEnabled(wm~=nil)
    button(211,394,184,"Thanks & Alerts",go(t.OPTIONS_REGISTRY.General))
    button(404,394,184,"Buff history",go("history"))
    text(18,444,570,"Pause automatic thank-you whispers and emotes","GameFontNormal")
    pauseButtons(button,471)
    cycle(18,517,252,"Performance counters",root.Config,"metrics",yesno,false)
    text(285,525,310,"Use /bafo status to view counters.")
    if wm then
        button(18,683,184,"Buff templates",go("templates"))
        button(211,683,184,"Reminder designer",go("designer"))
        if not wm.caster.selfOnly then button(404,683,184,"Coordination",go("coordination"))
        else button(404,683,184,"Notifications",go("notices")) end
    else button(18,683,184,"My buffs",go("tracker")) button(211,683,184,"Readiness",go("center")) button(404,683,184,"Modules",go("modules")) end
end
page("home","Buff Command Center",0,744,function(f,text,button,cycle)
    if root.Home7 then return root.Home7(f,text,button) end
    if root.Overview and wm then return root.Overview(f,text,button) end
    if root.ClassHome and not wm then return root.ClassHome(f,text,button,cycle) end
    classic(f,text,button,cycle)
end)
page("classic","Classic overview",8.45,744,classic,function() return wm~=nil end)
page("reminders","Reminders",2,545,function(f,text,button,cycle)
    local function get() return wm.db.strip end
    local function change() wm:ApplyStrip() end
    local function option(i,label,key,values,default)
        cycle(18+(i%2)*290,58+math.floor(i/2)*39,280,label,get,key,values,default,change)
    end
    option(0,"Show reminders","enabled",yesno,true)
    option(1,"Only when actionable","onlyWhenMissing",yesno,true)
    option(2,"Classic icons","compact",yesno,false)
    option(3,"Vertical","vertical",yesno,false)
    option(4,"Size","size",{32,36,40,48,56,64,72},40)
    option(5,"Gap","gap",{0,2,4,6,8,12,16},6)
    option(6,"Opacity (%)","opacity",{40,55,70,85,100},100)
    option(7,"Effect","effect",{"Glow","Pulse","Static"},"Glow")
    option(8,"Lock position","locked",yesno,false)
    option(9,"Expanded labels","expanded",yesno,false)
    button(18,253,280,"Reset position",function() wm:ResetStripPosition() end)
    text(18,293,570,"Shift-drag to move. S = self, G = group. The count is players ready to buff. Hover for names and reasons.")
    text(18,347,570,"Preview on screen","GameFontNormal")
    for i,v in ipairs({{"Missing","need"},{"Expiring","refresh"},{"Covered","ok"},{"Unavailable","blocked"},{"Restricted","unknown"},{"End preview"}}) do
        button(18+((i-1)%3)*193,379+math.floor((i-1)/3)*38,184,v[1],function() wm:Preview(v[2]) end)
    end
    text(18,460,570,"Amber means a refresh is due. An exclamation mark means a check or cast was blocked. A question mark means aura access is restricted.")
    f:SetScript("OnHide",function() wm:Preview(nil) end)
end,function() return wm~=nil end)
page("social","Thank-you rules",3,510,function(f,text,button,cycle)
    text(18,56,570,function() return "Automatic whispers and emotes   ·   "..root.MuteText() end)
    pauseButtons(button,84)
    cycle(18,132,280,"Once per player per session",root.Config,"once",yesno,false)
    cycle(308,132,280,"Combine buffs",root.Config,"combine",yesno,false)
    cycle(18,171,280,"Strict emote targets",root.Config,"strict",yesno,false)
    button(308,171,280,"Preview whisper locally",function()
        print("|cff55dd88BAFO preview|r  "..(t:BuildAnnounceMessage("MESSAGE_WHISPER_THANKS","[Arcane Intellect]") or "Unavailable"))
    end)
    text(18,220,570,"Combine up to three buffs from one player over at least two seconds. Strict mode requires a live unit for automatic emotes.")
    text(18,283,570,"Allow automatic thanks","GameFontNormal")
    for i,v in ipairs({{"Friends","friends"},{"Guild","guild"},{"Group / services","group"},{"Strangers","strangers"}}) do
        cycle(18+((i-1)%2)*290,312+math.floor((i-1)/2)*39,280,v[1],root.Config,v[2],yesno,true)
    end
    text(18,407,570,"First matching rule wins, in the order shown. Each panel’s master switch, whisper and emote settings still apply. Local alerts stay on.")
end)
page("history","Buff history",4,540,function(f,text,button,cycle)
    local offset=0
    local filtered={}
    local find=CreateFrame("EditBox",nil,f,"InputBoxTemplate")
    find:SetSize(382,26) find:SetPoint("TOPLEFT",170,-97) find:SetAutoFocus(false)
    text(18,102,148,"Player or spell","GameFontNormal")
    find:SetScript("OnEscapePressed",function(self) self:SetText("") self:ClearFocus() end)
    find:SetScript("OnTextChanged",function() offset=0 f.refresh() end)
    cycle(18,56,185,"Record history",root.Config,"history",yesno,false,function() wipe(root.history) offset=0 end)
    button(211,56,120,"Clear",function() wipe(root.history) offset=0 end)
    button(339,56,120,"Newer",function() offset=math.max(0,offset-10) end)
    button(467,56,120,"Older",function() if #filtered>offset+10 then offset=offset+10 end end)
    text(18,142,570,function()
        local query=(find:GetText() or ""):lower()
        wipe(filtered)
        for _,v in ipairs(root.history) do if (not root.ShowProvider or root.ShowProvider(v)) and (v.name.." "..v.spell):lower():find(query,1,true) then filtered[#filtered+1]=v end end
        if query~="" and #filtered==0 then return "No matching buffs" end
        if offset>=#filtered then offset=0 end
        return #root.history==0 and "No recorded buffs. History keeps 50 readable events until reload." or "Time            Caster and buff                                      Thanks / buff returned"
    end,"GameFontNormal")
    for i=1,10 do
        local row=text(43,149+i*23,503,function()
            local r=filtered[offset+i]
            return r and (r.clock.."    "..r.name.."   ·   "..r.spell.."    "..(r.thanks and "Thanks sent" or "—").." / "..(r.returned and "Returned" or "—")) or ""
        end)
        row:SetWordWrap(false)
    end
    if root.HistoryTools then root.HistoryTools(f,text,button,cycle,filtered,function() return offset end) end
end)
page("caster","Caster tooltips",5,240,function(f,text,button,cycle)
    cycle(18,65,265,"Class icons",root.Config,"icons",yesno,false)
    cycle(293,65,290,"Wording",root.Config,"prefix",{"Cast by:","From:","Caster:","Buffed by:"},"Cast by:")
    text(18,125,570,function() return "Preview    "..root.CasterLabel({name="Jaina",class="MAGE"}) end)
    button(18,165,186,"Scan auras",function() SlashCmdList.NEWBUFFWHODIS("scan") end)
    button(214,165,186,"Print status",root.Status)
    cycle(18,202,275,"Detailed tooltips",root.Config,"details",yesno,false)
end)
page("reset","Reset sections",6,425,function(f,text,button)
    local selected
    text(18,58,565,"Choose one section and confirm below. Other sections keep their settings.")
    local list={{"Caster tooltips","caster"},{"Thank-you rules","social"},{"Stranger buffs","strangers"},{"Teammate buffs","teammates"},{"Service alerts","services"}}
    if wm then
        for _,item in ipairs({{"Reminders","strip"},{"Self","self"},{"Party / raid","party"},{"Others","others"},{"Buff emotes","emotes"},{"Refresh","refresh"}}) do table.insert(list,item) end
    end
    for i,v in ipairs(list) do
        button(18+((i-1)%3)*193,105+math.floor((i-1)/3)*39,184,v[1],function() selected=v end)
    end
    button(18,290,360,function() return selected and  "Confirm reset  ·  "..selected[1] or "Select a section" end,function()
        if selected then root.ResetSection(selected[2]) selected=nil end
    end)
    button(388,290,180,"Cancel",function() selected=nil end)
    f:SetScript("OnHide",function() selected=nil end)
end)
