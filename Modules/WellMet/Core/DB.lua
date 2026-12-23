-- BAFO: isolate original module namespace; original source follows.
local BAFOAddon, BAFORoot = ...
(function(...)
--[[ WellMet — saved variables with a tiny recursive defaults merge. ]]

local ADDON, ns = ...
if not ns.supported then return end      -- this class has no buffs: WellMet does nothing
local WM = ns.WM

-- Three independent sections, one per kind of target. Each has its own on/off, its own buff choices, and
-- (party / others) its own search radius. Self is on, Party/Raid is on, Others (strangers) is off until you
-- turn it on.
--   assign: Paladin: target class -> buff key ("NONE" skips); falls back to ns.DefaultAssign
--   stack:  Mage / Druid: buff key -> { target class -> true/false }; falls back to the buff's defaultClasses
--   assign2: (party / others, Paladin) SECONDARY blessing per class, used when another Paladin supplies the primary
--            from someone else; "NONE" / missing = no fallback
--   choice: (self only) own-buff category key -> buff key | "AUTO" | "NONE"; falls back to the category's default
-- For the Self section the "target class" is your own class (the buff you cast on yourself).
ns.SECTIONS = { "self", "party", "others" }
ns.SECTION_OF_TIER = { [0] = "self", [1] = "party", [2] = "others" }

ns.RankedBlessingFields = { "assign", "assign2", "assign3", "assign4", "assign5", "assign6" }

ns.BuffEmotes = {
	{ "CHEER", "/cheer" }, { "DRINK", "/drink" }, { "FLEX", "/flex" },
	{ "GRIN", "/grin" }, { "HIGHFIVE", "/highfive" }, { "PRAISE", "/praise" },
	{ "SALUTE", "/salute" }, { "SMILE", "/smile" }, { "THANK", "/thank" },
	{ "WHOA", "/whoa" }, { "WINK", "/wink" }, { "NOD", "/nod (/yes)" },
}

local DEFAULTS = {
	emotes = { enabled = true, party = true, others = true, selected = { NOD = true } },
	schema       = 2,
	skipPvP = true,           -- skip flagged players; saved per existing WellMet profile
	allowMounted = false,      -- refuse to cast while mounted (casting would dismount you)
	minimap      = { hide = false, angle = 200 },   -- minimap button: hidden?, position around the minimap (degrees)
	strip        = { enabled = true, onlyWhenMissing = true, point = "TOP", x = 0, y = -140 },   -- the Self / Group reminder strip: shown?, draw only the icons that need a buff?, where
	refresh      = { enabled = true, percent = 20 },   -- buff people whose buff is running out: when this share of its time is left
	buffBack     = { enabled = true },    -- whoever just buffed you (last 10 s) is buffed first, if they need it
	requests     = { enabled = true, list = {} },    -- what players asked for in chat: list[casterClass][guid] = { buff, name, class, at }
	debug        = false,      -- record the /wellmet log and show press-time chat messages
	self   = { enabled = true,  choice = {}, assign = {}, stack = {} },
	party  = { enabled = true,  radius = 0, oathFocus = false,  assign = {}, assign2 = {}, assign3 = {}, assign4 = {}, assign5 = {}, assign6 = {}, stack = {} },    -- radius 0 = the buff's own cast range, else 10 or 28 yards
	others = { enabled = false, radius = 0,  assign = {}, assign2 = {}, assign3 = {}, assign4 = {}, assign5 = {}, assign6 = {}, stack = {} },
}

ns.HelperDefaults = DEFAULTS
local function applyDefaults(target, defaults)
	for k, v in pairs(defaults) do
		if type(v) == "table" then
			if type(target[k]) ~= "table" then target[k] = {} end
			applyDefaults(target[k], v)
		elseif target[k] == nil or type(target[k]) ~= type(v) then
			target[k] = v
		end
	end
	return target
end
ns.applyDefaults = applyDefaults

local function copy(t)
	local out = {}
	for k, v in pairs(type(t) == "table" and t or {}) do out[k] = (type(v) == "table") and copy(v) or v end
	return out
end

-- Settings from before the three sections (flat radius / strangers / assign / ...) become the three sections,
-- so an existing player keeps the same behavior: strangers stay on if they were on.
local function migrate(p)
	if p.schema == 2 then return end
	local old = p.strangers ~= nil or p.includeSelf ~= nil or p.radius ~= nil or p.assign ~= nil or p.stack ~= nil or p.selfChoice ~= nil
	if old then
		p.self   = { enabled = p.includeSelf ~= false, choice = copy(p.selfChoice), assign = copy(p.assign), stack = copy(p.stack) }
		p.party  = { enabled = true, radius = p.radius or 0, assign = copy(p.assign), stack = copy(p.stack) }
		p.others = { enabled = p.strangers ~= false, radius = p.radius or 0, assign = copy(p.assign), stack = copy(p.stack) }
	end
	for _, k in ipairs({ "radius", "strangers", "groupFirst", "includeSelf", "assign", "stack", "selfChoice", "unknownClass" }) do p[k] = nil end
	p.schema = 2
end

function WM:InitDB()
    if BAFORoot.Recover then BAFORoot.Recover() end
	if type(WellMetDB) ~= "table" then WellMetDB = {} end
    local profile = type(WellMetDB.profile) == "table" and WellMetDB.profile or {}
	migrate(profile)
	WellMetDB.profile = applyDefaults(profile, DEFAULTS)
	WM.db = WellMetDB.profile
	local self = WM.db.self
	if self.assign.PALADIN == "OATH_OF_LIGHT" then
		self.choice.OATH_OF_LIGHT = "OATH_OF_LIGHT"
		self.assign.PALADIN = "NONE"
	elseif self.choice.OATH_OF_LIGHT == nil and type(profile.oath) == "table" and profile.oath.recipient == "player" then
		self.choice.OATH_OF_LIGHT = "OATH_OF_LIGHT"
	end
	profile.oath = nil
end

-- Camelot's spec group is the primary/secondary slot, regardless of talent tree.
function ns.ActiveSelfSpec()
	local api = C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup or GetActiveTalentGroup
	return api and api() == 2 and 2 or 1
end

function WM:InitSelfSpecs()
	local character = UnitGUID("player")
    if (issecretvalue and issecretvalue(character)) or type(character) ~= "string" then
        local name = UnitName("player")
        if type(name) ~= "string" or (issecretvalue and issecretvalue(name)) then return end
        character = name .. "-" .. GetRealmName()
    end
	local profile = WM.db
	if type(profile.selfSpecs) ~= "table" then profile.selfSpecs = {} end
    local setups = type(profile.selfSpecs[character]) == "table" and profile.selfSpecs[character] or {}
	for slot = 1, 2 do
		if type(setups[slot]) ~= "table" then
			setups[slot] = {
				choice = copy(profile.self.choice),
				assign = copy(profile.self.assign),
				stack = copy(profile.self.stack),
            }
        else
            for _, field in ipairs({ "choice", "assign", "stack" }) do
                if type(setups[slot][field]) ~= "table" then
                    setups[slot][field] = copy(profile.self[field])
                end
            end
        end
    end
    profile.selfSpecs[character] = setups
	WM.selfSpecs = setups
end

function ns.SelfSetup(settings, slot)
	if settings == WM.db and WM.selfSpecs then
		return WM.selfSpecs[slot or ns.ActiveSelfSpec()] or settings.self
	end
	return settings.self
end

-- Live policy shared by discovery, selection and the final secure-action setup.
-- Unreadable status fails closed while protection is on. No API calls when off.
function ns.PvPBlocked(unit, settings)
	settings = settings or WM.db
	if settings and settings.skipPvP == false then return false end
	if not unit then return true end
    local exists = UnitExists(unit)
    if (issecretvalue and issecretvalue(exists)) or not exists then return true end
	for _, apiName in ipairs({ "UnitIsPVP", "UnitIsPVPFreeForAll" }) do
		local api = _G[apiName]
		if type(api) ~= "function" then return true end
		local ok, flag = pcall(api, unit)
		if not ok or (issecretvalue and issecretvalue(flag)) then return true end
		if apiName == "UnitIsPVP" and flag == nil then return true end
		if flag then return true end
	end
	return false
end

-- The settings of the section a target tier belongs to (0 you, 1 group, 2 everyone else).
function ns.SectionFor(tier)
	return WM.db[ns.SECTION_OF_TIER[tier]]
end

-- Is a "stack" buff (Mage) switched on for this target class?
function ns.StackEnabled(buff, class, stack)
	local saved = stack and stack[buff.key]
	if type(saved) == "table" and saved[class] ~= nil then return saved[class] end
	return buff.defaultClasses and buff.defaultClasses[class] or false
end

-- Switch a stack buff on/off for a class in one section's `stack` table; switching one on switches off the buff it replaces.
function ns.StackSet(caster, buff, class, on, stack)
	if type(stack[buff.key]) ~= "table" then stack[buff.key] = {} end
	stack[buff.key][class] = on and true or false
	if on and buff.exclusive then
		local other = caster.buffs[buff.exclusive]
		if type(stack[other.key]) ~= "table" then stack[other.key] = {} end
		stack[other.key][class] = false
	end
end

-- "Set all classes" (Party / Raid and Others pages). All of these act on every class in ns.TargetClasses at once.
-- Assign mode (Paladin): "assign" is the first choice; numbered fields hold the fallbacks.
local greaterBlessingDefaults = { assign5 = "GREATER_MIGHT", assign6 = "GREATER_WISDOM" }
function ns.AssignValue(cfg, field, class)
	if field == "assign" then return ns.AssignedKey(cfg, class) end
	local key = cfg[field] and (cfg[field][class] or greaterBlessingDefaults[field])
	return key ~= "LIGHT" and key or "NONE"
end

-- How many classes are set to `key` ("NONE" counts the skipped / no-fallback ones).
function ns.AssignCount(cfg, field, key)
	local n = 0
	for _, class in ipairs(ns.TargetClasses) do
		if ns.AssignValue(cfg, field, class) == key then n = n + 1 end
	end
	return n
end

-- Click on a blessing: every class gets it. When every class already has it, the click clears them all instead.
-- (Clicking "none" when everything is already none changes nothing.)
function ns.SetAllAssign(cfg, field, key)
	local target = key
	if key ~= "NONE" and ns.AssignCount(cfg, field, key) == #ns.TargetClasses then target = "NONE" end
	for _, class in ipairs(ns.TargetClasses) do cfg[field][class] = target end
end

-- Stack mode (Mage, Druid, Priest): how many classes have this buff switched on.
function ns.StackCount(buff, stack)
	local n = 0
	for _, class in ipairs(ns.TargetClasses) do
		if ns.StackEnabled(buff, class, stack) then n = n + 1 end
	end
	return n
end

-- Click on a buff: add it to every class, or remove it from every class when they all have it already.
function ns.SetAllStack(caster, buff, stack)
	local on = ns.StackCount(buff, stack) < #ns.TargetClasses
	for _, class in ipairs(ns.TargetClasses) do ns.StackSet(caster, buff, class, on, stack) end
end

-- The buff key a section assigns to a target class.
function ns.AssignedKey(section, class)
	local key = section.assign[class] or ns.DefaultAssign[class]
	return key ~= "LIGHT" and key or "NONE"
end

end)(BAFOAddon, BAFORoot.WellMet)
