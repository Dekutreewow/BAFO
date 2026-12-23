local _,R=...
local T,W=R.TFTB,R.WellMet.WM
local basic={check=true,setup=true,loadouts=true,poisons=true,hudstyle=true,shopping=true,pull=true,themes=true,summary=true,preferences=true,rules=true,alerts=true,effects=true,supplies=true,batch=true,why=true,etiquette=true,performance=true,library=true,weapons=true,dash=true,raidplan=true,panels=true,help7=true,home=true,practice=true,manager=true,tracker=true,center=true,modules=true,personal=true,guide=true,floating=true,self=true,party=true,others=true,helper=true,grid=true,reminders=true,displays=true,assistant=true,social=true,appearance=true,compare=true,health=true,templates=true,stats=true}
function R.ShowPage(id)
    if R.Config().basic and not basic[id] and not (type(R.Config().starred)=="table" and R.Config().starred[id]) then return false end
    if R.Config().hideUnused~=false and (not W or W.caster and W.caster.selfOnly) then
        if id=="grid" or id=="tools" or id=="monitor" or id=="coordination" or id=="optimize" then return false end
    end
    return true
end
local tips={
    clearStatus12="Use written effect states and a blue and orange palette for status colors.",
    unit="Percent requires the full duration. Existing weapon percentages use one minute when the duration is unavailable.",
    delay11="Minimum seconds between alerts for this effect. A new warning waits for this cooldown.",
    grid11="Snap moved panels to this spacing. Zero disables grid snapping.",
    notify11="Show a local message when automatic switching changes your active loadout.",
    classReply11="Only used for enabled custom messages without a matching saved phrase.",
    splitSource="Move readable buffs into separate applied and received groups.",
    personalThrough="Pass clicks through timer groups. This disables mouse shortcuts and wheel scrolling.",
    partyThanks="Opt in to party chat for teammate replies instead of private whispers. Raid replies remain private.",
    staged="Add warnings at five minutes and one minute for timed effects.",
    vendorList="Print the first five shortages locally when you visit a merchant.",
    resumePage="Open the last settings page when you run /bafo. Use /bafo home to return to Overview.",
    personalLayout="Timers show names and remaining time. Hover an icon to see its provider and remaining time.",
    role="Simulate a class or a whole group. This changes only the exercise.",
    personal="Monitor the helpful auras you choose on this character.",
    personalMissing="Hide active buffs. Expiring and unknown entries remain visible.",
    autoReady="Run a local scan on a ready check. It never sends a report automatically.",
    analytics="Keep local spell, player and performance records for this character.",
    autoSet="Use separate reminder selections for solo, town, party, raid and PvP.",
    adaptive="Dim while mounted, hide in flight and silence AFK alerts.",
    raid="Include this buff in the Readiness Center for every group member.",
    retainDays="Shortening retention erases older analytics records.",
    personalSweep="Use a circular cooldown when duration is readable.",
    budget="Slow periodic work when an individual module exceeds this average time.",
    floating="Show a movable assistant with separate solo, party and raid layouts.",
    hudLocked="Prevent accidental movement with Shift-drag.",
    hudExpand="Open the queue whenever there are eligible casts.",
    hudHover="Expand the assistant as you move over the panel.",
    hudCollapse="Reduce the assistant to spell icons when no actions are pending.",
    hudClass="Color the assistant border with your class color.",
    hudAlpha="Adjust background transparency independently of text and icons.",
    raidShare="Receive group duty offers and use manual sharing buttons. Acceptance is local.",
    lightweight="Reduce idle display refreshes while keeping keypress checks current.",
    warnSupplies="Show a local warning for readable reagent shortages when joining or zoning.",
    queue="Show the next eligible targets, coverage and estimated cost under Next Buff.",
    nextBuff="Preview the current buff key selection outside combat.",
    hideDone="Hide the prediction when the group has coverage and no cast is waiting.",
    boardAlpha="Set the monitor opacity while active. Idle fading is separate.",
    boardScale="Resize the monitor, including its icons and text.",
    filter="Show only matching rows. A specific filter takes precedence over Needs attention only.",
    autoGrid="Use the list in a party and a subgroup grid in a raid.",
    basic="Keep common settings and favorites visible. Search still finds advanced pages.",
    hideUnused="Hide group pages for characters without group buffs.",
    roles="Give tanks and healers priority when their assigned roles are readable.",
    priority="Order Self, Party, Others and Favorites by their initials.",
    minMana="Pause buffing below this percentage of maximum mana.",
    reagents="Skip Greater Blessings when the client reports no available casts.",
    monitor="Show assigned group buffs outside combat.",
    enabled="Display Self and Party reminders for enabled assignments.",
    onlyWhenMissing="Hide reminders that have no actionable casts.",
    vertical="Stack icons from top to bottom unless row wrapping is enabled.",
    compact="Use the classic icon style on the basic strip.",
    gap="Set the distance between adjacent icons.",
    size="Resize the reminder icons without changing the countdown font.",
    opacity="Set how visible your active reminders are.",
    effect="Choose the animation used for actionable reminders.",
    locked="Prevent Shift-dragging outside placement mode.",
    expanded="Include text labels on the basic strip.",
    sort="Choose the monitor row order. Subgroup provides folding headers in grid mode.",
    collapsed="Replace the group monitor with a reminder strip.",
    fade="Dim the display while there is nothing to cast.",
    tone="Play a sound when a buff first becomes actionable.",
    matrix="Use one row per member with separate spell icons.",
    compactRaid="Reduce the font and row spacing to fit a large raid.",
    monitorFont="Choose the font size outside compact raid mode.",
    separate="Create movable Self and Party spell strips with per-spell timers.",
    sweeps="Shade active icons using readable duration and expiration times.",
    columns="Choose how many spell icons fit on each wrapped row.",
    countdown="Choose minutes and seconds, a short estimate, or total seconds.",
    history="Keep the last 50 received buffs for this session.",
    auto="Switch profiles according to your situation after combat.",
    override="Keep the selected profile until you resume automatic switching.",
    once="Limit automatic thanks to once per player each session.",
    combine="Group multiple buffs from the same player into a single thank-you.",
    strict="Require a verified recipient for automatic emotes.",
    roleKey="Choose the learned spell to announce with Share my role.",
    chat="Print a private notification in your local chat window.",
    screen="Display a local warning in the game error frame.",
    sound="Play a local sound for this event.",
    combat="Suppress this alert while in combat.",
    percent="Refresh at or below this fraction of the original buff duration.",
    expireTone="Play a sound when a tracked buff expires.",
    miniSize="Adjust the minimap button size.",
    background="Set the background opacity of BAFO panels.",
    skin="Select the color and border style used by BAFO.",
    accent="Choose the accent for headings and borders.",
    noBorder="Remove the frame outline on supported themes.",
    shape="Choose square, rounded or borderless spell icons.",
    economy="Postpone renewals below 30% mana while keeping missing buffs eligible.",
    protect="Keep another caster's buff until it expires.",
    backoff="After a repeated range or line-of-sight failure, wait 15 seconds.",
    rebuff="Prefer missing buffs for new and revived members for 45 seconds.",
    through="Let mouse clicks pass through the displays. Row actions will be disabled.",
    shareRole="Listen to group roles. Only the Share my role button sends your choice.",
    attention="Hide covered and unassigned rows when no other filter is selected.",
    groupSpell="Consider a learned group spell when at least three eligible players need it.",
    delay="Minimum seconds between alerts of this kind.",
    lockPanels="Prevent Shift-dragging outside placement mode.",
    wrap="Use the Columns setting to wrap your spell icons.",
    snap="Align the centers of nearby displays when you finish dragging.",
    stats="Keep local totals for successful helper casts and readable incoming buffs."
}
function R.ControlHint(control,label,key,default,reset,updates)
    local mark=control:CreateTexture(nil,"OVERLAY")
    mark:SetAllPoints() mark:SetColorTexture(1,.76,.22,.24)
    updates[#updates+1]=function()
        local q=R.searchText
        mark:SetShown(q and q~="" and (label.." "..key):lower():find(q,1,true)~=nil or false)
    end
    control:HookScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(label~="" and label or key)
        local help=tips[key]
        if not help and default=="Default" then help="Set the percentage remaining for early renewal of this spell." end
        if not help and default=="Auto" then help="Choose the first suggested blessing for this class." end
        if not help and key:find("Color$") then help="Choose the border color used for this buff state." end
        if help then GameTooltip:AddLine(help,1,.85,.55,true) end
        GameTooltip:AddLine("Default   "..tostring(default),.8,.85,.95)
        GameTooltip:AddLine("Shift-right-click to reset this setting.",.8,.85,.95)
        GameTooltip:Show()
    end)
    control:HookScript("OnLeave",function() GameTooltip:Hide() end)
    control:HookScript("OnMouseDown",function(_,which)
        if which=="RightButton" and IsShiftKeyDown() then reset(default) end
    end)
