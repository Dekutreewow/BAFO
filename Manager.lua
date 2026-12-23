local _,R=...
local N,W=R.WellMet,R.WellMet.WM
local function saved()
    local c=R.Character()
    if type(c.buffPreferences)~="table" then c.buffPreferences={} end
    return c.buffPreferences
end
function R.SavedBuff(id)
    if not R.Character() then return end
    local k=saved()[id]
    if k=="NONE" or k and W.caster.buffs[k] and not W.caster.buffs[k].selfOnly then return k end
end
local function plain(x) if not issecretvalue(x) then return x end end
local function eligible(c)
    return c and c.guid and c.class and c.tier==1 and plain(UnitGUID(c.unit))==c.guid and not InCombatLockdown() and not R.SafeMode()
end
local function inspect(c,b)
    if not eligible(c) or not N.AurasReadable() or plain(UnitIsConnected(c.unit))~=true or plain(UnitIsDeadOrGhost(c.unit))~=false or not plain(UnitIsVisible(c.unit)) then return "?","Unavailable" end
    local a=N.AuraTimes(c.unit,b)
    if a then
        local left=type(a.left)=="number" and R.Clock(a.left) or "Active"
        return a.source=="mine" and "|cff8def98+|r" or "|cff77cfff+|r",(a.caster or a.source or "Unknown").."   "..left
    end
    if N.AuraState(c.unit,b)=="absent" then return "|cffffba62–|r","Absent" end
    return "?","Unavailable"
