-- BAFO: isolate original module namespace; original source follows.
local BAFOAddon, BAFORoot = ...
(function(...)
local _, ns = ...
local Data = ns.Data
local L = ns.L

--[[
    Peer Pressure -- the same-class cooldown alert.
    When another player of YOUR class IN YOUR GROUP uses a cooldown from
    ns.PEER_PRESSURE_ABILITIES (this client's Data folder), print a message
    and/or play the Thunder sound so you can join in. With "Trigger on Own
    Casts" turned on (default off), your own cooldowns fire it too.

    The group scope is a real filter, not a description of who happens to be
    nearby: Era's combat log is proximity-scoped, not group-scoped, so a paladin
    popping Lay on Hands across a capital city arrives here exactly like a raid
    member's cast. See IsGroupAffiliated.

    The combat log tap arrives via ns.CheckPeerPressure, called from Buff-Tracking's
    OnCombatLogEventUnfiltered -- Core's rule is one owner per event, and
    COMBAT_LOG_EVENT_UNFILTERED belongs to Buff-Tracking. Spells are class-locked,
    so "the caster is your class" needs no GUID inspection: the entry's class tag
    against your own class is the whole test.
]]

--------------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------------

local lookup = {} -- live spell id -> its ns.PEER_PRESSURE_ABILITIES entry
local playerGUID, playerClass

--------------------------------------------------------------------------------
-- Lookups & Watched List
--------------------------------------------------------------------------------

-- Rows are positional (see the data file header): [1] class, [2] spell ids,
-- [3] the default checkbox state.
local DEFAULT_SLOT = 3

local function BuildLookup()
	local DoesSpellExist = C_Spell.DoesSpellExist
	wipe(lookup)
	for _, entry in ipairs(ns.PEER_PRESSURE_ABILITIES) do
		for _, id in ipairs(entry[2]) do
			if DoesSpellExist(id) then
				lookup[id] = entry
			end
		end
	end
end

-- Same contract as PopulateWatchedBuffs, except the seeded state comes from
-- the row's default digit (0 seeds off, anything else on).
-- Dead ids are pruned so the saved list stays client-real, and a user's own
-- choices are never overwritten. Re-run on profile changes.
local function PopulatePeerPressureWatched()
	local watched = ns.db.profile.peerPressure.watched
	for id, entry in pairs(lookup) do
		if watched[id] == nil then
			watched[id] = entry[DEFAULT_SLOT] ~= 0
		end
	end
	for id in pairs(watched) do
		if lookup[id] == nil then
			watched[id] = nil
		end
	end
end
ns.PopulatePeerPressureWatched = PopulatePeerPressureWatched

-- Diagnostics reads this to log a Peer Pressure cooldown in full rather than count it as untracked.
function ns.IsPeerPressureSpell(spellID)
	return lookup[spellID] ~= nil
end

--------------------------------------------------------------------------------
-- Display Categories
--------------------------------------------------------------------------------

--[[
    One class-colored category per class that still has live entries on this
    client, each entry shaped for ns.DefineEntryToggle ({ids, spellName}) -- rank
    groups share one toggle under the first live rank's name. Built at login,
    when the spell APIs return real data.
]]
local function BuildCategories()
	local GetSpellName = C_Spell.GetSpellName
	local buckets = {}

	for _, entry in ipairs(ns.PEER_PRESSURE_ABILITIES) do
		local class = entry[1]
		local ids = {}
		for _, id in ipairs(entry[2]) do
			-- Ownership, not mere existence: an id belongs to THIS row's toggle
			-- only if the lookup credits it here, so an id two rows share
			-- renders under one of them only.
			if lookup[id] == entry then
				ids[#ids + 1] = id
			end
		end
		if #ids > 0 then
			buckets[class] = buckets[class] or {}
			local bucket = buckets[class]
			bucket[#bucket + 1] = {
				ids = ids,
				spellName = GetSpellName(ids[1]) or L["TRACKED_SPELL_PENDING"]:format(ids[1]),
			}
		end
	end

	local classNames = {}
	for class in pairs(buckets) do
		classNames[#classNames + 1] = class
	end
	table.sort(classNames)

	local categories = {}
	for _, class in ipairs(classNames) do
		local color = Data.CLASS_COLORS[class] or ns.PALETTE.TEXT
		local label = "|cff" .. color .. (LOCALIZED_CLASS_NAMES_MALE[class] or class) .. "|r"
		categories[#categories + 1] = { id = class, name = label, entries = buckets[class] }
	end
	ns.PeerPressureCategories = categories
end

--------------------------------------------------------------------------------
-- Combat Log Tap
--------------------------------------------------------------------------------

--[[
    Is this caster someone whose cooldown is any of your business? Affiliation
    flags decide, never a name or GUID lookup: cross-realm sources arrive as
    "Name-Realm" and never resolve, and the group unit tokens would have to be
    walked on every tracked cast.

    MINE, PARTY and RAID are the whole in-group set; OUTSIDER is the flag every
    passerby carries and the one being dropped. MINE also covers your own casts,
    which is deliberate -- it lets them through to the "Trigger on Own Casts"
    check in the caller, which is what actually owns that decision.

    Same three-flag test Buff-Tracking uses to separate teammates from
    strangers, minus its self-exclusion; kept local rather than shared because
    the two disagree on purpose about whether you count as your own group.
]]
local function IsGroupAffiliated(sourceFlags)
	local flags = sourceFlags or 0
	return bit.band(flags, COMBATLOG_OBJECT_AFFILIATION_MINE) > 0
		or bit.band(flags, COMBATLOG_OBJECT_AFFILIATION_PARTY) > 0
		or bit.band(flags, COMBATLOG_OBJECT_AFFILIATION_RAID) > 0
end

--[[
    Called by Buff-Tracking for every SPELL_CAST_SUCCESS -- including your own,
    which count only while "Trigger on Own Casts" is enabled, and including
    every passerby's, which IsGroupAffiliated drops. First line is the lookup
    miss, so untracked casts cost one table probe. The "on Sally" flavor
    is used only when the cast had a target who is a real player other than the
    caster -- self-buffs and pet targets read as plain.
]]
function ns.CheckPeerPressure(spellID, sourceGUID, sourceName, sourceFlags, destGUID, destName)
	local entry = lookup[spellID]
	if not entry or entry[1] ~= playerClass then
		return
	end
	local db = ns.db.profile.peerPressure
	if not db or not db.enabled or (not db.printEnabled and not db.soundEnabled) then
		return
	end
	if not db.watched[spellID] then
		return
	end
	if not sourceGUID or not sourceName or not ns.IsPlayerGUID(sourceGUID) then
		return
	end
	if not IsGroupAffiliated(sourceFlags) then
		return
	end
	if sourceGUID == playerGUID and not db.triggerOnOwnCasts then
		return
	end

	local targetName, targetClass
	if destName and ns.IsPlayerGUID(destGUID) and destGUID ~= sourceGUID then
		targetName = destName
		targetClass = select(2, GetPlayerInfoByGUID(destGUID))
	end

	if db.printEnabled then
		ns:AnnouncePeerPressure(entry[1], sourceName, spellID, targetName, targetClass)
	end
	if db.soundEnabled then
		ns.PlayPeerPressureSound()
	end
end

--------------------------------------------------------------------------------
-- Setup
--------------------------------------------------------------------------------

-- Run from Core's login sequence, after the saved variables are live and the
-- spell APIs return real data (same timing as SetupBuffTracking).
function ns.SetupPeerPressure()
	playerGUID = UnitGUID("player")
	playerClass = select(2, UnitClass("player"))
	BuildLookup()
	PopulatePeerPressureWatched()
	BuildCategories()
end

end)(BAFOAddon, BAFORoot.TFTB)
