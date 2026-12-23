local _,R=...
local N=R.WellMet
local W=N.WM
local cfg=R.Config
local function groupCaster() return W and W.caster and not W.caster.selfOnly end
local function snapshot(s)
    local result={}
    local fields=W.caster.mode=="stack" and {"stack"} or N.RankedBlessingFields
    for _,key in ipairs(fields) do result[key]=R.CopyInto({},W.db[s][key] or {}) end
    return result
end
local function equal(a,b)
    if type(a)~="table" then return a==b end
    if type(b)~="table" then return false end
    for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
function R.PlanGrid(s)
    local original=snapshot(s)
    return {original=original,section=s,draft=R.CopyInto({},original),owner=cfg()}
end
function R.ApplyGrid(plan)
    if not groupCaster() or R.SafeMode() or InCombatLockdown() or cfg()~=plan.owner or not equal(plan.original,snapshot(plan.section)) then return false end
    R.Track()
    for k,v in pairs(plan.draft) do R.CopyInto(W.db[plan.section][k],v) end
    if W.refreshOptions then W.refreshOptions() end
    R.RefreshHUD()
    return true
end
R.ExtraKeywords.batch="drag preview rows columns copy defaults role override"
R.SuitePage("batch","Plan assignments",1.065,872,function(f,text,b,cycle)
    local plan=R.PlanGrid("party")
    local status,origin="",nil
    local opts={section="party",role="TANK",spell="Default"}
    local function reset() plan=R.PlanGrid(opts.section) origin=nil status="" end
    cycle(18,54,200,"Edit",function() return opts end,"section",{"party","others"},"party",reset)
    b(226,54,173,"Copy other grid",function() R.GridBulk(opts.section,"copy",plan.draft) end)
    b(407,54,176,"Class defaults",function() R.GridBulk(opts.section,"default",plan.draft) end)
    text(18,105,566,"Drag across cells or click a class or spell. Gold shows pending changes. Switching sections discards the preview.")
    local keys=W.caster.order
    local width=math.floor(422/#keys)
    local function mark(i,j,original)
        return R.GridCell(original and plan.original or plan.draft,plan.section,N.TargetClasses[i],W.caster.buffs[keys[j]])
    end
    local function paint(i,j,k,l)
        if InCombatLockdown() or cfg()~=plan.owner then return end
        local add=not mark(i,j) or mark(i,j)=="-"
        status=""
        for y=math.min(i,k),math.max(i,k) do
            for x=math.min(j,l),math.max(j,l) do
                local spell=W.caster.buffs[keys[x]]
                local state=mark(y,x)
                if state and (state=="-")==add then
                    if add and not N.IsKnown(spell) then status="Unlearned spells skipped."
                    else
                        if add and spell.exclusive then status="Conflicting magic effects replace each other." end
                        R.GridCell(plan.draft,plan.section,N.TargetClasses[y],spell,"toggle")
                    end
                end
            end
        end
    end
    local matrix={}
    for j,key in ipairs(keys) do
        local spell=W.caster.buffs[key]
        local header=b(163+(j-1)*width,163,width-4,R.SpellArt(spell,21),function() paint(1,j,#N.TargetClasses,j) end)
        header:HookScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_RIGHT") GameTooltip:SetText(spell.name) GameTooltip:AddLine(N.IsKnown(spell) and "Toggle this column" or "Learn this spell to assign it.") GameTooltip:Show() end)
        header:HookScript("OnLeave",function() GameTooltip:Hide() end)
    end
    for i,class in ipairs(N.TargetClasses) do
        local y=164+i*35
        b(18,y,140,class,function() paint(i,1,i,#keys) end)
        for j,key in ipairs(keys) do
            local cell
            cell=b(163+(j-1)*width,y,width-4,function()
                if cfg()~=plan.owner then reset() end
                local v=mark(i,j)
                if not v then return "n/a" end
                if v~=mark(i,j,true) then return "|cffffcf65["..v.."]|r" end
                return v
            end,function() paint(i,j,i,j) end)
            matrix[#matrix+1]={cell,i,j}
            cell:RegisterForDrag("LeftButton")
            cell:SetScript("OnDragStart",function() origin={i,j} end)
            cell:SetScript("OnDragStop",function()
                if not origin then return end
                for _,c in ipairs(matrix) do
                    if c[1]:IsMouseOver() then paint(origin[1],origin[2],c[2],c[3]) break end
                end
                origin=nil f.refresh()
            end)
        end
    end
    text(18,531,565,function()
        local changes,cost,items,unknown=0,0,0,false
        for i in ipairs(N.TargetClasses) do
            for j,key in ipairs(keys) do
                local v=mark(i,j)
                if v~=mark(i,j,true) then
                    changes=changes+1
                    if v and v~="-" then
                        local spell=W.caster.buffs[key]
                        local n=R.ManaCost(spell)
                        if n then cost=cost+n else unknown=true end
                        if spell.greater then items=items+1 end
                    end
                end
            end
        end
        return changes.." changes    "..(unknown and "?" or cost).." mana    "..items.." greater casts (one per changed choice)"
    end,"GameFontNormal")
    for i,title in ipairs({"Apply preview","Discard","Undo","Redo"}) do
        b(18+(i-1)*143,577,136,title,function()
            local msg=""
            if i==1 then msg=R.ApplyGrid(plan) and "Applied." or "Settings changed or locked. Preview discarded."
            elseif i==3 then msg=R.Undo() elseif i==4 then msg=R.Redo() end
            reset() status=msg
        end)
    end
    text(18,625,562,function() return status end)
    text(18,676,565,"Party role override   /   Individual assignments take priority.","GameFontNormal")
    local spells={"Default"}
    for _,key in ipairs(keys) do spells[#spells+1]=key end
    cycle(18,713,170,"Role",function() return opts end,"role",{"TANK","HEALER","DAMAGER"},"TANK")
    cycle(196,713,224,"Spell",function() return opts end,"spell",spells,"Default")
    b(428,713,155,"Save role",function()
        local spell=W.caster.buffs[opts.spell]
        if R.SafeMode() then return end
        if opts.spell~="Default" and (not spell or spell.independent or spell.selfOnly or not N.IsKnown(spell)) then status="Select a learned group spell." return end
        local rules=R.Map(R.Map(cfg(),"roleBuffs"),W.classToken)
        rules[opts.role]=opts.spell~="Default" and opts.spell or nil
        R.RefreshHUD() status="Role saved."
    end)
    text(18,773,565,function()
        local rules=R.Map(R.Map(cfg(),"roleBuffs"),W.classToken)
        return "Saved for "..opts.role.."    "..(rules[opts.role] or "Class defaults")
    end)
end,groupCaster)
function R.RoleChoice(c)
    if not groupCaster() or c.tier~=1 or not UnitGroupRolesAssigned or R.SafeMode() or InCombatLockdown() then return end
    local roles=cfg().roleBuffs
    local choices=type(roles)=="table" and roles[W.classToken]
    local role=R.PlainValue(UnitGroupRolesAssigned(c.unit))
    local key=type(choices)=="table" and choices[role]
    local b=key and W.caster.buffs[key]
    if b and not b.selfOnly and not b.independent and N.IsKnown(b) then return key end
end
R.SuitePage("why","Why skipped?",1.068,699,function(f,text,b)
    local rows,offset,selected={},0,nil
    text(18,54,565,function()
        local d=R.ReadBrief()
        rows=d and d.rows or {}
        if offset>=#rows then offset=0 end
        return d and #rows.." live checks   /   Select a player and spell for details." or "Checks paused or unavailable."
    end)
    for i=1,9 do
        local btn
        btn=b(18,95+(i-1)*35,565,function()
            local r=rows[offset+i] btn:SetShown(r~=nil)
            return r and (r.c.name or r.c.unit).."    "..(r.b and r.b.name or "-").."    "..r.state or ""
        end,function() selected=rows[offset+i] end)
    end
    b(18,425,134,"Previous",function() offset=math.max(0,offset-9) end)
    b(161,425,134,"Next",function() if offset+9<#rows then offset=offset+9 end end)
    b(304,425,279,"Assignments",function() R.OpenOptionsWindow("manager") end)
    text(18,485,565,function()
        if not selected then return "" end
        for _,r in ipairs(rows) do
            if (r.c.guid or r.c.unit)==(selected.c.guid or selected.c.unit) and r.b==selected.b then
                local paid=r.b and R.ManaCost(r.b)
                local action=r.state:lower():find("range") and "Move closer." or r.rank==5 and "Review class assignments." or r.rank==4 and "Already covered." or r.rank<3 and "Eligible for the buff queue." or "Resolve the condition above and recheck."
                return (r.c.name or r.c.unit).."    "..r.state.."\nMana cost    "..(paid or "?").."    "..(R.ManaWarning() or "No reserve warning").."\n"..R.ReagentReport().."\n"..action
            end
        end
        return "Roster or spell changed. Select a new row."
    end)
end,groupCaster)
