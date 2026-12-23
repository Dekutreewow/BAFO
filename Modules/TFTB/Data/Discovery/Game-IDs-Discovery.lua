-- BAFO: isolate original module namespace; original source follows.
local BAFOAddon, BAFORoot = ...
(function(...)
local _, ns = ...

if not ns.IS_DISCOVERY then
	return
end

-- [constant] = spell id, -- Spell Name
ns.GAME_IDS = {
	SAMPLE_GOOD_NEWS_SPELL_ID = 10060, -- Power Infusion
	SAMPLE_PEER_PRESSURE_SPELL_ID = 13877, -- Blade Flurry
}

end)(BAFOAddon, BAFORoot.TFTB)
