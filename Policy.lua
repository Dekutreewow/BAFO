local _,R=...
local N,W=R.WellMet,R.WellMet.WM
local cfg=R.Config
local function plain(v) if not issecretvalue(v) then return v end end
function R.Subgroup(c)
    if not IsInRaid() then return 1 end
    if not GetRaidRosterInfo then return nil end
    local i=tonumber(c.unit:match("^raid(%d+)$"))
    if c.tier==0 then i=plain(UnitInRaid("player")) end
    if type(i)=="number" then return plain(select(3,GetRaidRosterInfo(i))) end
end
local function resource()
    local limit=tonumber(cfg().minMana) or 0
    if limit<=0 then return end
    local max=plain(UnitPowerMax("player",0))
    local value=plain(UnitPower("player",0))
    if not max or not value then return "Mana unavailable" end
    if max>0 and value*100<max*limit then return "Mana below "..limit.."%" end
end
R.ManaWarning=resource
local function count(b)
    if C_Spell.GetSpellCastCount then return plain(C_Spell.GetSpellCastCount(b.id or b.name)) end
end
function R.ReagentBlocked(b)
    return cfg().reagents and b.greater and count(b)==0
end
function R.Supplied(unit,b)
    if not cfg().protect or unit=="player" or b.selfOnly or b.imbueIDs then return false end
    return N.AuraState(unit,b)=="other"
end
function R.SaveMana()
    if not cfg().economy or InCombatLockdown() then return false end
    local max=plain(UnitPowerMax("player",0))
    local mana=plain(UnitPower("player",0))
    return max and max>0 and mana and mana<max*.3
end
function R.Score(entry)
    local p=cfg()
    local c=entry.cand
    if R.DutyPriority then entry.duty=R.DutyPriority(entry) end
    if R.RebuffReason and not entry.refresh then entry.rebuff=R.RebuffReason(c) end
    local priorities=p.spellOrder
    entry.spellPriority=type(priorities)=="table" and priorities[entry.buff.key] or "Normal"
    local role=p.roles and UnitGroupRolesAssigned and plain(UnitGroupRolesAssigned(c.unit))
    entry.role=role=="TANK" or role=="HEALER"
    local order=p.priority
    if type(order)=="string" and order~="Default" then
        local k=entry.favorite and "F" or ({"S","P","O"})[c.tier+1]
        entry.priority=order:find(k,1,true) or 5
    end
end
-- Only replace a single-target choice when the client confirms that a learned
-- group spell is usable and its reagent count is positive.
local groupKeys={INTELLECT=true,MARK=true,FORTITUDE=true,SPIRIT=true,SHADOW_PROT=true}
local function upgrade(best,eligible)
    local b,c=best.buff,best.cand
    if c.tier==2 or not groupKeys[b.key] or not b.alt or best.refresh then return end
    local group=R.Subgroup(c)
    if not group then return end
    local hits=0
    for _,v in ipairs(eligible) do
        if v.buff==b and not v.refresh and v.cand.tier<2 and R.Subgroup(v.cand)==group then hits=hits+1 end
    end
    if hits<3 then return end
    local info=C_Spell.GetSpellInfo(b.alt[1])
    if not info or not info.spellID or not plain(C_SpellBook.IsSpellKnown(info.spellID)) then return end
    local spell={name=info.name,id=info.spellID,spellID=info.spellID,key=b.key,icon=info.iconID,groupCast=true}
    if N.Select.IsBlocked(c.key,spell.name,GetTime()) then return end
    if (count(spell) or 0)<1 or not plain(C_Spell.IsSpellUsable(info.spellID)) then return end
    if c.tier==1 and not N.InRange(spell,c.unit) then return end
    if (N.CooldownLeft(spell) or 0)>.4 then return end
    local out={}
    for k,v in pairs(best) do out[k]=v end
    out.buff=spell
    return out
end
R.UpgradeSpell=upgrade
function R.Plan(best,eligible,skipped)
    if not best then return end
    local reason=resource()
    if reason then return nil,reason end
    if cfg().groupSpell then best=upgrade(best,eligible) or best end
    return best
end
function R.Coverage()
    if not W or not W.caster or InCombatLockdown() or not N.AurasReadable() then return "Coverage unavailable" end
    if not IsInGroup() or not W.db.party.enabled or W.caster.selfOnly then return "Group coverage   ·   —" end
    local model=W.db.strip.enabled and W.stripModel or N.StripModel()
    for _,m in ipairs(model or {}) do
        if m.key=="group" and m.state~="unknown" then
            local total=m.total or 0
            if total>0 then return ("Group coverage   %d / %d   ·   %d%%"):format(m.covered,total,100*m.covered/total) end
        end
    end
    return "Coverage unavailable"
end
local orders={"Default"}
local function permutations(rest,s)
    if rest=="" then orders[#orders+1]=s return end
    for i=1,#rest do permutations(rest:sub(1,i-1)..rest:sub(i+1),s..rest:sub(i,i)) end
end
permutations("SPOF","")
R.SuitePage("strategy","Buff strategy",2.2,480,function(f,text,b,cycle)
    local function option(i,title,key,values,default)
        cycle(18+i%2*290,60+math.floor(i/2)*42,280,title,cfg,key,values or {false,true},default or false,R.RefreshHUD)
    end
    option(0,"Minimum mana (%)","minMana",{0,5,10,15,20,25,30,40,50,60,70,80,90},0)
    option(1,"Tanks and healers first","roles")
    option(2,"Protect other casters","protect")
    option(3,"Check greater reagents","reagents")
    option(4,"Prefer group spells","groupSpell")
    option(5,"Priority","priority",orders,"Default")
    text(18,207,566,"S = Self     P = Party / Raid     O = Others     F = Favorites","GameFontNormal")
    text(18,241,566,"A preferred target comes first. Missing buffs precede renewals, then spell priorities and recent buffers break ties. Roles depend on the group’s assigned roles.")
    text(18,317,566,"Protect other casters skips refreshes of their buffs. Greater blessings with zero reported casts are skipped when reagent checks are on.")
    text(18,388,566,"Group versions require three missing assignments in one subgroup, a learned spell, a positive cast count and a usable target. They can affect additional group members.")
end,function() return W~=nil end)
