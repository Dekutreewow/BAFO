-- BAFO: isolate original module namespace; original source follows.
local BAFOAddon, BAFORoot = ...
(function(...)
-- New buff, who dis? v1.0 -- World of Warcraft: Forever 1.60.x
local PREFIX='|cff55dd88BAFO|r: '
local function say(s) print(PREFIX..s) end
local debugMode=false
local stats={tooltip=0,matched=0,shown=0,captured=0,missing=0}
local cache={} -- [auraInstanceID]={spellID=number, name=string, class=string|nil}
local lastSpell
local filters={'HELPFUL','HARMFUL'}
local active={}
local empty={}
local function safe(v)
  if type(issecretvalue)=='function' then
    local ok,secret=pcall(issecretvalue,v)
    if not ok or secret then return false end
  end
  if type(v)=='table' and type(issecrettable)=='function' and issecrettable(v) then return false end
  return true
end
-- Keep protected indexing without allocating a closure on every field read.
local function readField(t,k) return t[k] end
local function field(t,k)
  if not safe(t) or t==nil then return nil end
  local ok,v=pcall(readField,t,k)
  if ok and safe(v) then return v end
end
local function dbg(s) if debugMode then say(s) end end
local function getByIndex(i,filter)
  if not C_UnitAuras or type(C_UnitAuras.GetAuraDataByIndex)~='function' then return nil end
  local ok,a=pcall(C_UnitAuras.GetAuraDataByIndex,'player',i,filter)
  if ok and safe(a) then return a, true end
  return nil, false
end
local function caster(a)
  local token=field(a,'sourceUnit')
  if type(token)~='string' or token=='' then return nil end
  if type(UnitExists)=='function' then
    local ok,exists=pcall(UnitExists,token)
    if not ok or not safe(exists) or not exists then return nil end
  end
  local ok,name,realm=pcall(UnitName,token)
  if not ok or not safe(name) or type(name)~='string' or name=='' then return nil end
  if safe(realm) and type(realm)=='string' and realm~='' then name=name..'-'..realm end
  local class
  if type(UnitClass)=='function' then
    local success,_,c=pcall(UnitClass,token)
    if success and safe(c) and type(c)=='string' then class=c end
  end
  return name,class,token
end
local function capture(a,instance,spell)
  if type(instance)~='number' or type(spell)~='number' then return nil end
  local name,class,token=caster(a)
  if name then
    local old=cache[instance]
    if old and old.spellID==spell and old.name==name and old.class==class then return old end
    if not old or old.spellID~=spell or old.name~=name then
      stats.captured=stats.captured+1
      if debugMode then dbg('Captured '..name..' for spell '..spell..' via '..token) end
    end
    cache[instance]={spellID=spell,name=name,class=class}
    return cache[instance]
  end
  local old=cache[instance]
  if old and old.spellID==spell then return old end
  cache[instance]=nil
end
local function scan()
  -- Secret aura updates cannot prove that a previously observed aura expired.
  if InCombatLockdown() or (C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()) then return 'Scan deferred until aura access returns.' end
  stats.scans=(stats.scans or 0)+1
  local complete=true
  for id in pairs(active) do active[id]=nil end
  for _,filter in ipairs(filters) do
    for i=1,255 do
      local a,readable=getByIndex(i,filter)
      if not readable then complete=false; break end
      if not a then break end
      if i==255 then complete=false end
      local instance=field(a,'auraInstanceID')
      local spell=field(a,'spellId')
      if type(instance)=='number' and type(spell)=='number' then
        active[instance]=spell
        capture(a,instance,spell)
      else complete=false end
    end
  end
  if complete then
    for instance,entry in pairs(cache) do
      if active[instance]~=entry.spellID then cache[instance]=nil end
    end
  end
  return complete and 'Scanned active buffs and debuffs.' or 'Partial scan. Some auras were unavailable.'
end
-- Only consume plain, complete delta data; otherwise retain the original full scan.
local function list(info,key)
  local value=info[key]
  if not safe(value) or (value~=nil and type(value)~='table') then error('unreadable aura delta') end
  return value
end
local function processDelta(info)
    local removed,added,updated=list(info,'removedAuraInstanceIDs'),list(info,'addedAuras'),list(info,'updatedAuraInstanceIDs')
    if not removed and not added and not updated then error('missing aura delta') end
    for _,id in ipairs(removed or empty) do
      if not safe(id) or type(id)~='number' then error('unreadable aura ID') end
      cache[id]=nil
    end
    for _,a in ipairs(added or empty) do
      local id,spell=field(a,'auraInstanceID'),field(a,'spellId')
      if type(id)~='number' or type(spell)~='number' then error('unreadable aura') end
      cache[id]=nil
      capture(a,id,spell)
    end
    for _,id in ipairs(updated or empty) do
      if not safe(id) or type(id)~='number' then error('unreadable aura ID') end
      if not C_UnitAuras or type(C_UnitAuras.GetAuraDataByAuraInstanceID)~='function' then error('missing aura API') end
      local a=C_UnitAuras.GetAuraDataByAuraInstanceID('player',id)
      local spell=field(a,'spellId')
      if field(a,'auraInstanceID')~=id or type(spell)~='number' then error('unreadable updated aura') end
      capture(a,id,spell)
    end
end
local function applyDelta(info)
  if not safe(info) or type(info)~='table' or field(info,'isFullUpdate')~=false then return false end
  local ok=pcall(processDelta,info)
  if ok then stats.deltas=(stats.deltas or 0)+1 end
  return ok
end
local function show(tip,person,aura)
  local c=RAID_CLASS_COLORS and person.class and RAID_CLASS_COLORS[person.class]
  tip:AddLine(BAFORoot.CasterLabel(person),c and c.r or .35,c and c.g or .95,c and c.b or .45)
  if BAFORoot.Details then BAFORoot.Details(tip,person,field(aura,"duration"),field(aura,"expirationTime"),field(aura,"sourceUnit")) end
  stats.shown=stats.shown+1
end
-- BAFO: use the tooltip's actual aura context, including ElvUI-owned tooltips.
local displayed=setmetatable({}, {__mode='k'})
local hooked=setmetatable({}, {__mode='k'})
local originalShow=show
stats.setterHooks=0; stats.elvHooks=0; stats.elvCalls=0
local directSetters={}
show=function(tip,person,aura)
  local forbidden=field(tip,'IsForbidden')
  if type(forbidden)=='function' then
    local ok,value=pcall(forbidden,tip)
    if not ok or not safe(value) or value then return end
  end
  if not hooked[tip] and type(field(tip,'HookScript'))=='function' then
    local ok=pcall(tip.HookScript,tip,'OnTooltipCleared',function() displayed[tip]=nil end)
    hooked[tip]=ok or nil
  end
  if hooked[tip] and displayed[tip]==person then return end
  originalShow(tip,person,aura)
  if hooked[tip] then displayed[tip]=person end
  return true
end
local function resolveAura(name,unit,id,filter)
  local auraGetter=name=='GetUnitAura' or name=='GetUnitBuff' or name=='GetUnitDebuff'
    or name=='GetUnitAuraByAuraInstanceID' or name=='GetUnitBuffByAuraInstanceID'
    or name=='GetUnitDebuffByAuraInstanceID'
  if not auraGetter then return nil end
  if not safe(unit) then return nil end
  if type(unit)~='string' then return nil end
  local isPlayer=unit=='player'
  if not isPlayer and type(UnitIsUnit)=='function' then
    local success,value=pcall(UnitIsUnit,unit,'player')
    isPlayer=success and safe(value) and value==true
  end
  -- Never use a player's cached caster for a tooltip about somebody else.
  if not isPlayer then return nil end
  if not safe(id) then return nil end
  if type(id)~='number' then return nil end
  if name:find('ByAuraInstanceID',1,true) then
    if C_UnitAuras and type(C_UnitAuras.GetAuraDataByAuraInstanceID)=='function' then
      local success,a=pcall(C_UnitAuras.GetAuraDataByAuraInstanceID,'player',id)
      if success and field(a,'auraInstanceID')==id then return a end
      -- A missing or restricted instance is not a reason to enumerate other auras.
      return nil
    end
    for _,filter in ipairs(filters) do
      for i=1,255 do
        local a=getByIndex(i,filter)
        if not a then break end
        if field(a,'auraInstanceID')==id then return a end
      end
    end
    return nil
  end
  if not safe(filter) then return nil end
  if filter~=nil and type(filter)~='string' then return nil end
  local kind=name=='GetUnitBuff' and 'HELPFUL' or name=='GetUnitDebuff' and 'HARMFUL'
  if kind then
    if not filter or filter=='' then filter=kind
    elseif not filter:find(kind,1,true) then filter=kind..'|'..filter end
  end
  return getByIndex(id,filter)
end
local function tooltipAura(tip)
  local getter=field(tip,'GetProcessingTooltipInfo')
  if type(getter)~='function' then return nil end
  local ok,info=pcall(getter,tip)
  if not ok then return nil end
  local name=field(info,'getterName')
  local args=field(info,'getterArgs')
  if type(name)~='string' or type(args)~='table' then return nil end
  return resolveAura(name,field(args,1),field(args,2),field(args,3))
end
-- ElvUI 16 calls these setters directly for its aura bar and unit-frame icons.
-- Observe them without replacing Blizzard or ElvUI methods.
if type(hooksecurefunc)=='function' and GameTooltip then
  local setters={
    SetUnitAura='GetUnitAura',SetUnitBuff='GetUnitBuff',SetUnitDebuff='GetUnitDebuff',
    SetUnitAuraByAuraInstanceID='GetUnitAuraByAuraInstanceID',
    SetUnitBuffByAuraInstanceID='GetUnitBuffByAuraInstanceID',
    SetUnitDebuffByAuraInstanceID='GetUnitDebuffByAuraInstanceID',
  }
  for method,getterName in pairs(setters) do
    if type(field(GameTooltip,method))=='function' then
      local getter=getterName
      local callback=function(tip,unit,id,filter)
        stats.tooltip=stats.tooltip+1
        local aura=resolveAura(getter,unit,id,filter)
        if not aura then return end
        local spell=field(aura,'spellId')
        if type(spell)=='number' then lastSpell=spell end
        stats.matched=stats.matched+1
        local person=capture(aura,field(aura,'auraInstanceID'),spell)
        if person then
          if show(tip,person,aura) and type(field(tip,'Show'))=='function' then pcall(tip.Show,tip) end
        else
          stats.missing=stats.missing+1
          dbg('Direct aura tooltip: caster not available (not cached).')
        end
      end
      hooksecurefunc(GameTooltip,method,callback)
      directSetters[method]=callback
      stats.setterHooks=stats.setterHooks+1
    end
  end
end
-- Observe ElvUI's own methods as well: these have explicit unit/aura arguments
-- and do not depend on its lower-level tooltip dispatch implementation.
local elvInstalled=setmetatable({}, {__mode='k'})
local function installElvHooks()
  if type(hooksecurefunc)~='function' then return end
  local engine=type(ElvUI)=='table' and ElvUI[1]
  if type(engine)~='table' or type(engine.GetModule)~='function' then return end
  local function attach(object,method,callback)
    if type(object)~='table' or type(object[method])~='function' then return end
    elvInstalled[object]=elvInstalled[object] or {}
    if elvInstalled[object][method] then return end
    local ok=pcall(hooksecurefunc,object,method,callback)
    if ok then elvInstalled[object][method]=true; stats.elvHooks=stats.elvHooks+1 end
  end
  local function module(name)
    local ok,value=pcall(engine.GetModule,engine,name,true)
    if ok then return value end
  end
  local function indexed(tip,unit,index,filter)
    stats.elvCalls=stats.elvCalls+1
    if directSetters.SetUnitAura then directSetters.SetUnitAura(tip,unit,index,filter) end
  end
  local function instance(tip,unit,id,filter)
    stats.elvCalls=stats.elvCalls+1
    local fn=directSetters.SetUnitAuraByAuraInstanceID or directSetters.SetUnitBuffByAuraInstanceID
    if fn then fn(tip,unit,id,filter) end
  end
  attach(module('Auras'),'SetTooltip',function(_,button)
    local header=field(button,'header')
    if not header or type(field(header,'GetAttribute'))~='function'
      or type(field(button,'GetAttribute'))~='function' then return end
    local ok,index=pcall(button.GetAttribute,button,'index')
    if not ok or not safe(index) or not index then return end
    local success,unit=pcall(header.GetAttribute,header,'unit')
    if success then
      local auraID=field(button,'auraInstanceID')
      if type(auraID)=='number' then instance(GameTooltip,unit,auraID,field(button,'filter'))
      else indexed(GameTooltip,unit,index,field(button,'filter')) end
    end
  end)
  attach(module('Tooltip'),'SetUnitAura',function(_,tip,unit,index,filter) indexed(tip,unit,index,filter) end)
  attach(module('Tooltip'),'SetUnitAuraByAuraInstanceID',function(_,tip,unit,id) instance(tip,unit,id) end)
  attach(engine.oUF,'SetTooltipByAuraInstanceID',function(_,tip,unit,id,filter) instance(tip,unit,id,filter) end)
end
installElvHooks()
local bridgeFrame=CreateFrame('Frame')
bridgeFrame:RegisterEvent('PLAYER_LOGIN')
bridgeFrame:RegisterEvent('PLAYER_ENTERING_WORLD')
bridgeFrame:SetScript('OnEvent',installElvHooks)
if TooltipDataProcessor and type(TooltipDataProcessor.AddTooltipPostCall)=='function' and Enum and Enum.TooltipDataType and Enum.TooltipDataType.UnitAura then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.UnitAura,function(tip,data)
    if not safe(data) then return end
    stats.tooltip=stats.tooltip+1
    local aura=tooltipAura(tip)
    if not aura then return end
    local spell=field(aura,'spellId')
    if type(spell)=='number' then lastSpell=spell end
    stats.matched=stats.matched+1
    local person=capture(aura,field(aura,'auraInstanceID'),spell)
    if person then show(tip,person,aura) else
      stats.missing=stats.missing+1
      if debugMode then dbg('Spell '..tostring(spell)..': caster not available (not cached)') end
    end
  end)
