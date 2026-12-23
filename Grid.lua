local _,R=...
local N=R.WellMet
local W=N.WM
local section="party"
local function allowed(b,s)
    return b and not b.independent and not (s=="others" and (b.greater or b.partyOnly))
end
local function ranks(cfg,s,class)
    local keys,seen={},{}
    for i,field in ipairs(N.RankedBlessingFields) do
        if s=="others" and i>3 then break end
        local k=N.AssignValue(cfg,field,class)
        if allowed(W.caster.buffs[k],s) and not seen[k] then
            keys[#keys+1]=k
            seen[k]=true
        end
    end
    return keys
end
local function setRanks(cfg,s,class,keys)
    for i,field in ipairs(N.RankedBlessingFields) do
        if i<=3 or s=="party" then cfg[field][class]=keys[i] or "NONE" end
    end
end
local function cell(cfg,s,class,b,action)
    if not allowed(b,s) then return end
    if W.caster.mode=="stack" then
        local on=N.StackEnabled(b,class,cfg.stack)
        if action then N.StackSet(W.caster,b,class,not on,cfg.stack) end
        return on and "+" or "-"
    end
    local list=ranks(cfg,s,class)
    local rank
    for i,k in ipairs(list) do if k==b.key then rank=i end end
    if action then
        if rank then table.remove(list,rank) end
        if action=="first" then table.insert(list,1,b.key)
        elseif not rank then
            if #list>=6 then return "Full" end
            list[#list+1]=b.key
        end
        setRanks(cfg,s,class,list)
    end
    return rank and tostring(rank) or "-"
end
R.GridCell=cell
function R.GridBulk(s,op,draft)
    local caster=W.caster
    local dest=draft or W.db[s]
    local source=W.db[s=="party" and "others" or "party"]
    for _,class in ipairs(N.TargetClasses) do
        if caster.mode=="assign" then
            if op=="default" then
                for _,field in ipairs(N.RankedBlessingFields) do dest[field][class]=nil end
            else
                local keys={}
                if op=="copy" then
                    for _,key in ipairs(ranks(source,s=="party" and "others" or "party",class)) do
                        if allowed(caster.buffs[key],s) then keys[#keys+1]=key end
                    end
                elseif op=="all" then
                    for _,key in ipairs(caster.order) do
                        local b=caster.buffs[key]
                        if allowed(b,s) and N.IsKnown(b) and key~="OATH_OF_LIGHT" then keys[#keys+1]=key end
                    end
                end
                setRanks(dest,s,class,keys)
            end
        else
            for _,key in ipairs(caster.order) do
                local b=caster.buffs[key]
                if allowed(b,s) then
                    if op=="default" then
                        if dest.stack[key] then dest.stack[key][class]=nil end
                    else
                        local on=op=="copy" and allowed(b,s=="party" and "others" or "party") and N.StackEnabled(b,class,source.stack)
                        if op=="all" then
                            on=N.IsKnown(b) and (not b.exclusive or not N.IsKnown(caster.buffs[b.exclusive]) or b.index<caster.buffs[b.exclusive].index)
                        end
                        N.StackSet(caster,b,class,on or false,dest.stack)
                    end
                end
            end
        end
    end
    if not draft then R.RefreshHUD() end
end
function R.Preset(slot,save)
    local cfg=R.Config()
    if type(cfg.sets)~="table" then cfg.sets={} end
    local key=W.classToken..slot
    local snap=cfg.sets[key]
    if save then snap={} cfg.sets[key]=snap end
    if not snap then return "Save "..slot.." first." end
    for _,s in ipairs({"party","others"}) do
        if save then snap[s]={} end
        local fields=W.caster.mode=="stack" and {"stack"} or N.RankedBlessingFields
        for _,field in ipairs(fields) do
            if save then snap[s][field]=R.CopyInto({},W.db[s][field])
            elseif field=="stack" then
                for _,k in ipairs(W.caster.order) do W.db[s].stack[k]=snap[s].stack[k] and R.CopyInto({},snap[s].stack[k]) or nil end
            else R.CopyInto(W.db[s][field],snap[s][field]) end
        end
    end
    R.RefreshHUD()
    return slot..(save and " saved" or " loaded")
end
function R.ClassIcon(class)
    local c=CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    return c and ("|TInterface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES:16:16:0:0:256:256:%d:%d:%d:%d|t "):format(c[1]*256,c[2]*256,c[3]*256,c[4]*256) or ""
end
function R.SpellArt(b,size)
    local id=b and N.SpellIcon(b)
    return id and ("|T"..id..":"..size..":"..size.."|t") or ""
end
function R.OpenGrid(s)
    section=s=="others" and "others" or "party"
    R.OpenOptionsWindow("grid")
end
local function available() return W and W.caster and not W.caster.selfOnly end
R.SuitePage("grid","Assignment grid",1.1,733,function(f,text,button)
    local msg=""
    local ranked=W.caster.mode=="assign"
    local width=math.floor(422/#W.caster.order)
    for i,s in ipairs({"party","others"}) do
        button(18+(i-1)*192,54,185,function()
            return (s==section and "|cffffcc55> " or "")..(s=="party" and "Party / Raid" or "Others").."|r"
        end,function() section=s msg="" end)
    end
    button(402,54,184,function() return R.L(W.db[section].enabled and "Enabled" or "Disabled") end,function()
        W.db[section].enabled=not W.db[section].enabled R.RefreshHUD()
    end)
    text(18,96,572,ranked and "Click to add or remove. Right-click for first priority. Numbers show rank." or "Click a spell to toggle it. Mage magic buffs are mutually exclusive.")
    text(18,125,572,"Gold = assigned     Gray = off     Red = unlearned     × = unavailable")
    for i,class in ipairs(N.TargetClasses) do
        local row=class
        local title=text(18,163+(i-1)*36,148,R.ClassIcon(row)..(LOCALIZED_CLASS_NAMES_MALE[row] or row))
        local c=RAID_CLASS_COLORS[row]
        if c then title:SetTextColor(c.r,c.g,c.b) end
    end
    for j,key in ipairs(W.caster.order) do
        local b=W.caster.buffs[key]
        for i,class in ipairs(N.TargetClasses) do
            local row=class
            local function click(first)
                if InCombatLockdown() or not allowed(b,section) then return end
                R.Track()
                local v=cell(W.db[section],section,row,b,first and "first" or "toggle")
                msg=v=="Full" and "Remove a blessing first. Six ranks are available." or ""
                R.RefreshHUD()
                f.refresh()
            end
            local btn,lit
            btn=button(166+(j-1)*width,155+(i-1)*36,width-4,function()
                local mark=cell(W.db[section],section,row,b)
                local on=mark~=nil and mark~="-"
                if lit~=on and R.Theme.select then R.Theme.select(btn,on) lit=on end
                if not mark then return "|cff999999×|r" end
                local color=b.known==false and "ff6868" or mark=="-" and "aaaaaa" or "ffd16a"
                return R.SpellArt(b,18).." |cff"..color..mark.."|r"
            end,function() click(false) end)
            btn:RegisterForClicks("LeftButtonUp","RightButtonUp")
            btn:SetScript("OnClick",function(_,which) click(which=="RightButton") end)
            btn:HookScript("OnEnter",function(self)
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                local id=N.SpellId(b)
                if id then GameTooltip:SetSpellByID(id) else GameTooltip:SetText(b.name) end
                GameTooltip:AddLine(not allowed(b,section) and "Unavailable for this section" or N.IsKnown(b) and R.L("Learned") or "Unlearned • plan ahead")
                GameTooltip:Show()
            end)
            btn:HookScript("OnLeave",function() GameTooltip:Hide() end)
        end
    end
    for i,opt in ipairs({{"Select all","all"},{"Clear all","clear"},{"Restore defaults","default"},{"Copy","copy"}}) do
        button(18+143*(i-1),490,138,function()
            return opt[2]=="copy" and ("From "..(section=="party" and "Others" or "Party")) or R.L(opt[1])
        end,function() R.GridBulk(section,opt[2]) msg="Assignments updated" end)
    end
    for i,name in ipairs({"PvE","PvP"}) do
        button(18+(i-1)*286,532,138,"Save "..name,function() msg=R.Preset(name,true) end)
        button(161+(i-1)*286,532,138,"Load "..name,function() msg=R.Preset(name,false) end)
    end
    text(18,578,574,"Presets store both grids. Select all uses learned spells and skips Oath of Light. Copy replaces the current grid with compatible choices.")
    text(18,628,365,function() return msg end,"GameFontNormal")
    button(18,671,275,"Plan bulk edits",function() R.OpenOptionsWindow("batch") end)
    button(308,671,275,"Why skipped?",function() R.OpenOptionsWindow("why") end)
    button(411,619,175,R.L("Undo change"),function() msg=R.Undo() end)
end,available)
local function selected()
    if not W or not W.caster or InCombatLockdown() then return "" end
    local setup=N.SelfSetup(W.db)
    local icons,missing,seen={},0,{}
    local function add(b)
        if b and not seen[b] then
            seen[b]=true
            icons[#icons+1]=R.SpellArt(b,21)
            if not N.IsKnown(b) then missing=missing+1 end
        end
    end
    for _,cat in ipairs(W.caster.selfCategories) do add(N.Select.SelfBuff(W.caster,cat,setup,N.IsKnown)) end
    if not W.caster.selfOnly then
        for _,b in ipairs(N.Select.BuffsFor(W.caster,W.classToken,setup) or {}) do add(b) end
        add(W.caster.buffs[setup.choice.OATH_OF_LIGHT])
    end
    return "Self   "..(#icons>0 and table.concat(icons," ") or "No selection")..(missing>0 and "   |cffff8470"..missing.." unlearned|r" or "")
end
function R.Hero(f,text,button)
    local portrait=f:CreateTexture(nil,"ARTWORK")
    portrait:SetSize(48,48)
    portrait:SetPoint("TOPLEFT",18,-44)
    SetPortraitTexture(portrait,"player")
    text(76,46,515,function()
        if InCombatLockdown() then return "BAFO" end
        local name,class,level=UnitName("player"),UnitClass("player"),UnitLevel("player")
        if issecretvalue(name) or issecretvalue(class) or issecretvalue(level) then return "BAFO" end
        return (name or "Player").."   ·   "..(class or "").."   ·   "..(level or "")..
            (W and ("   ·   "..(N.ActiveSelfSpec()==2 and "Secondary" or "Primary").." specialization") or "")
    end,"GameFontNormal")
    text(76,69,515,selected)
    if available() then button(18,172,184,"Assignment grid",function() R.OpenGrid("party") end) end
    text(215,179,375,function()
        if not W then return "" end
        if not GetBindingKey(N.CLICK_ACTION) then return "|cffff826bBind a buff key below|r" end
        return R.Coverage and R.Coverage() or ""
    end)
    text(18,569,570,"Recently received","GameFontNormal")
    for i=1,3 do
        text(18,568+i*23,570,function()
            local item=R.history[i]
            return item and (item.clock.."   "..item.name.."   ·   "..item.spell) or i==1 and (R.Config().history and "No readable buffs yet" or "Enable recording in Buff history.") or ""
        end):SetWordWrap(false)
    end
end
