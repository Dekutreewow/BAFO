local _,R=...
local W=R.WellMet.WM
local cfg=R.Config
local ranks={Missing=1,Expiring=2,Blocked=3,Covered=4,Unassigned=5}
function R.GroupCoverage(rows)
    local seen,ok,total={},0,0
    for _,r in ipairs(rows) do
        local c=r.c
        if c and c.tier~=0 and c.tier~=2 and c.unit~="player" and r.rank<5 and not r.excluded then
            local k=c.guid or c.unit
            if seen[k]==nil then total=total+1 seen[k]=true end
            if r.rank~=4 then seen[k]=false end
        end
    end
    for _,covered in pairs(seen) do if covered then ok=ok+1 end end
    return ok,total
end
function R.FilterRows(rows,c,board)
    local show,counts={},{0,0,0,0,0}
    local rank=ranks[c.filter]
    for _,r in ipairs(rows) do
        counts[r.rank]=counts[r.rank]+1
        if rank and rank==r.rank or not rank and (not c.attention or r.rank<4) then show[#show+1]=r end
    end
    local ok,total=R.GroupCoverage(rows)
    board.summary=("%d/%d covered    %d missing    %d expiring    %d blocked"):format(ok,total,counts[1],counts[2],counts[3])
    if board.cover then
        board.cover:SetWidth(math.max(.1,448*ok/math.max(total,1)))
        board.cover:SetShown(ok>0)
    end
    return show
end
function R.GroupHeaders(matrix,list,step)
    local headers=matrix.groupButtons
    for _,h in pairs(headers) do h:Hide() end
    local shown,slots={},0
    local last
    for _,d in ipairs(list) do
        local group=d.rows[1].subgroup
        if group and group~=last then
            local h=headers[group]
            if not h then
                h=CreateFrame("Button",nil,matrix)
                headers[group]=h
                h:SetSize(444,step)
                h:SetNormalFontObject("GameFontNormalSmall")
                h:SetScript("OnClick",function()
                    if InCombatLockdown() then return end
                    matrix.folded[group]=not matrix.folded[group]
                    if matrix.redraw then matrix.redraw() else R.UpdateDisplays() end
                end)
            end
            h.offset=slots h:SetHeight(step)
            h:SetText((matrix.folded[group] and "+  " or "−  ").."Group "..group)
            h:EnableMouse(matrix.demo or not cfg().through and not R.moving)
            h:Show()
            slots=slots+1
        end
        last=group
        if not group or not matrix.folded[group] then
            d.extra=slots-#shown
            shown[#shown+1]=d slots=slots+1
        end
    end
    return shown,slots-#shown
end
R.ExtraKeywords.monitor="raid subgroup missing coverage filter scale opacity simulation preview"
R.SuitePage("monitor","Monitor layout",2.12,1190,function(f,text,b,cycle)
    local redraw
    local function opt(i,label,k,values,d)
        cycle(18+i%2*288,56+math.floor(i/2)*40,280,label,cfg,k,values,d,function() R.RefreshHUD() if redraw then redraw() end end)
    end
    opt(0,"Group monitor","monitor",{false,true},false)
    opt(1,"Automatic raid grid","autoGrid",{false,true},false)
    opt(2,"Show","filter",{"All","Missing","Expiring","Blocked","Covered","Unassigned"},"All")
    opt(3,"Scale (%)","boardScale",{70,80,90,100,110,120,130},100)
    opt(4,"Opacity (%)","boardAlpha",{40,55,70,85,100},100)
    opt(5,"Sort","sort",{"Missing","Time","Roster","Class","Subgroup"},"Missing")
    text(18,192,560,"Automatic mode uses the party list and a raid grid with clickable subgroup headers. The preview below uses fictional players and never changes your live assignments.")
    local board=CreateFrame("Frame",nil,f,"BackdropTemplate")
    board:SetSize(476,120) board:SetPoint("TOPLEFT",18,-372)
    R.Theme.paint(board,"panel")
    board.demo=true board.cover=false board.lines={} board.matrix=nil
    board.title=board:CreateFontString(nil,"OVERLAY","GameFontNormal")
    board.title:SetPoint("TOPLEFT",12,-10)
    local size,scenario=5,"Mixed"
    local function draw()
        local rows={}
        for i=1,size do
            local key=W.caster.order[(i-1)%#W.caster.order+1]
            local rank=(i%7==0 and 3 or i%4==0 and 2 or i%5==0 and 1 or 4)
            if scenario=="Ready" then rank=4 elseif scenario=="Missing" then rank=1 elseif scenario=="Blocked" then rank=3 end
            local class=R.WellMet.TargetClasses[(i-1)%9+1]
            rows[i]={c={unit="sample"..i,name="Player "..i,class=class},b=W.caster.buffs[key],rank=rank,subgroup=math.ceil(i/5)}
        end
        if scenario=="Partial" and #W.caster.order>1 then
            for i=1,size do
                local row=rows[i]
                rows[#rows+1]={c=row.c,b=W.caster.buffs[W.caster.order[i%#W.caster.order+1]],rank=4,subgroup=row.subgroup}
            end
            table.sort(rows,function(a,b) return a.subgroup<b.subgroup end)
        end
        R.Matrix(board,R.FilterRows(rows,cfg(),board),{compactRaid=true,through=true})
    end
    local choices={"Mixed","Ready","Missing","Blocked","Partial"}
    b(18,310,275,function() return "Scenario    "..scenario end,function()
        for i,name in ipairs(choices) do if name==scenario then scenario=choices[i%#choices+1] break end end
        draw()
    end)
    redraw=draw
    board.redraw=draw
    b(18,265,180,"Simulate party",function() size=5 draw() end)
    b(208,265,180,"Simulate raid",function() size=40 draw() end)
    b(398,265,180,"Live displays",function() R.OpenOptionsWindow("displays") end)
    f:HookScript("OnShow",draw)
    draw()
end,function() return W and W.caster and not W.caster.selfOnly end)

