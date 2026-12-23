local _,R=...
local names={"Anvil","Birch","Cinder","Dawn","Ember"}
local spells={"Fortitude","Intellect","Mark","Kings"}
local icons={135987,135932,136078,135995}
function R.TrainingData(n,state)
    local rows={}
    for i=1,n do
        local r={name=names[(i-1)%5+1].." "..math.ceil(i/5),buffs={}}
        for j=1,#spells do
            local k=i*3+j
            r.buffs[j]=state=="Ready" and 4 or state=="Restricted" and 3 or state=="After wipe" and 1 or k%11==0 and 3 or k%7==0 and 2 or k%5==0 and 1 or 4
        end
        rows[i]=r
    end
    return rows
end
R.ExtraKeywords.practice="demo demonstration test tutorial fictional party raid simulate training"
local labels={"|cffff936aMissing","|cffffd16aRenew","|cffccccccUnknown","|cff7de198Active"}
function R.TrainingNext(rows)
    local ok,u,k=0
    for i,r in ipairs(rows) do
        local ready=not r.block
        for j,s in ipairs(r.buffs) do
            if s~=4 then ready=false end
            if not r.block and s<3 and (not u or s<rows[u].buffs[k]) then u,k=i,j end
        end
        if ready then ok=ok+1 end
    end
    return ok,u,k
