-- BAFO: isolate original module namespace; original source follows.
local BAFOAddon, BAFORoot = ...
(function(...)
--[[ WellMet — the cast button, the key press, and what happens after the cast.

One secure button, `WellMetCast`. A key press (or `/click WellMetCast`) fires its
PreClick: out of combat we discover who is around, pick the best target
(Core/Select.lua) and set the button's `spell` / `unit` attributes, and the secure
click that follows casts it. Attributes can't change in combat, so in combat the
press just says so.

Afterwards the cast events tell us what happened: UNIT_SPELLCAST_SENT confirms an
attempt (the target goes into the "just tried" memory, so the next press moves on),
and UI_ERROR_MESSAGE (out of range, line of sight, a stronger buff already there)
puts that target on a longer skip.
]]

local ADDON, ns = ...
if not ns.supported then return end      -- this class has no buffs: WellMet does nothing
local WM = ns.WM

local BUTTON_NAME = "WellMetCast"
local CLICK_ACTION = "CLICK " .. BUTTON_NAME .. ":LeftButton"

local TRIED_SECONDS    = 8     -- skip someone we just cast on (until the aura shows)
local FAILED_SECONDS   = 5     -- out of range: people move
local LOS_SECONDS      = 5     -- line of sight: people move around corners
local RETRY_WINDOW     = 30    -- a line-of-sight / range failure gets one free retry; a second one within this long skips them
local QUEUE_WINDOW     = 0.4   -- a press this close to the end of the cooldown goes through (the game queues it)
local STRONGER_SECONDS = 300   -- a stronger buff from someone else is already on them
local DEBOUNCE         = 0.15

----------------------------------------------------------------------
-- The secure button (created at load so the binding / macro always finds it)
----------------------------------------------------------------------
local button = CreateFrame("Button", BUTTON_NAME, UIParent, "SecureActionButtonTemplate")
button:SetSize(1, 1)
button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", -64, -64)
button:SetAlpha(0)
button:RegisterForClicks("AnyUp")
button:SetAttribute("useOnKeyDown", false)
ns.castButton = button

local lastPress = 0
local lowerRanks = {}

local function clearArm(b)
	b:SetAttribute("type", nil)
	b:SetAttribute("spell", nil)
	b:SetAttribute("unit", nil)
	b:SetAttribute("macrotext", nil)
end

-- The buff names for the "Nobody nearby needs ..." message. A stack caster only lists buffs that are
-- switched on for at least one target class in a section that is on.
local function names(caster)
	local list = {}
	for _, key in ipairs(caster.order) do
		local buff = caster.buffs[key]
		local used = false
		for _, sectionKey in ipairs(ns.SECTIONS) do
			local section = WM.db[sectionKey]
			local setup = sectionKey == "self" and ns.SelfSetup(WM.db) or section
			if section.enabled and not (buff.partyOnly and sectionKey == "others") then
				for _, class in ipairs(ns.TargetClasses) do
					if caster.mode == "stack" then
						used = used or ns.StackEnabled(buff, class, setup.stack)
					elseif sectionKey ~= "self" then
						for _, field in ipairs(ns.RankedBlessingFields) do
							used = used or ns.AssignValue(section, field, class) == key
						end
					else
						used = used or buff.independent or ns.AssignedKey(setup, class) == key
							or (key == "OATH_OF_LIGHT" and setup.choice.OATH_OF_LIGHT == key)
					end
				end
			end
		end
		if used then list[#list + 1] = buff.name end
	end
	return table.concat(list, " / ")
end

-- Called from PreClick. `b` is the secure button.
function WM:OnPress(b)
	local now = GetTime()
	-- Disarm before every out-of-combat early return, including debounce.
	if not InCombatLockdown() then clearArm(b) end
	if now - lastPress < DEBOUNCE then
		WM:Log("press ignored: debounce")
		return
	end
	lastPress = now

	if InCombatLockdown() then
		WM:Note("Can't buff in combat.")
		WM:Log("press blocked: in combat")
		return
	end
	clearArm(b)

	if UnitOnTaxi("player") or IsFlying() then
		WM:Note("Not while flying.")
		WM:Log("press blocked: flying / on taxi")
		return
	end
	if IsMounted() and not WM.db.allowMounted then
		WM:Note("Dismount first (casting would dismount you). You can change this in /wellmet.")
		WM:Log("press blocked: mounted")
		return
	end

	if ns.ClearAuraCache then ns.ClearAuraCache() end
    local best, skipped, cands, rejected, info, eligible, reason = ns.Predict(now)
    if reason then WM:Note(reason) return end
	WM.lastPick = { best = best, skipped = skipped, rejected = rejected, info = info, at = now, cands = cands }

	if not best then
		local list = names(WM.caster)
		local msg = (list ~= "") and ("Nobody nearby needs " .. list .. ".") or "Nothing needs buffing right now."
		if not ns.AurasReadable() then
			msg = "Buff info is restricted right now (combat or an encounter), so BAFO can't tell who needs a buff."
		elseif WM.db.others.enabled and ns.Discovery.NameplatesOn() == false then
			msg = msg .. " Friendly player nameplates are OFF, so nearby strangers need to be targeted (turn nameplates on under Others)."
		end
		WM:Note(msg)
		WM:Log("press: no target.", #cands, "candidates,", #skipped, "skipped,", info.nameplates, "nameplates")
		return
	end

	local cand, buff = best.cand, best.buff
	local rankKey = cand.key .. "|" .. buff.name
	local lowerRank = lowerRanks[rankKey]
	local castSpell = lowerRank and lowerRank.spell or buff.name
	-- Mashing the key during the global cooldown only produces "Spell is not ready yet" and re-targets for nothing,
	-- so do nothing until the cooldown is nearly over.
	local wait = ns.CooldownLeft(buff)
	if wait and wait > QUEUE_WINDOW then
		WM:Log("press ignored:", buff.name, "is on cooldown", string.format("(%.1fs left)", wait))
		return
	end

	-- Re-read the live token immediately before any targeting or casting action.
	if ns.PvPBlocked(cand.unit) then
		WM.pending = nil
		WM:Log("press blocked: PvP flagged or PvP status unreadable")
		return
	end

	if buff.imbueIDs then
		b:SetAttribute("type", "macro")
		b:SetAttribute("macrotext", "/stopmacro [combat]\n/cast " .. buff.name .. "\n/use " .. INVSLOT_MAINHAND)
	elseif cand.fullName then
		-- A `nameplateN` unit token can't be cast on or targeted from here: the client silently
		-- drops it (no event, no error), as a spell attribute, a [@nameplateN] conditional and
		-- /target nameplateN alike. Strangers are targeted by their full name instead (the way
		-- NearbyBuff does it); /cleartarget first so a failed lookup can't cast on your old target.
		b:SetAttribute("type", "macro")
		b:SetAttribute("macrotext", "/stopmacro [combat]\n/cleartarget\n/targetexact " .. cand.fullName
			.. "\n/cast [@target,exists,help,nodead] " .. castSpell)
	else
		b:SetAttribute("type", "spell")
		b:SetAttribute("spell", castSpell)
		b:SetAttribute("unit", cand.unit)
	end
	local emoteTarget = cand.fullName
	if not emoteTarget then
        local name, realm = UnitFullName(cand.unit)
        if not issecretvalue(name) and type(name) == "string" and name ~= "" then
            emoteTarget = (not issecretvalue(realm) and type(realm) == "string" and realm ~= "") and (name .. "-" .. realm) or name
        end
    end
    local selfTarget = UnitIsUnit(cand.unit, "player")
    selfTarget = cand.tier == 0 or (not issecretvalue(selfTarget) and selfTarget == true)
	local mana
    if BAFORoot.ManaCost and (BAFORoot.Config().stats or BAFORoot.Config().analytics) then
        local ok,value=pcall(BAFORoot.ManaCost,{name=castSpell})
        if ok then mana=value end
    end
    local saved
    if BAFORoot.CastSavings and BAFORoot.Config().analytics then
        local ok,value=pcall(BAFORoot.CastSavings,best,eligible,mana)
        if ok then saved=value end
    end
    WM.pending = { savedMana=saved, mana=mana, tier = cand.tier, emoteTarget = emoteTarget, emoteGUID = cand.guid, isSelf = selfTarget, key = cand.key, spell = buff.name, rankKey = rankKey, canDownrank = cand.tier ~= 0 and (buff.key == "MIGHT" or buff.key == "WISDOM"), unit = cand.unit, name = cand.name, at = now }
	WM:Log("press: armed", castSpell, "on", cand.name, "(" .. cand.unit .. ",", "tier " .. cand.tier .. ",",
		"dist " .. ns.SafeStr(best.dist ~= math.huge and best.dist or "?") .. ")" .. (best.note and (" - " .. best.note) or ""))
end

-- Use one release action for the binding regardless of the action-bar key-down setting.
-- A release alone does not distinguish a binding from a scripted /click.
button:SetScript("PreClick", function(self, mouseButton, down)
	WM:Log("click: PreClick", ns.SafeStr(mouseButton), "down=" .. ns.SafeStr(down))
	if not down then WM:OnPress(self) end
end)
-- After the secure handler ran: what it was armed with (type nil = nothing will cast)
button:SetScript("PostClick", function(self, mouseButton, down)
    -- Debug probes and delayed logging must not run during normal play.
    if WM.db and WM.db.debug then
    local ok, err = pcall(function()
    WM:Log("click: PostClick", ns.SafeStr(mouseButton), "down=" .. ns.SafeStr(down),
		"type=" .. ns.SafeStr(self:GetAttribute("type")), "spell=" .. ns.SafeStr(self:GetAttribute("spell")),
		"unit=" .. ns.SafeStr(self:GetAttribute("unit")), "macro=" .. ns.SafeStr(self:GetAttribute("macrotext")))
	if self:GetAttribute("macrotext") then
		C_Timer.After(0.3, function()
            if not (WM.db and WM.db.debug) then return end
			WM:Log("click: +0.3s target exists=" .. ns.SafeStr(UnitExists("target")), "name=" .. ns.SafeStr(UnitName("target")),
				"casting=" .. ns.SafeStr((UnitCastingInfo("player"))))
		end)
	end
	local unit, spell = self:GetAttribute("unit"), self:GetAttribute("spell")
	if not unit and self:GetAttribute("macrotext") then
		local text = self:GetAttribute("macrotext")
		unit, spell = "target", text:match("/cast %[[^%]]*%] ([^\n]+)")
	end
	if unit and spell then
		spell = WM.pending and WM.pending.spell or spell
		WM:Log("click: state", "exists=" .. ns.SafeStr(UnitExists(unit)), "visible=" .. ns.SafeStr(UnitIsVisible(unit)),
			"inRange=" .. ns.SafeStr(C_Spell.IsSpellInRange(spell, unit)), "usable=" .. ns.SafeStr((C_Spell.IsSpellUsable(spell))),
			"targeting=" .. ns.SafeStr(SpellIsTargeting()), "gcd=" .. ns.SafeStr(ns.CooldownLeft({ name = spell })))
	end
    end)
    if not ok then WM:Log("debug probe failed:", ns.SafeStr(err)) end
    end
	-- The action has run by now. Disarm, so a later press in combat (when attributes can't be changed, and
	-- OnPress refuses) cannot repeat a stale cast on a stale unit.
	if not InCombatLockdown() then clearArm(self) end
end)

----------------------------------------------------------------------
-- After the cast
----------------------------------------------------------------------
local function failureKind(message)
	if issecretvalue(message) or message == nil then return nil end
	if message == _G.SPELL_FAILED_AURA_BOUNCED then return "stronger" end
	if message == _G.SPELL_FAILED_LINE_OF_SIGHT or message == _G.SPELL_FAILED_VISION_OBSCURED then return "los" end
	if message == _G.SPELL_FAILED_OUT_OF_RANGE or message == _G.ERR_OUT_OF_RANGE then return "range" end
	return nil
end
ns.FailureKind = failureKind

local castFrame = CreateFrame("Frame")
ns.castFrame = castFrame

local function pendingRecent()
	local p = WM.pending
	if p and GetTime() - p.at < 4 then return p end
end
ns.PendingRecent = pendingRecent

local function onSent(_, _, castGUID, spellID)
	local p = pendingRecent()
	if not p or issecretvalue(spellID) or issecretvalue(castGUID) then return end
    local spell=ns.SpellName(spellID)
    if issecretvalue(spell) or spell~=p.spell then return end
	p.sent, p.castGUID, p.spellID = true, castGUID, spellID
	ns.Select.Mark(p.key, p.spell, TRIED_SECONDS)
	ns.BuffBack.Forget(p.key)
	WM:Log("cast sent:", p.spell, "->", p.name)
end

-- Prefer a live unit reference; full Name-Realm strings do not reliably resolve for emotes.
local function emoteRecipient(p)
	for _, unit in ipairs({ p.unit or "none", "target", "mouseover" }) do
		if UnitExists(unit) and not UnitIsUnit(unit, "player") then
			local guid = UnitGUID(unit)
			if not issecretvalue(guid) and p.emoteGUID and guid == p.emoteGUID then return unit end
		end
	end
	-- A bare name is the supported fallback when the original unit has gone away.
	if BAFORoot.Config().strict then return nil end
	return p.emoteTarget and p.emoteTarget:match("^[^-]+")
end

local function emoteAfterBuff(p)
	if BAFORoot.Quiet() or BAFORoot.Excluded(p.emoteGUID) then return end
	local epoch=BAFORoot.epoch
	local cfg = WM.db.emotes
	local audience = p.tier == 1 and "party" or "others"
	if not cfg or not cfg.enabled or cfg[audience] == false or p.isSelf then return end
	local choices = {}
	for _, emote in ipairs(ns.BuffEmotes) do
		if cfg.selected[emote[1]] then choices[#choices + 1] = emote[1] end
	end
	if #choices == 0 then return end
	local token = choices[math.random(#choices)]
	-- Let the cast animation finish before starting the emote animation.
	C_Timer.After(0.3, function()
		local current = WM.db.emotes
		if epoch~=BAFORoot.epoch or BAFORoot.Quiet() or BAFORoot.Excluded(p.emoteGUID) or InCombatLockdown() or not current.enabled or current[audience] == false or not current.selected[token] then return end
		local target = emoteRecipient(p)
		if not target then WM:Log("buff emote skipped: recipient unavailable"); return end
		local perform = C_ChatInfo and C_ChatInfo.PerformEmote or DoEmote
		if not perform then WM:Log("buff emote unavailable"); return end
		local ok, result = pcall(perform, token, target)
		if not ok then
			WM:Log("buff emote failed:", ns.SafeStr(result))
		elseif not issecretvalue(result) and result == false then
			WM:Log("buff emote rejected:", token, "->", target)
		else
			WM:Log("buff emote:", token, "->", target)
		end
	end)
end
ns.EmoteAfterBuff = emoteAfterBuff

local function onSucceeded(_, castGUID)
	local p = WM.pending
	if not p or not p.sent or issecretvalue(castGUID) or issecretvalue(p.castGUID) or p.castGUID ~= castGUID then return end
	WM:Note("Buffed " .. ns.SafeStr(p.name) .. " with " .. p.spell .. ".")
	WM:Log("cast ok:", p.spell, "->", p.name)
	ns.Select.Succeeded(p.key, p.spell)
	BAFORoot.CastRecorded(p)
	BAFORoot.Returned(p.emoteGUID)
	emoteAfterBuff(p)
	WM.pending = nil
end

local function retryLowerRank(p)
	if not (p.canDownrank and p.failed and p.spellID) then return end
	local getSubtext = C_Spell.GetSpellSubtext or _G.GetSpellSubtext
	if not getSubtext then return end
	local ok, subtext = pcall(getSubtext, p.spellID)
	if not ok or issecretvalue(subtext) or type(subtext) ~= "string" then return end
	local prefix, number, suffix = subtext:match("^(.-)(%d+)(%D*)$")
	local rank = tonumber(number)
	if not rank or rank <= 1 then return end
	local lowerSpell = p.spell .. "(" .. prefix .. (rank - 1) .. suffix .. ")"
	local rankKey = p.rankKey
	local entry = { spell = lowerSpell }
	lowerRanks[rankKey] = entry
	C_Timer.After(60, function()
		if lowerRanks[rankKey] == entry then lowerRanks[rankKey] = nil end
	end)
	ns.Select.Mark(p.key, p.spell, 0)
	WM:Log("target too low level:", p.name, "will retry with", lowerSpell)
	WM.pending = nil
end

local function onError(_, message)
	local p = pendingRecent()
	if p and not issecretvalue(message) and message ~= nil
		and (message == _G.SPELL_FAILED_LOWLEVEL or message == "Target is too low level") then
		retryLowerRank(p)
		return
	end
	local kind = failureKind(message)
	if not p or not kind then return end
	if BAFORoot.LogBuff and not p.loggedFailure then BAFORoot.LogBuff("failed",p.name,p.spell,nil,nil,kind) p.loggedFailure=true end
    local seconds = FAILED_SECONDS
	if kind == "stronger" then
		seconds = STRONGER_SECONDS
	else
		if kind == "los" then seconds = LOS_SECONDS end
        if BAFORoot.Config().backoff then seconds=15 end
		-- the first line-of-sight / range failure is free: let the next press try them again
		if not ns.Select.RetryUsed(p.key, p.spell, GetTime(), RETRY_WINDOW) then
			ns.Select.Mark(p.key, p.spell, 0)
			WM:Log("cast failed:", ns.SafeStr(message), "-> " .. ns.SafeStr(p.name) .. " may be tried once more")
			WM.pending = nil
			return
		end
	end
	ns.Select.Mark(p.key, p.spell, seconds, nil, kind)
    if kind=="stronger" and BAFORoot.Notify then BAFORoot.Notify("stronger","Stronger buff already present   "..p.spell) end
	WM:Log("cast failed:", ns.SafeStr(message), "-> skipping", p.name, "for", seconds .. "s")
	WM.pending = nil
end

function ns.SpellName(spellID)
	return spellID and C_Spell.GetSpellName(spellID) or nil
end

castFrame:SetScript("OnEvent", function(_, event, ...)
	if event == "UNIT_SPELLCAST_SENT" then
		local _, target, castGUID, spellID = ...
		onSent(target, nil, castGUID, spellID)
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		local _, castGUID = ...
		onSucceeded(nil, castGUID)
	elseif event == "UI_ERROR_MESSAGE" then
		local errorType, message = ...
		if pendingRecent() then WM:Log("evt UI_ERROR_MESSAGE", ns.SafeStr(errorType), ns.SafeStr(message)) end
		onError(nil, message)
	elseif event == "PLAYER_TARGET_CHANGED" then
		if pendingRecent() then WM:Log("evt PLAYER_TARGET_CHANGED exists=" .. ns.SafeStr(UnitExists("target")), "name=" .. ns.SafeStr(UnitName("target"))) end
	else
		local p = pendingRecent()
		local _, castGUID = ...
		if event == "UNIT_SPELLCAST_FAILED" and p and p.sent
			and not issecretvalue(castGUID) and not issecretvalue(p.castGUID) and castGUID == p.castGUID then
            p.failed = true
		end
        if p and p.sent and BAFORoot.LogBuff and BAFORoot.Config().analytics and not issecretvalue(castGUID) and not issecretvalue(p.castGUID) and castGUID==p.castGUID then
            C_Timer.After(.3,function()
                if not p.loggedFailure then
                    p.loggedFailure=true
                    BAFORoot.LogBuff("failed",p.name,p.spell,nil,nil,event=="UNIT_SPELLCAST_INTERRUPTED" and "interrupted" or "client failure")
                end
            end)
        end
        -- UNIT_SPELLCAST_FAILED / FAILED_QUIET / INTERRUPTED: why a cast died after it started
		if pendingRecent() then WM:Log("evt", event, ns.SafeStr(select(2, ...)), ns.SafeStr(select(3, ...)), ns.SafeStr(select(4, ...))) end
	end
end)

----------------------------------------------------------------------
-- Keybind: the action is declared in Bindings.xml, so the key is chosen in Blizzard's own
-- Key Bindings window (under "WellMet"). These globals must exist when that window builds.
----------------------------------------------------------------------
_G.BINDING_HEADER_WELLMET = "Buff Around and Find Out"
-- "(WellMet)" is in the name on purpose: the Key Bindings search matches words in binding names only, so
-- searching "WellMet" finds exactly this binding (see WM:OpenKeyBindings).
_G["BINDING_NAME_" .. CLICK_ACTION] = "Buff the next nearby player (Buff Around and Find Out)"
ns.CLICK_ACTION = CLICK_ACTION

----------------------------------------------------------------------
-- Init (PLAYER_LOGIN)
----------------------------------------------------------------------
function ns.Predict(now,groupOnly)
	local cands, rejected, info = ns.Discovery.Discover(groupOnly and {groupOnly=true})
	local ctx = { now = now, settings = WM.db, caster = WM.caster, probe = ns.Probe, requests = ns.Requests.Active(), back = ns.BuffBack.Active(now) }
	if WM.caster.buffs.OATH_OF_LIGHT then
		ctx.oathFocus, ctx.oathFocusGUID = ns.Discovery.OathFocus(WM.db)
	end
	local best, skipped, eligible = ns.Select.Pick(cands, ctx)
	local reason
    if BAFORoot.Plan then best,reason=BAFORoot.Plan(best,eligible,skipped) end
    return best,skipped,cands,rejected,info,eligible,reason
end

function WM:InitCast()
	for _, e in ipairs({ "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED",
		"UNIT_SPELLCAST_FAILED_QUIET", "UNIT_SPELLCAST_INTERRUPTED" }) do
		castFrame:RegisterUnitEvent(e, "player")
	end
	castFrame:RegisterEvent("UI_ERROR_MESSAGE")
	castFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
end

end)(BAFOAddon, BAFORoot.WellMet)