end

local f=CreateFrame('Frame')
local registered=f.RegisterUnitEvent and pcall(f.RegisterUnitEvent,f,'UNIT_AURA','player')
if not registered then f:RegisterEvent('UNIT_AURA') end
f:RegisterEvent('PLAYER_ENTERING_WORLD')
f:RegisterEvent('PLAYER_REGEN_ENABLED')
f:SetScript('OnEvent',function(_,event,unit,updateInfo)
  if event=='PLAYER_ENTERING_WORLD' then cache={} scan()
  elseif event=='PLAYER_REGEN_ENABLED' then scan()
  elseif unit=='player' then
    if InCombatLockdown() or (C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()) then return end
    if not applyDelta(updateInfo) then scan() end
  end
end)
SLASH_NEWBUFFWHODIS1='/nbwd'
SLASH_NEWBUFFWHODIS2='/newbuffwhodis'
SlashCmdList.NEWBUFFWHODIS=function(input)
  input=(input or ''):lower():match('^%s*(.-)%s*$')
  if input=='debug' then debugMode=not debugMode; say('Debug '..(debugMode and 'ON' or 'OFF'))
  elseif input=='status' then
    local count=0; for _ in pairs(cache) do count=count+1 end
    say('BAFO '..BAFORoot.version..' | tooltip='..stats.tooltip..' matched='..stats.matched..' shown='..stats.shown..' captured='..stats.captured..' cached='..count..' missing='..stats.missing); say('hooks: setters='..stats.setterHooks..' ElvUI='..stats.elvHooks..' ElvUI calls='..stats.elvCalls); say('Aura full scans='..(stats.scans or 0)..' incremental updates='..(stats.deltas or 0))
  elseif input=='scan' then say(scan())
  elseif input=='last' then say('Last tooltip spell ID: '..tostring(lastSpell))
  else say('Commands: /nbwd status, /nbwd debug, /nbwd scan, /nbwd last') end
end
-- Quiet startup: use /nbwd status to confirm the addon is running.

end)(BAFOAddon, BAFORoot.NewBuffWhoDis)