end
local function stage(c,k,scope)
    if not eligible(c) then return nil,"Roster changed or combat started." end
    local b=W.caster.buffs[k]
    if k~="NONE" and k~="DEFAULT" and (not b or b.selfOnly or b.independent or not N.IsKnown(b)) then return nil,"Choose a learned group spell." end
    local req=(N.Requests.Active() or {})[c.guid]
    local warnings={}
    if req then warnings[#warnings+1]=req.buff=="NONE" and "Opt-out stays in force" or "Request   "..req.buff end
    if R.Override(c) then warnings[#warnings+1]="Current override   "..R.Override(c) end
    if b then
        local mark,why=inspect(c,b)
        if mark:find("+",1,true) then warnings[#warnings+1]="Covered by "..why end
        if b.exclusive then warnings[#warnings+1]="Replaces "..b.exclusive end
    end
    if scope=="Class" then warnings[#warnings+1]="Changes Party / Raid defaults. Overrides remain." end
    return {c=c,key=k,scope=scope,profile=R.Config()},scope.."   "..(scope=="Class" and c.class or c.name).." > "..(b and b.name or k).."    "..table.concat(warnings,"    ")
end
local function apply(p)
    if not p or p.profile~=R.Config() or not eligible(p.c) then return "Select a current player first." end
    local c,k=p.c,p.key
    local _,manual=R.TeamData()
    local b=W.caster.buffs[k]
    if b and not N.IsKnown(b) then return "Spell unavailable." end
    if p.scope=="Class" and b then
        if W.caster.mode=="assign" then
            local old=N.AssignValue(W.db.party,"assign",c.class)
            for i=2,6 do
                local field=N.RankedBlessingFields[i]
                if N.AssignValue(W.db.party,field,c.class)==k then W.db.party[field][c.class]=old end
            end
            W.db.party.assign[c.class]=k
        else N.StackSet(W.caster,b,c.class,true,W.db.party.stack) end
    elseif k=="DEFAULT" then manual[c.guid]=nil saved()[c.guid]=nil
    elseif p.scope=="Remember" then saved()[c.guid]=k manual[c.guid]=nil
    else manual[c.guid]=k end
    if W.refreshOptions then W.refreshOptions() end
    R.RefreshHUD()
    return "Applied. Group-only changes clear when you leave."
end
R.ManagerStage=stage R.ManagerApply=apply
R.ExtraKeywords.manager="individual assignment player class role subgroup filter overrides"
R.SuitePage("manager","Buff Manager",1.05,795,function(f,text,b,cycle)
    local filter={class="All",role="All",group="All",state="All"}
    local function get() return filter end
    local classes={"All"}
    for _,v in ipairs(N.TargetClasses) do classes[#classes+1]=v end
    local offset,plan,message=0,nil,"Click a spell for a player. Shift-click for their class. Right-click for more options."
    local function reset() offset=0 end
    cycle(18,55,142,"",get,"class",classes,"All",reset)
    cycle(163,55,139,"",get,"role",{"All","TANK","HEALER","DAMAGER","NONE"},"All",reset)
    cycle(305,55,120,"Grp",get,"group",{"All",1,2,3,4,5,6,7,8},"All",reset)
    cycle(429,55,153,"",get,"state",{"All","Missing","Expiring","Blocked","Covered","Unassigned"},"All",reset)
    local cells={}
    for j,k in ipairs(W.caster.order) do text(166+(j-1)*39,96,36,R.SpellArt(W.caster.buffs[k],22)) end
    text(18,100,141,"PLAYER","GameFontNormal")
    text(448,100,138,"ASSIGNMENT","GameFontNormal")
    local function selectCell(c,k,scope) plan,message=stage(c,k,scope) end
    for i=1,10 do
        local y=126+(i-1)*34
        local row={}
        cells[i]=row
        row.name=text(18,y+7,143,"")
        row.name:SetWordWrap(false)
        row.note=text(446,y+7,141,"")
        row.note:SetWordWrap(false)
        for j,k in ipairs(W.caster.order) do
            local h=CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
            h:SetSize(36,31) h:SetPoint("TOPLEFT",163+(j-1)*39,-y)
            R.StyleButton(h) row[j]=h
            h:RegisterForClicks("LeftButtonUp","RightButtonUp")
            h:SetScript("OnClick",function(_,btn)
                local c=row.c
                if not eligible(c) then return end
                if btn=="RightButton" then
                    MenuUtil.CreateContextMenu(h,function(_,menu)
                        menu:CreateTitle(c.name)
                        for _,item in ipairs({{"Remember spell",k,"Remember"},{"Exclude this group","NONE","Player"},{"Remember exclusion","NONE","Remember"},{"Forget overrides","DEFAULT","Player"}}) do
                            menu:CreateButton(item[1],function() selectCell(c,item[2],item[3]) f.refresh() end)
                        end
                    end)
                else selectCell(c,k,IsShiftKeyDown() and "Class" or "Player") end
                f.refresh()
            end)
            h:HookScript("OnEnter",function()
                if not row.c then return end
                local spell=W.caster.buffs[k]
                local _,why=inspect(row.c,spell)
                GameTooltip:SetOwner(h,"ANCHOR_RIGHT") GameTooltip:SetText(spell.name)
                GameTooltip:AddLine(row.c.name.."    "..why,1,.8,.45) GameTooltip:Show()
            end)
            h:HookScript("OnLeave",function() GameTooltip:Hide() end)
        end
    end
    local total=0
    text(18,481,564,function()
        local d=R.ReadBrief()
        local seen,list={},{}
        for _,r in ipairs(d and d.rows or {}) do
            local c=r.c
            if eligible(c) then
                local role=plain(UnitGroupRolesAssigned(c.unit)) or "NONE"
                local group=R.Subgroup(c)
                local status=({"Missing","Expiring","Blocked","Covered","Unassigned"})[r.rank]
                if (filter.class=="All" or c.class==filter.class) and (filter.role=="All" or role==filter.role)
                    and (filter.group=="All" or group==filter.group) and (filter.state=="All" or status==filter.state) then
                    local v=seen[c.guid]
                    if not v then v={c=c,assigned={},status={}} seen[c.guid]=v list[#list+1]=v end
                    if r.b then v.assigned[r.b.key]=true v.status[r.b.key]=r.rank end
                end
            end
        end
        total=#list offset=math.min(offset,math.max(0,total-1))
        for i,row in ipairs(cells) do
            local v=list[offset+i]
            row.c=v and v.c
            row.name:SetText(v and R.ClassIcon(v.c.class)..v.c.name or "")
            local art={}
            for j,k in ipairs(W.caster.order) do
                row[j]:SetShown(v~=nil)
                if v then
                    local spell=W.caster.buffs[k]
                    local mark=inspect(v.c,spell)
                    if v.status[k]==2 then mark="|cffffcc66~|r" elseif v.status[k]==3 then mark="|cffff8855!|r" end
                    row[j]:SetText(mark)
                    if v.assigned[k] then art[#art+1]=R.SpellArt(spell,16) end
                end
            end
            row.note:SetText(v and (R.Override(v.c) or table.concat(art)) or "")
        end
        return (total==0 and "No matching party members" or (offset+1).."–"..math.min(offset+10,total).." / "..total).."     Green yours   Blue other   ~ renew   ! blocked   – absent   ? unknown"
    end)
    b(18,517,90,"Prev",function() offset=math.max(0,offset-10) end)
    b(114,517,90,"Next",function() if offset+10<total then offset=offset+10 end end)
    b(210,517,180,"Missing only",function() filter.state="Missing" offset=0 end)
    b(396,517,184,W.classToken=="PALADIN" and "Optimize" or "Class grid",function() R.OpenOptionsWindow(W.classToken=="PALADIN" and "optimize" or "grid") end)
    text(18,576,562,function() return message end,"GameFontNormal")
    b(18,662,180,"Apply preview",function() message=apply(plan) plan=nil end)
    b(208,662,180,"Cancel",function() plan=nil message="Preview cleared." end)
    b(18,712,276,"Plan bulk edits",function() R.OpenOptionsWindow("batch") end)
    b(306,712,275,"Why skipped?",function() R.OpenOptionsWindow("why") end)
    b(398,662,182,"Clear temporary",function() local _,manual=R.TeamData() wipe(manual) plan=nil R.RefreshHUD() end)
end,function() return W and W.caster and not W.caster.selfOnly end)