end
local function compare(name)
    local p=T.db.profiles[name]
    if not p then return "Select another profile." end
    local lines={}
    local function diff(a,b,path)
        local keys={}
        for k in pairs(a) do keys[k]=true end
        for k in pairs(b) do keys[k]=true end
        for k in pairs(keys) do
            local x,y=a[k],b[k]
            if type(x)~="table" and type(y)~="table" and x~=y then
                lines[#lines+1]=path.." "..k.."    "..tostring(x==nil and "default" or x).." > "..tostring(y==nil and "default" or y)
            end
        end
    end
    diff(R.Config(),p.bafo or {},"Display / rules")
    if W then
        local h=p.bafoHelper or {}
        for _,k in ipairs({"self","party","others","strip","refresh"}) do
            local a,b=W.db[k],h[k] or {}
            diff(a,b,k)
            for _,field in ipairs(R.WellMet.RankedBlessingFields) do diff(a[field] or {},b[field] or {},k.." "..field) end
            for spell,classes in pairs(a.stack or {}) do diff(classes,(b.stack or {})[spell] or {},k.." "..spell) end
        end
    end
    table.sort(lines)
    return #lines==0 and "No differences in the compared fields." or table.concat(lines,"\n")
end
R.ExtraKeywords.compare="profiles advanced basic settings switch reset undo redo"
R.SuitePage("compare","Profiles & settings",8.7,1320,function(f,text,b,cycle)
    local selected,report
    local function changed() R.RefreshOptionsNavigation() end
    cycle(18,58,280,"Basic mode",R.Config,"basic",{false,true},false,changed)
    cycle(308,58,280,"Hide unused class pages",R.Config,"hideUnused",{false,true},true,changed)
    b(18,100,180,"Undo",function() print("BAFO",R.Undo()) end)
    b(210,100,180,"Redo",function() print("BAFO",R.Redo()) end)
    b(402,100,180,"Manage profiles",function() R.OpenOptionsWindow(T.OPTIONS_REGISTRY.Profiles) end)
    text(18,152,565,"Basic mode keeps your favorites. Search still finds hidden pages. Shift-right-click a suite toggle or dropdown to restore its default.")
    b(18,225,278,function() return selected or "Choose next profile" end,function()
        local names={}
        for _,v in ipairs(T.db:GetProfiles()) do if v~=T.db:GetCurrentProfile() then names[#names+1]=v end end
        table.sort(names)
        local idx=1
        for i,v in ipairs(names) do if selected==v then idx=i%#names+1 end end
        selected=names[idx] report=selected and compare(selected) or "No other profile."
    end)
    b(308,225,278,"Switch to compared profile",function()
        if selected and report==compare(selected) then T.db:SetProfile(selected) selected=nil report=nil
        elseif selected then report=compare(selected) end
    end)
    text(18,281,565,function() return "Current   "..T.db:GetCurrentProfile().."   ·   Display, strategy and group assignment differences" end,"GameFontNormal")
    text(18,335,565,function() return report or "Choose another profile to preview changes." end)
end)

