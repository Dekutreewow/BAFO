local _,R=...
local N,W=R.WellMet,R.WellMet.WM
local cfg=R.Config
local function plain(x) if not issecretvalue(x) then return x end end
local latest,missed=nil,{}
function R.ResetBrief() latest=nil wipe(missed) end
function R.ClearBrief()
    latest=nil
end
function R.Brief(best,eligible,rows,why,skipped,rejected)
    local q,n,cost,saved,full=R.Queue(best,eligible)
    local ok,total=R.GroupCoverage(rows)
    local d={at=GetTime(),q=q,full=full or q,n=n,cost=cost,saved=saved,rows=rows,ok=ok,total=total,
        counts={0,0,0,0,0},self={},spells={},repeats={},why=why,profile=cfg()}
    local seen,missing={},{}
    for _,r in ipairs(rows) do
        local c,b=r.c,r.b
        d.counts[r.rank]=d.counts[r.rank]+1
        if c.tier==0 and b then d.self[#d.self+1]=r end
        if b then
            local v=seen[b.key]
            if not v then
                v={buff=b,need=0,blocked=0}
                seen[b.key]=v d.spells[#d.spells+1]=v
            end
            if r.rank<=2 then v.need=v.need+1 elseif r.rank==3 then v.blocked=v.blocked+1 end
            if r.left and (not v.left or r.left<v.left) then v.left=r.left end
        end
        if c.tier==1 and c.guid and r.rank==1 and b then missing[c.guid.."|"..b.key]=(c.name or c.unit).." · "..b.name end
    end
    for id,v in pairs(missed) do
        while v[1] and d.at-v[1]>=600 do table.remove(v,1) end
        if not missing[id] then v.active=false end
        if #v==0 and not v.active then missed[id]=nil end
    end
    for id,name in pairs(missing) do
        local v=missed[id] or {}
        if not v.active then v[#v+1]=d.at end
        v.active=true missed[id]=v
        if #v>1 then d.repeats[#d.repeats+1]=name.." ×"..#v end
    end
    table.sort(d.repeats)
    table.sort(d.spells,R.IconBefore)
    d.title,d.target=R.Recommendation(best,skipped,rejected)
    if why then d.title=why d.target=nil end
    d.mana=UnitPower and plain(UnitPower("player",0))
    d.max=UnitPowerMax and plain(UnitPowerMax("player",0))
    d.ratio=d.max and d.max>0 and d.mana and d.mana/d.max
    latest=d
    return d
end
function R.ReadBrief()
    if not W or not W.caster or R.SafeMode() or InCombatLockdown() or not N.AurasReadable() then return end
    if latest and latest.profile==cfg() and GetTime()-latest.at<(cfg().lightweight and 3 or 1) then return latest end
    local best,skipped,cands,rejected,_,eligible,reason=N.Predict(GetTime())
    return R.Brief(best,eligible,R.MonitorRows(cands,skipped,rejected,eligible,cfg()),reason,skipped,rejected)
end
local function meter(f,x,y,width,r,g,b)
    local bg=f:CreateTexture(nil,"BACKGROUND")
    bg:SetPoint("TOPLEFT",x,-y) bg:SetSize(width,7) bg:SetColorTexture(.19,.2,.23,.95)
    local bar=f:CreateTexture(nil,"ARTWORK")
    bar:SetPoint("TOPLEFT",x,-y) bar:SetColorTexture(r,g,b,1)
    return function(fraction)
        bar:SetShown(fraction and fraction>0 or false)
        bar:SetSize(math.max(.1,width*math.min(1,fraction or 0)),7)
    end
end
R.Meter=meter
local marks={"|cffff936aMissing|r","|cffffd16aRenew|r","|cffff936aBlocked|r","|cff7de198Active|r","Off"}
function R.Overview(f,text,b)
    if R.PersonalHome then
        R.PersonalHome(f,text,b,733)
        f.height=1000
    end
    local portrait=f:CreateTexture(nil,"ARTWORK")
    portrait:SetSize(49,49) portrait:SetPoint("TOPLEFT",18,-46) SetPortraitTexture(portrait,"player")
    local function panel(x,y,w,h)
        local bg=f:CreateTexture(nil,"BACKGROUND",nil,-4)
        bg:SetPoint("TOPLEFT",x,-y) bg:SetSize(w,h)
        bg:SetColorTexture(.035,.035,.045,.72)
        local rule=f:CreateTexture(nil,"BACKGROUND",nil,-3)
        rule:SetPoint("TOPLEFT",x,-y) rule:SetSize(w,1)
        rule:SetColorTexture(.78,.59,.26,.72)
    end
    panel(10,108,581,61) panel(10,228,282,199) panel(298,228,293,199) panel(10,525,581,189)
    local d
    local coverage=meter(f,18,151,208,.36,.84,.57)
    local mana=meter(f,378,151,205,.35,.69,1)
    text(79,48,508,function()
        d=R.ReadBrief()
        coverage(d and d.total>0 and d.ok/d.total)
        mana(d and d.ratio)
        return (plain(UnitName("player")) or "Player").."    ·    "..(plain(UnitClass("player")) or "").."    ·    "..(N.ActiveSelfSpec()==2 and "Secondary" or "Primary").."    ·    "..R.TFTB.db:GetCurrentProfile()
    end,"GameFontNormal")
    text(79,74,505,function() return "Buff key    "..(GetBindingKey(N.CLICK_ACTION) or "Unbound").."       "..(R.SafeMode() and "Safe mode" or R.MuteText()) end)
    text(18,119,220,function() return d and d.total>0 and ("Group    %d/%d    %d%%"):format(d.ok,d.total,100*d.ok/d.total) or "Group    —" end,"GameFontNormal")
    text(244,119,132,function() return cfg().stats and "Given    "..R.Stats("session")[1] or "Stats off" end)
    text(378,119,205,function() return d and d.ratio and ("Mana    %d%%"):format(100*d.ratio) or "Mana    —" end,"GameFontNormal")
    for i,v in ipairs({{"Self","self"},{"Party / Raid","party"},{"Others","others"},{"Grid","grid"}}) do
        if i==1 or not W.caster.selfOnly then
            b(18+(i-1)*144,181,137,v[1],function() if i==4 then R.OpenGrid("party") else W:OpenOptions(v[2]) end end)
        end
    end
    text(18,240,260,"MY BUFFS","GameFontNormal")
    text(306,240,270,"NEXT BUFF","GameFontNormal")
    for i=1,5 do
        local h=CreateFrame("Frame",nil,f)
        h:SetSize(274,25) h:SetPoint("TOPLEFT",18,-264-(i-1)*29) h:EnableMouseMotion(true)
        h:SetScript("OnEnter",function(self)
            local r=d and d.self[i]
            if r then
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                local id=N.SpellId(r.b)
                if id then GameTooltip:SetSpellByID(id) else GameTooltip:SetText(r.b.name) end
                GameTooltip:AddLine(r.state,1,.8,.4) GameTooltip:Show()
            end
        end)
        h:SetScript("OnLeave",function() GameTooltip:Hide() end)
        local l=text(18,266+(i-1)*29,278,function()
            local r=d and d.self[i]
            if r then return R.SpellArt(r.b,19).." "..r.b.name.."  "..marks[r.rank] end
            return i==1 and (W.db.self.enabled and "No readable assignment" or "Self disabled") or ""
        end)
        l:SetWordWrap(false)
    end
    text(306,268,275,function() return d and d.title or "Prediction paused" end)
    text(306,312,275,function() return d and d.target or "" end)
    text(306,356,275,function() return d and ("%d missing    %d expiring    %d blocked"):format(d.counts[1],d.counts[2],d.counts[3]) or "" end)
    text(306,390,270,function() return d and d.cost and "Estimated cost    "..d.cost.." mana" or "" end)
    local links={{"Templates","templates"},{"Assistant","assistant"},{"Floating HUD","floating"},{"Settings","personal"},{"Readiness","center"},{"Buff Manager","manager"},{"Help","guide"},{"Classic view","classic"}}
    if W.classToken=="PALADIN" then links[1]={"Optimize","optimize"} end
    if W.caster.selfOnly then links[6]={"My buffs","tracker"} end
    for i,v in ipairs(links) do
        b(18+(i-1)%4*144,438+math.floor((i-1)/4)*39,137,v[1],function() R.OpenOptionsWindow(v[2]) end)
    end
    text(18,535,565,function() return cfg().overviewPanel or "Recent buffs" end,"GameFontNormal")
    for i=1,5 do
        text(18,562+(i-1)*30,562,function()
            if cfg().overviewPanel=="Queue" then
                local v=d and d.q[i]
                return v and R.SpellArt(v.buff,18).."  "..v.buff.name.."   >   "..v.cand.name or ""
            elseif cfg().overviewPanel=="Assignments" then
                local r=d and d.rows[i]
                return r and (r.c.name or r.c.unit).."    "..(r.b and r.b.name or "—").."    "..r.state or ""
            end
            local item=R.history[i]
            return item and item.clock.."    "..item.name.."    "..item.spell or i==1 and (cfg().history and "No buffs recorded yet" or "Enable recording under Buff history.") or ""
        end)
    end
end
function R.ReagentReport()
    if not W or not W.caster or InCombatLockdown() then return "Reagent check paused" end
    local issues={}
    for _,key in ipairs(W.caster.order) do
        local b=W.caster.buffs[key]
        local group=key=="INTELLECT" or key=="MARK" or key=="FORTITUDE" or key=="SPIRIT" or key=="SHADOW_PROT"
        local name=b.greater and b.name or group and b.alt and b.alt[1]
        if name and C_Spell.GetSpellCastCount then
            local info=C_Spell.GetSpellInfo(name)
            if info and info.spellID and plain(C_SpellBook.IsSpellKnown(info.spellID)) and plain(C_Spell.GetSpellCastCount(info.spellID))==0 then issues[name]=true end
        end
    end
    local list={}
    for k in pairs(issues) do list[#list+1]=k end
    table.sort(list)
    return #list>0 and "Check supplies for "..table.concat(list,", ") or "No readable reagent shortage"
end
R.ExtraKeywords.readiness="why missing blocked supplies checklist pre pull report mana efficiency"
R.SuitePage("readiness","Pre-pull readiness",2.16,910,function(f,text,b,cycle)
    local d
    text(18,58,565,function()
        d=R.ReadBrief()
        if not d then return "Live checks paused." end
        return ("%d/%d group members covered     %d missing     %d expiring     %d blocked"):format(d.ok,d.total,d.counts[1],d.counts[2],d.counts[3])
    end,"GameFontNormal")
    text(18,118,565,function() return (GetBindingKey(N.CLICK_ACTION) or "Bind your buff key").."    ·    "..(W.db.party.enabled and "Group on" or "Group off").."    ·    "..(R.ManaWarning() or "No mana reserve warning") end)
    text(18,165,565,R.ReagentReport)
    text(18,229,565,function()
        if not d then return "" end
        local suggestion=d.saved and d.saved>0 and ("Estimated group spell savings   "..d.saved.." mana") or not cfg().groupSpell and "Review group spells under Strategy to reduce repeated casts." or "No projected group spell savings."
        if d.cost and d.mana and d.cost>d.mana then suggestion=suggestion.."  Recover mana before the pull." end
        return suggestion
    end)
    text(18,296,565,function() return d and ("Repeated gaps in 10 min    "..(#d.repeats>0 and table.concat(d.repeats,", ") or "None observed")) or "" end)
    b(18,370,179,"Strategy",function() R.OpenOptionsWindow("strategy") end)
    b(207,370,179,"Assignments",function() W:OpenOptions(W.caster.selfOnly and "self" or "party") end)
    if not W.caster.selfOnly then b(396,370,179,"Raid duties",function() R.OpenOptionsWindow("duties") end) end
    text(18,427,560,"CHECK BEFORE PULL   ·   First 12 outstanding assignments","GameFontNormal")
    text(18,468,565,function()
        local lines={}
        for _,r in ipairs(d and d.rows or {}) do
            if r.rank<4 and #lines<12 then lines[#lines+1]=(r.c.name or r.c.unit).."    "..(r.b and r.b.name or "—").."    "..r.state end
        end
        return table.concat(lines,"\n\n")
    end)
end,function() return W~=nil end)