end
R.SuitePage("practice","Practice mode",1.09,554,function(f,text,b,cycle)
    local opt={size=5,scenario="Mixed",role="Raid"}
    local rows,first,u,k,elapsed,running,casts,mistakes
    local roles={Raid=spells,Priest={"Fortitude","Spirit"},Mage={"Intellect"},Druid={"Mark","Thorns"},Paladin={"Kings","Might"},Shaman={"Shield","Imbue"},Rogue={"Main hand","Off hand"},Hunter={"Aspect","Pet"},Warrior={"Shout"},Warlock={"Armor","Demon"}}
    local function init(r,i)
        r.time={}
        for j=1,4 do
            if j>#roles[opt.role] then r.buffs[j]=nil
            else r.time[j]=r.buffs[j]==2 and 10 or 35+(i*7+j*3)%55 end
        end
        return r
    end
    local function reset()
        rows=R.TrainingData(opt.size,opt.scenario)
        for i,r in ipairs(rows) do init(r,i) end
        first,elapsed,running,casts,mistakes=1,0,false,0,0
    end
    reset()
    cycle(18,51,144,"Players",function() return opt end,"size",{1,5,10,20,40},5,reset)
    cycle(170,51,206,"Scenario",function() return opt end,"scenario",{"Mixed","After wipe","Ready","Restricted"},"Mixed",reset)
    cycle(384,51,201,"Drill",function() return opt end,"role",{"Raid","Priest","Mage","Druid","Paladin","Shaman","Rogue","Hunter","Warrior","Warlock"},"Raid",reset)
    local meter=R.Meter(f,18,120,566,.38,.84,.55)
    text(18,92,570,function()
        local ok
        ok,u,k=R.TrainingNext(rows)
        meter(ok/#rows)
        if ok==#rows then
            running=false
            return ("Complete   %d/%d covered    %d casts    %s"):format(ok,#rows,casts,casts>0 and math.floor(100*(casts-mistakes)/casts).."% on priority" or "No casts")
        end
        return ok.."/"..#rows.." covered    "..(u and "Next   "..roles[opt.role][k].." for "..rows[u].name or "Resolve unknown or blocked players")
    end,"GameFontNormal")
    local function cast(i,j)
        local r=rows[i]
        if not u or not r or r.block or not r.buffs[j] or r.buffs[j]>=3 then return end
        casts=casts+1
        if r.buffs[j]~=rows[u].buffs[k] then mistakes=mistakes+1 end
        r.buffs[j],r.time[j]=4,120
    end
    b(18,135,148,"Simulate next",function() if u then cast(u,k) first=1+5*math.floor((u-1)/5) end end)
    b(172,135,102,function() return running and "Pause" or "Resume" end,function() running=not running end)
    b(280,135,96,"Restart",reset)
    b(382,135,98,"Previous",function() first=math.max(1,first-5) end)
    b(486,135,98,"Next page",function() if first+5<=#rows then first=first+5 end end)
    text(18,178,135,function() return first.."-"..math.min(first+4,#rows).." of "..#rows end)
    for j=1,4 do text(155+(j-1)*108,178,107,function()
        return (opt.role=="Raid" and "|T"..icons[j]..":16:16|t " or "")..(roles[opt.role][j] or "")
    end) end
    for i=1,5 do
        local y=204+(i-1)*34
        local button
        button=b(18,y,128,function()
            local r=rows[first+i-1]
            button:SetShown(r~=nil)
            return r and (r.block or r.name) or ""
        end,function()
            local r=rows[first+i-1]
            if r.block=="Dead" then r.block=nil for j in ipairs(r.buffs) do r.buffs[j]=1 end
            elseif r.block then r.block="Dead" else r.block="Out of range" end
        end)
        for j=1,4 do
            local cell
            cell=b(152+(j-1)*108,y,104,function()
                local r=rows[first+i-1]
                local s=r and r.buffs[j]
                cell:SetShown(s~=nil)
                if not s then return "" end
                if r.block then return "-" end
                local label=(s==2 or s==4) and (s==2 and "|cffffd16aRenew " or "|cff7de198Up ")..r.time[j].."s" or labels[s]
                return (first+i-1==u and j==k and "> " or "")..label.."|r"
            end,function()
                local n=first+i-1
                local r=rows[n]
                if r.block then return end
                if IsShiftKeyDown() then cast(n,j) return end
                r.buffs[j]=r.buffs[j]%4+1
                r.time[j]=r.buffs[j]==2 and 10 or 90
            end)
        end
    end
    local join=b(18,379,128,"Join",function()
        if #rows<40 then local n=#rows+1 rows[n]=init(R.TrainingData(n,"After wipe")[n],n) first=1+5*math.floor((n-1)/5) end
    end)
    local leave=b(152,379,146,"Leave (last)",function()
        if #rows>1 then table.remove(rows) if first>#rows then first=first-5 end end
    end)
    local revive=b(304,379,280,"Return all / resurrect",function()
        for _,r in ipairs(rows) do
            if r.block=="Dead" then for j in ipairs(r.buffs) do r.buffs[j]=1 end end
            r.block=nil
        end
    end)
    local help=text(18,423,565,"Simulation only. Click a cell to change its state or Shift-click to cast. Missing takes priority over amber renewals. Click a name to cycle range, death and resurrection. Resume starts the clock.")
    local baseRefresh=f.refresh
    local previous
    function f.refresh()
        local visible=math.min(5,#rows-first+1)
        if previous~=visible then
            previous=visible
            local y=209+34*visible
            for _,p in ipairs({{join,18},{leave,152},{revive,304},{help,18,44}}) do
                p[1]:ClearAllPoints()
                p[1]:SetPoint("TOPLEFT",p[2],-y-(p[3] or 0))
            end
            f:SetHeight(y+161)
        end
        baseRefresh()
    end
    f:HookScript("OnHide",function() running=false end)
    f:HookScript("OnUpdate",function(_,dt)
        if not running or InCombatLockdown() then return end
        elapsed=elapsed+dt
        if elapsed<1 then return end
        local seconds=math.floor(elapsed)
        elapsed=elapsed-seconds
        for _,r in ipairs(rows) do
            for j,s in ipairs(r.buffs) do
                if s==2 or s==4 then
                    r.time[j]=math.max(0,r.time[j]-seconds)
                    r.buffs[j]=r.time[j]==0 and 1 or r.time[j]<=15 and 2 or 4
                end
            end
        end
        f.refresh()
    end)
end)
