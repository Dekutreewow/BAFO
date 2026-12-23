-- BAFO: isolate original module namespace; original source follows.
local BAFOAddon, BAFORoot = ...
(function(...)
--[[ WellMet — choosing who to buff next. PURE LOGIC: no WoW API calls.

Everything the client knows comes in through `ctx.probe` (see Core/Spells.lua),
so this file is unit-tested headless (tests/run.lua).

Order of eligible targets:
  1. tier   (you, then group, then everyone else; with "group first" off, group
            and strangers are equal)
  2. distance, nearest first (unknown distance last)
  3. arrival order (when we first saw them), then key — deterministic
A "just tried" memory (per target + spell) makes the next press move on to a
different person even before the new aura shows up.
]]

local ADDON, ns = ...
if not ns.supported then return end      -- this class has no buffs: WellMet does nothing

local Select = {}
ns.Select = Select

local stronger = {}
local memory = {}      -- "key|spell" -> time until which that target is skipped
local failedAt = {}
local nextSweep = 0

local function sweep(now)
	if now < nextSweep then return end
	nextSweep = now + 30
	for k, expiry in pairs(memory) do
		if now >= expiry then memory[k],stronger[k] = nil,nil end
	end
	for k, record in pairs(failedAt) do
		if now > record.expires then failedAt[k] = nil end
	end
end

local function memKey(key, spell) return key .. "|" .. spell end

function Select.Mark(key, spell, seconds, now, kind)
	now = now or GetTime()
	sweep(now)
	local k = memKey(key, spell)
	stronger[k] = kind=="stronger" or nil
	memory[k] = seconds > 0 and now + seconds or nil
end

-- Returns true, secondsLeft when `key` was tried recently with `spell`.
function Select.IsBlocked(key, spell, now)
	local k = memKey(key, spell)
	local untilTime = memory[k]
	if not untilTime then return false end
	if now >= untilTime then memory[k],stronger[k] = nil,nil; return false end
	return true, untilTime - now, stronger[k]
end

-- A short failure (line of sight, out of range) gets one free retry: the first one only releases the person so the next
-- press can try them again; the second within `window` seconds returns true, meaning skip them now.
function Select.RetryUsed(key, spell, now, window)
	sweep(now)
	local k = memKey(key, spell)
	local first = failedAt[k]
	if first and now - first.time <= window then failedAt[k] = nil; return true end
	failedAt[k] = { time = now, expires = now + window }
	return false
end

function Select.Succeeded(key, spell)
	failedAt[memKey(key, spell)] = nil
end

function Select.Reset()
	nextSweep = 0
	for k in pairs(memory) do memory[k],stronger[k] = nil,nil end
	for k in pairs(failedAt) do failedAt[k] = nil end
end

function Select.MemorySnapshot(now)
	local out = {}
	for k, untilTime in pairs(memory) do
		if untilTime > now then out[#out + 1] = string.format("%s (%.0fs)", (k:gsub("|", " / ")), untilTime - now) end
	end
	table.sort(out)
	return out
end

-- Which buffs does this target get? Returns a list of buffs, or nil + reason.
--   assign mode (Paladin): exactly one, chosen per target class.
--   stack mode  (Mage):    every buff switched on for the target class.
function Select.BuffsFor(caster, class, cfg)
	if not class then return nil, "class not readable, so no buff is chosen" end
	if caster.mode == "stack" then
		local list = {}
		for _, key in ipairs(caster.order) do
			local buff = caster.buffs[key]
			if ns.StackEnabled(buff, class, cfg.stack) then list[#list + 1] = buff end
		end
		if #list == 0 then return nil, "no buffs are switched on for this class" end
		return list
	end
	local key = ns.AssignedKey(cfg, class)
	if key == nil or key == "NONE" then return nil, "assignment: skip this class" end
	local buff = caster.buffs[key]
	if buff and buff.independent then return nil, "Buff is handled independently" end
	if not buff then return nil, "no buff '" .. ns.SafeStr(key) .. "' for this caster" end
	return { buff }
end

-- The caster's own buff for one category (an aura, an armor), or nil (+ a reason when it can't be chosen).
--   choice "NONE": nothing. "AUTO": the first spell in category.auto that is learned.
function Select.SelfBuff(caster, cat, cfg, isKnown)
	local choice = (cfg.choice and cfg.choice[cat.key]) or cat.default
	if choice == nil or choice == "NONE" then return nil end
	if choice == "AUTO" then
		for _, key in ipairs(cat.auto or {}) do
			if isKnown(caster.buffs[key]) then return caster.buffs[key] end
		end
		return nil, "none of the " .. cat.title:lower() .. " spells is learned"
	end
	return caster.buffs[choice]
end

-- You, then your group, then everyone else; nearest first within each.
local function before(a, b)
    if a.preferred~=b.preferred then return a.preferred end
    if (a.refresh~=nil)~=(b.refresh~=nil) then return b.refresh~=nil end
	-- Someone missing a buff comes before someone whose buff is running out.
    if a.spellPriority~=b.spellPriority then
        local function weight(x) return x=="High" and 1 or x=="Low" and 3 or 2 end
        local left,right=weight(a.spellPriority),weight(b.spellPriority)
        if left~=right then return left<right end
    end
	if (a.back ~= nil) ~= (b.back ~= nil) then return a.back ~= nil end      -- whoever just buffed you is first of all
	if (a.rebuff~=nil)~=(b.rebuff~=nil) then return a.rebuff~=nil end
    if a.duty~=b.duty then return a.duty end
    if a.priority and b.priority and a.priority~=b.priority then return a.priority<b.priority end
    if a.role~=b.role then return a.role end
    if a.favorite~=b.favorite then return a.favorite end
	local ra, rb = a.refresh, b.refresh
	if ra and rb and ra ~= rb then return ra < rb end
	local ta, tb = a.cand.tier, b.cand.tier
	if ta ~= tb then return ta < tb end
	if a.dist ~= b.dist then return a.dist < b.dist end
	if a.cand.order ~= b.cand.order then return a.cand.order < b.cand.order end
	if a.cand.key ~= b.cand.key then return a.cand.key < b.cand.key end
	return (a.buff.index or 0) < (b.buff.index or 0)       -- same person: the caster's buff order
end

-- ctx = { now, settings, caster, probe, requests, back }   (back: guid -> record of who buffed you in the last 10 s, or nil)   (requests: guid -> { buff } from chat, or nil when that feature is off)
-- cands: list of { unit, tier, key, name, class, order, ... }
-- Returns: best (or nil), skipped = { { cand, reason, buff }, ... }, eligible (sorted unless ctx.unsorted is set for display counts).
-- An entry is one (person, buff) pair: a stack-mode caster can have several per person.
function Select.Pick(cands, ctx)
	local now, settings, probe = ctx.now, ctx.settings, ctx.probe
	sweep(now)
	local eligible, skipped, knownMemo = {}, {}, {}

	local function recordSkip(cand, reason, buff)
		if ctx.onSkip then ctx.onSkip(cand,reason,buff) end
		if not ctx.omitSkipped then
			skipped[#skipped + 1] = { cand = cand, reason = reason, buff = buff }
		end
	end

	local function known(buff)
		local v = knownMemo[buff]
		if v == nil then v = probe.known(buff) and true or false; knownMemo[buff] = v end
		return v
	end

	-- Did this person just buff you? (ctx.back: guid -> record, the last 10 seconds)
	local function backOf(cand)
		return (ctx.back and cand.guid and ctx.back[cand.guid]) or nil
	end

	-- Is this buff on them but nearly gone? Returns the share of its time that is left (e.g. 0.12) when that is at or below
	-- the "refresh" setting, else nil. A Paladin refreshes only his OWN blessing on you and your group (a recast would replace
	-- another Paladin's); on strangers (Others) he refreshes anyone's.
	local conserve
    local function refreshFraction(cand, buff)
		if BAFORoot.Supplied and BAFORoot.Supplied(cand.unit,buff) then return nil end
        if buff.noRefresh then return nil end
		local r = settings.refresh
		if not (r and r.enabled and probe.remaining) then return nil end
		if ctx.caster.mode == "assign" and cand.tier ~= 2 and probe.state and probe.state(cand.unit, buff) ~= "mine" then return nil end
		local share = probe.remaining(cand.unit, buff)
		local threshold=BAFORoot.Threshold and BAFORoot.Threshold(buff,r.percent or 20) or r.percent or 20
        if share and share <= threshold / 100 then
            if conserve==nil then conserve=BAFORoot.SaveMana and BAFORoot.SaveMana() or false end
            if not conserve then return share end
        end
		return nil
	end

	-- Why this (person, buff) pair can't be cast right now, or nil (+ the distance when it can; + the share of time left
	-- when it is a refresh of a buff that is running out).
	local function whyNot(cand, buff, cfg, skipAura)
		if buff.partyOnly and cand.tier == 2 then return buff.name .. " only works on party and raid members" end
		if BAFORoot.ReagentBlocked and BAFORoot.ReagentBlocked(buff) then return "no reagents" end
        if not known(buff) then return buff.name .. " is not learned" end
		local blocked, left, superior = Select.IsBlocked(cand.key, buff.name, now)
		if blocked then return string.format(superior and "stronger buff (%.0fs retry)" or "tried recently (%.0fs left)", left) end
		if cand.tier ~= 0 then
			local r = probe.inRange(buff, cand.unit)
			if r ~= true then return (r == false) and "out of cast range" or "range unknown" end
		end
		local radius = cfg.radius or 0
		local dist
		if not ctx.stripCounts or radius > 0 then dist = probe.distance(cand) end
		if radius > 0 and (not dist or dist > radius) then
			return "outside the " .. radius .. " yd radius"
		end
		if skipAura then return nil, dist end
		local lacks = probe.lacks(cand.unit, buff)
		if lacks == false then
			local share = refreshFraction(cand, buff)
			if share then return nil, dist, share end
			return "already has " .. buff.name
		end
		if lacks == nil then return "aura info unavailable right now" end
		return nil, dist
	end

	-- The detailed reminder collects every actionable spell, then counts unique people.
	local function countHit(cand,buff,share)
		if ctx.onHit then ctx.onHit(cand,buff,share) return false end
		local key = cand.tier == 0 and "self" or "group"
		ctx.stripCounts[key] = ctx.stripCounts[key] + 1
		return true
	end

	local function add(cand, buff, cfg)
		local reason, dist, share = whyNot(cand, buff, cfg)
		if reason then
			recordSkip(cand, reason, buff)
		elseif ctx.stripCounts then
			return countHit(cand,buff,share)
		else
			eligible[#eligible + 1] = { cand = cand, buff = buff, dist = dist or math.huge, refresh = share, back = backOf(cand),
				note = share and string.format("refresh: %d%% of its time left", math.floor(share * 100 + 0.5)) or nil }
		end
	end

	-- Keep or refresh our own selected blessing before considering a missing one.
	local function considerChoices(cand, choices, cfg)
		local states = {}
		for i, buff in ipairs(choices) do
			states[i] = probe.state(cand.unit, buff)
			if states[i] == nil then return recordSkip(cand, "aura info unavailable right now", buff) end
		end
		local chosen, note, share
		for i, buff in ipairs(choices) do
			if states[i] == "mine" then
				share = refreshFraction(cand, buff)
				if not share then return recordSkip(cand, "already has your " .. buff.name, buff) end
				chosen = buff
				break
			end
		end
		if not chosen then
			for i, buff in ipairs(choices) do
				if states[i] == "absent" and known(buff) and not (BAFORoot.ReagentBlocked and BAFORoot.ReagentBlocked(buff)) then
					chosen = buff
					if i > 1 then note = "earlier blessing choice(s) already supplied, so " .. buff.name .. " instead" end
					break
				end
			end
		end
		if not chosen then
			for i,buff in ipairs(choices) do
                if states[i]=="absent" and known(buff) and BAFORoot.ReagentBlocked and BAFORoot.ReagentBlocked(buff) then return recordSkip(cand,"no reagents",buff) end
                if states[i]=="absent" then return recordSkip(cand, buff.name.." is not learned", buff) end
            end
            return recordSkip(cand, "no learned blessing choice is missing", choices[1])
		end
		local reason, dist = whyNot(cand, chosen, cfg, true)
		if reason then return recordSkip(cand, reason, chosen) end
		if ctx.stripCounts then return countHit(cand,chosen,share) end
		if share then note = string.format("refresh: %d%% of its time left", math.floor(share * 100 + 0.5)) end
		eligible[#eligible + 1] = { cand = cand, buff = chosen, dist = dist or math.huge, note = note, refresh = share, back = backOf(cand) }
	end

	local selfSetup = ns.SelfSetup(settings)
	local selfOath = ctx.caster.buffs.OATH_OF_LIGHT
	local maintainSelfOath = selfOath and not ctx.oathFocus and settings.self.enabled
		and selfSetup.choice.OATH_OF_LIGHT == selfOath.key and known(selfOath)

	local reserveOath = ctx.oathFocus or maintainSelfOath

	local function consider(cand)
		if ctx.caster.selfOnly and cand.tier ~= 0 then return end
		if ns.PvPBlocked(cand.unit, settings) then
			recordSkip(cand, "PvP flagged or PvP status unreadable")
			return
		end
		local section = settings[ns.SECTION_OF_TIER[cand.tier]]
		if not section.enabled then
			recordSkip(cand, "the " .. ({ [0] = "Self", [1] = "Party / Raid", [2] = "Others" })[cand.tier] .. " section is switched off")
			return
		end
		local cfg = cand.tier == 0 and selfSetup or section
		if cand.tier == 0 then
			-- your own buffs first (armor, aura, ...); they sort ahead of everything else
			for _, cat in ipairs(ctx.caster.selfCategories) do
				local buff, why = Select.SelfBuff(ctx.caster, cat, cfg, known)
				if buff then
					if add(cand, buff, cfg) then return end
				elseif why then
					recordSkip(cand, why)
				end
			end
		end
		if ctx.caster.selfOnly then return end
		if cand.tier == 0 and maintainSelfOath and add(cand, selfOath, cfg) then return end

		-- A chat request overrides the class default.
		local req = ctx.requests and cand.tier ~= 0 and cand.guid and ctx.requests[cand.guid]
		local manual=BAFORoot.Override and BAFORoot.Override(cand)
        if manual=="NONE" then return recordSkip(cand,"excluded for this group") end
        if manual and (not req or req.buff~="NONE") then req={buff=manual} end
        if reserveOath and req and req.buff == selfOath.key then req = nil end
		if req and req.buff == "NONE" then
			recordSkip(cand, "asked for no buff (!none)")
			return
		end
		if ctx.oathFocus and cand.tier == 1 and cand.guid and cand.guid == ctx.oathFocusGUID then
			if add(cand, selfOath, cfg) then return end
		end
		-- Independent blessings are checked even when assignments are skipped or supplied.
		for _, key in ipairs(ctx.caster.order) do
			local buff = ctx.caster.buffs[key]
			if buff.independent and add(cand, buff, cfg) then return end
		end
		if req then
			local want = ctx.caster.buffs[req.buff]
			if want and not want.selfOnly and not (cand.tier == 2 and want.greater) then
				if want.independent then return end -- already checked above
				return add(cand, want, cfg)
			end
		end
		if ctx.caster.mode == "assign" and cand.class then
			local choices, seen = {}, {}
			local maxRank = cand.tier == 1 and #ns.RankedBlessingFields or 3
			for rank = 1, maxRank do
				local field = ns.RankedBlessingFields[rank]
				local buff = ctx.caster.buffs[ns.AssignValue(cfg, field, cand.class)]
				if buff and not (buff.selfOnly or buff.independent or seen[buff] or (cand.tier == 2 and (buff.partyOnly or buff.greater)) or (reserveOath and buff == selfOath)) then
					choices[#choices + 1] = buff
					seen[buff] = true
				end
			end
			if #choices > 0 then return considerChoices(cand, choices, cfg) end
			recordSkip(cand, "no blessings assigned to this class")
			return
		end
		local buffs, why = Select.BuffsFor(ctx.caster, cand.class, cfg)
		if not buffs then
			recordSkip(cand, why)
			return
		end
		for _, buff in ipairs(buffs) do if add(cand, buff, cfg) then return end end
	end

	for _, cand in ipairs(cands) do consider(cand) end

	if not ctx.unsorted then
        for _,entry in ipairs(eligible) do
            entry.favorite=BAFORoot.IsFavorite and BAFORoot.IsFavorite(entry.cand.guid) or false
            if BAFORoot.Preferred then entry.preferred=BAFORoot.Preferred(entry.cand) end
            if BAFORoot.Score then BAFORoot.Score(entry) end
        end
        table.sort(eligible,before)
    end
	return eligible[1], skipped, eligible
end

end)(BAFOAddon, BAFORoot.WellMet)
