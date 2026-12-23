-- BAFO: isolate original module namespace; original source follows.
local BAFOAddon, BAFORoot = ...
(function(...)
--[[ WellMet — settings (Blizzard Settings API canvas panels, stock templates only).

A main panel plus one sub-panel per section, listed under WellMet in the settings tree:
  WellMet        key, a checkbox per section (switches control buffing independently of the pages), mounted
                 behavior, minimap button, debug
  Self           your own buffs (aura / armor / ...) and the buff you put on yourself
  Party / Raid   who in your group gets what, a macro button
  Others         strangers: who gets what, nameplates
Each section has its own on/off switch and its own choices.
]]

local ADDON, ns = ...
if not ns.supported then return end      -- this class has no buffs: WellMet does nothing
local WM = ns.WM

local ICON_SIZE = 20
local SKIP_ICON = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"     -- the red "pass" cross

-- `dim`: darkened (an inline texture can't be desaturated, but it can take a vertex colour).
local function iconText(texture, dim)
	if dim then
		return ("|T%s:%d:%d:0:0:64:64:0:64:0:64:110:110:110|t"):format(tostring(texture), ICON_SIZE, ICON_SIZE)
	end
	return ("|T%s:%d|t"):format(tostring(texture), ICON_SIZE)
end

-- A buff the player hasn't learned (or the client can't resolve): shown greyed, with an "Unknown" tooltip.
local function unknownBuff(buff) return not ns.IsKnown(buff) end

local function buffLabel(buff)
	if unknownBuff(buff) then
		return iconText(ns.SpellIcon(buff), true) .. " |cffb0a69b" .. buff.name .. "|r"
	end
	return iconText(ns.SpellIcon(buff)) .. " " .. buff.name
end

local function unknownTooltip(tooltip)
	GameTooltip_SetTitle(tooltip, "Unknown")
	GameTooltip_AddNormalLine(tooltip, "You haven't learned this spell yet.")
end

-- Assign mode (Paladin): the caster's buffs (icon + name in the open list) and "Skip". The closed
-- dropdown shows just the icon (assignIcon).
local function assignOptions(caster, sectionKey, secondary)
	local options = {}
	for _, key in ipairs(caster.order) do
		local buff = caster.buffs[key]
		if not buff.independent and not ((buff.partyOnly or buff.greater) and sectionKey == "others")
			and not (key == "OATH_OF_LIGHT" and sectionKey == "self") then
			options[#options + 1] = { value = key, label = buffLabel(buff), unknown = unknownBuff(buff) }
		end
	end
	options[#options + 1] = { value = "NONE", label = iconText(SKIP_ICON) .. (sectionKey ~= "others" and " None" or (secondary and " No fallback" or " Skip this class")) }
	return options
end

local function assignIcon(caster, value)
	if value == "NONE" then return iconText(SKIP_ICON) end
	local buff = caster.buffs[value]
	if not buff then return iconText(SKIP_ICON) end
	return iconText(ns.SpellIcon(buff), unknownBuff(buff))
end

-- A "Yourself" category (an aura, an armor): "best learned" (when the category has one), each choice, and None.
local function selfOptions(caster, cat)
	local options = {}
	if cat.auto then
		local shown, learned
		for _, key in ipairs(cat.auto) do
			shown = shown or caster.buffs[key]
			if ns.IsKnown(caster.buffs[key]) then learned = caster.buffs[key]; break end
		end
		local buff = learned or shown
		local dim = learned == nil
		options[#options + 1] = {
			value = "AUTO", unknown = dim,
			label = iconText(ns.SpellIcon(buff), dim) .. " " .. (dim and ("|cffb0a69b" .. cat.autoLabel .. "|r") or cat.autoLabel),
		}
	end
	for _, key in ipairs(cat.choices) do
		local buff = caster.buffs[key]
		options[#options + 1] = { value = key, label = buffLabel(buff), unknown = unknownBuff(buff) }
	end
	options[#options + 1] = { value = "NONE", label = iconText(SKIP_ICON) .. " None" }
	return options
end

-- Stack mode (Mage): one checkbox per buff; the closed dropdown shows the icons of the buffs that are on.
local function stackOptions(caster, sectionKey)
	local options = {}
	for _, key in ipairs(caster.order) do
		local buff = caster.buffs[key]
		if not ((buff.partyOnly or buff.greater) and sectionKey == "others") then
			options[#options + 1] = { value = key, label = buffLabel(buff), unknown = unknownBuff(buff) }
		end
	end
	return options
end

local RADIUS_OPTIONS = {
	{ value = 0,  label = "Cast range (max)" },
	{ value = 28, label = "28 yards" },
	{ value = 10, label = "10 yards" },
}

local function className(class)
	return (_G.LOCALIZED_CLASS_NAMES_MALE and _G.LOCALIZED_CLASS_NAMES_MALE[class]) or class
end

local function classColored(class)
	local c = _G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[class]
	local text = className(class)
	if c then
		local function byte(x) return math.floor(x * 110 + 0.5) end
		return string.format("|cff%02x%02x%02x%s|r", byte(c.r), byte(c.g), byte(c.b), text)
	end
	return text
end

local function parchmentText(text)
	BAFORoot.StyleOptionsText(text)
end

local function makeCheck(parent, label, get, set, x, y, name)
	local cb = CreateFrame("CheckButton", name, parent, "InterfaceOptionsCheckButtonTemplate")
	cb:SetPoint("TOPLEFT", x, y)
	cb.Text:SetText(label)
	cb:GetNormalTexture():SetVertexColor(.86,.72,.46)
	parchmentText(cb.Text)
	cb:SetScript("OnClick", function(self) set(self:GetChecked()) end)
	cb.refresh = function() cb:SetChecked(get()) end
	return cb
end

local function makeButton(parent, text, width, x, y, onClick, name)
	local b = CreateFrame("Button", name, parent, "UIPanelButtonTemplate")
	BAFORoot.StyleButton(b)
	b:SetSize(width, 24)
	b:SetPoint("TOPLEFT", x, y)
	b:SetText(text)
	b:SetScript("OnClick", onClick)
	return b
end

-- Stock Blizzard dropdown: click, pick one of `options` ({ value, label }). The closed dropdown shows
-- the selected label. `dd.refresh()` re-reads `get()` (for the panel's refresh pass).
-- `options` may be a function (re-evaluated whenever the menu is built). `closedText(value)` optionally
-- changes what the CLOSED dropdown shows for the selected value (e.g. just an icon).
local function makeDropdown(parent, name, width, x, y, options, get, set, closedText)
	local dd = CreateFrame("DropdownButton", name, parent, "WowStyle1DropdownTemplate")
	dd:SetPoint("TOPLEFT", x, y)
	dd:SetWidth(width)
	BAFORoot.Theme.dropdown(dd)
	if closedText then
		dd:SetSelectionTranslator(function(selection) return closedText(selection.data) end)
	end
	dd:SetupMenu(function(_, root)
		for _, o in ipairs(type(options) == "function" and options() or options) do
			local item = root:CreateRadio(o.label, function() return get() == o.value end, function() set(o.value) end, o.value)
			item:AddInitializer(BAFORoot.Theme.menu)
			if o.unknown then item:SetTooltip(unknownTooltip) end
		end
	end)
	dd.refresh = function() dd:GenerateMenu() end
	return dd
end

-- Multi-select version: checkbox items that stay open while you tick. `isOn(value)` / `toggle(value)`.
-- `closedText(valuesOn)` builds what the CLOSED dropdown shows (e.g. the icons of everything ticked).
local function makeChecklist(parent, name, width, x, y, options, isOn, toggle, closedText)
	local dd = CreateFrame("DropdownButton", name, parent, "WowStyle1DropdownTemplate")
	dd:SetPoint("TOPLEFT", x, y)
	dd:SetWidth(width)
	BAFORoot.Theme.dropdown(dd)
	dd:SetSelectionText(function(selections)
		local on = {}
		for _, sel in ipairs(selections) do on[#on + 1] = sel.data end
		return closedText(on)
	end)
	dd:SetupMenu(function(_, root)
		for _, o in ipairs(type(options) == "function" and options() or options) do
			local item = root:CreateCheckbox(o.label, function() return isOn(o.value) end, function() toggle(o.value) end, o.value)
			item:AddInitializer(BAFORoot.Theme.menu)
			if o.unknown then item:SetTooltip(unknownTooltip) end
		end
	end)
	dd.refresh = function() dd:GenerateMenu() end
	return dd
end

local function makeHeader(parent, text, x, y, width)
	local h = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	h:SetPoint("TOPLEFT", x, y)
	h:SetText(text)
	BAFORoot.StyleOptionsText(h, true)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetSize(width or 540, 1)
	line:SetPoint("TOPLEFT", x, y - 16)
	line:SetColorTexture(.62,.46,.23, 0.45)
	return h
end

-- A body of text under a header (wraps at the panel width).
local function makeText(parent, text, x, y, font)
	local t = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlightSmall")
	t:SetPoint("TOPLEFT", x, y)
	t:SetWidth(540); t:SetJustifyH("LEFT")
	t:SetText(text)
	parchmentText(t)
	return t
end

-- A hidden canvas panel with a title and a subtitle. Panels start hidden (a shown frame at login once
-- locked the keyboard); the settings screen shows them. `panel.refreshers` re-read the saved values on show.
-- A percent slider in steps (10%, 20% ...). Uses the stock slider template; if the client has none, a dropdown with the
-- same steps stands in so the page still builds. `.refresh()` re-reads `get()`.
local function makeSlider(parent, name, x, y, minValue, maxValue, step, get, set)
	local ok, s = pcall(CreateFrame, "Slider", name, parent, "OptionsSliderTemplate")
	if not ok or not s then
		local options = {}
		for v = minValue, maxValue, step do options[#options + 1] = { value = v, label = v .. "%" } end
		return makeDropdown(parent, name, 90, x, y, options, get, set)
	end
	s:SetPoint("TOPLEFT", x + 6, y - 14)
	s:SetWidth(260)
	BAFORoot.Theme.fill(s,"field")
	s:SetMinMaxValues(minValue, maxValue)
	s:SetValueStep(step)
	if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
	local low, high, text = _G[name .. "Low"], _G[name .. "High"], _G[name .. "Text"]
	if low then low:SetText(minValue .. "%") end
	if high then high:SetText(maxValue .. "%") end
	local function show(v) if text then text:SetText(v .. "%") end end
	for _, label in pairs({ low = low, high = high, text = text }) do parchmentText(label) end
	local updating = false
	s:SetScript("OnValueChanged", function(_, v)
		v = math.floor(v / step + 0.5) * step
		show(v)
		if not updating then set(v) end
	end)
	s.refresh = function()
		updating = true
		local v = get()
		s:SetValue(v)
		show(v)
		updating = false
	end
	return s
end

-- The page scrolls: the settings screen gets `panel.outer` (a frame holding a stock scroll frame), and everything is
-- built on `panel`, the tall frame inside it. Each builder ends with fitPanel(panel, y) to say how tall the content is.
local function newPanel(globalName, displayName, title, subtitle)
	local outer = CreateFrame("Frame", globalName, UIParent)
	outer.name = displayName
	outer:Hide()
	local scroll = CreateFrame("ScrollFrame", globalName .. "Scroll", outer, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 0, -4)
	scroll:SetPoint("BOTTOMRIGHT", -28, 4)
	local panel = CreateFrame("Frame", nil, scroll)
	panel:SetSize(580, 600)
	scroll:SetScrollChild(panel)
	BAFORoot.Theme.scroll(scroll)
	panel.outer = outer
	panel.refreshers = {}
	local t = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	t:SetPoint("TOPLEFT", 16, -16)
	t:SetText(title)
	BAFORoot.StyleOptionsText(t, true)
	makeText(panel, subtitle, 16, -44)
	outer:SetScript("OnShow", function() for _, r in ipairs(panel.refreshers) do r() end end)
	return panel
end

-- Make the scrolling content as tall as what was built (y is where the last row ended, a negative number).
local function fitPanel(panel, y)
    for _, region in ipairs({panel:GetRegions()}) do
        if region:IsObjectType("FontString") then parchmentText(region) end
    end
	panel:SetHeight(math.max(200, 40 - y))
	return panel
end

local SECTION_TITLE = { self = "Self", party = "Party / Raid", others = "Others" }
local SECTION_CHECK_WIDTH = { self = 110, party = 190, others = 130 }          -- room each checkbox and its label take in the row
local panels = {}                   -- section key -> panel (nil when the class has no such section)

-- A round-ish icon button for the "Set all" rows. `update(count)` shows how many classes have it: lit with a gold
-- edge when all of them do, a dim gold edge and a count when some do, greyed when none do.
local function makeBulkButton(parent, x, y, texture, dimIcon, tipLines, countFn, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(26, 26)
	b:SetPoint("TOPLEFT", x, y)
	local icon = b:CreateTexture(nil, "ARTWORK")
	local backing = b:CreateTexture(nil, "BACKGROUND")
	backing:SetAllPoints()
	backing:SetColorTexture(0.06, 0.07, 0.09, 1)
	icon:SetPoint("TOPLEFT", 3, -3)
	icon:SetPoint("BOTTOMRIGHT", -3, 3)
	icon:SetTexture(texture)
	local edge = b:CreateTexture(nil, "OVERLAY")
	edge:SetPoint("CENTER")
	edge:SetSize(46, 46)
	edge:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	edge:SetBlendMode("ADD")
	local hover = b:CreateTexture(nil, "HIGHLIGHT")
	hover:SetAllPoints()
	hover:SetColorTexture(1, 1, 1, 0.2)
	local count = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	count:SetPoint("BOTTOMRIGHT", 3, -2)
	count:SetTextColor(1, 1, 1)
	count:SetShadowColor(0, 0, 0, 1)
	count:SetShadowOffset(1, -1)
	local countBacking = b:CreateTexture(nil, "OVERLAY")
	countBacking:SetPoint("TOPLEFT", count, -2, 1)
	countBacking:SetPoint("BOTTOMRIGHT", count, 2, -1)
	countBacking:SetColorTexture(0, 0, 0, 0.95)
	count:SetDrawLayer("OVERLAY", 2)
	local total = #ns.TargetClasses
	b.refresh = function()
		local n = countFn()
		local all, some = n == total, n > 0 and n < total
		edge:SetShown(all or some)
		edge:SetVertexColor(1, 0.82, 0, all and 1 or 0.7)
		icon:SetDesaturated(dimIcon and tipLines.title ~= "None" and not (all or some))
		icon:SetAlpha(1)
		countBacking:SetShown(some)
		count:SetText(some and (n .. "/" .. total) or "")
	end
	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", function(self)
		local n = countFn()
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip_SetTitle(GameTooltip, tipLines.title)
		GameTooltip_AddNormalLine(GameTooltip, n == total and tipLines.all or (n > 0 and (n .. " of " .. total .. " classes. " .. tipLines.some) or tipLines.none))
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

-- The "Set all classes" section above a class table: one icon per buff, click to change every class at once.
-- Returns the y below it.
local BLESSING_RANKS = { "1st", "2nd", "3rd", "4th", "5th", "6th" }

local function buildSetAll(panel, sectionKey, y)
	local caster, cfg = WM.caster, WM.db[sectionKey]
	local buttons = {}
	local function refreshAll() for _, b in ipairs(buttons) do b.refresh() end end
	local function clicked() for _, r in ipairs(panel.refreshers) do r() end end
	panel.refreshBulk = refreshAll
	panel.refreshers[#panel.refreshers + 1] = refreshAll

	makeHeader(panel, "Set all classes", 16, y); y = y - 28

	local function addRow(label, make)
		local text = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		text:SetPoint("TOPLEFT", 24, y - 4)
		text:SetText(label)
		local x = 150
		make(function(...) buttons[#buttons + 1] = makeBulkButton(panel, x, y, ...); x = x + 32 end)
		y = y - 32
	end

	if caster.mode == "stack" then
		addRow("Add / remove", function(add)
			for _, o in ipairs(stackOptions(caster, sectionKey)) do
				local buff = caster.buffs[o.value]
				add(ns.SpellIcon(buff), unknownBuff(buff),
					{ title = buff.name, all = "Every class has it. Click to remove it from all.", some = "Click to add it to all.", none = "No class has it. Click to add it to all." },
					function() return ns.StackCount(buff, cfg.stack) end,
					function() ns.SetAllStack(caster, buff, cfg.stack); clicked() end)
			end
		end)
	else
		local function assignRow(label, field)
			addRow(label, function(add)
				local options = assignOptions(caster, sectionKey)
				for _, greater in ipairs({ false, true }) do
					if greater and sectionKey == "others" then break end
					for _, option in ipairs(options) do
						local key = option.value
						local buff = caster.buffs[key]
						if buff and key ~= "OATH_OF_LIGHT" and (buff.greater == true) == greater then
							add(ns.SpellIcon(buff), unknownBuff(buff),
								{ title = buff.name, all = "Every class has it. Click to clear them all.",
								  some = "Click to set every class to this.", none = "Click to give it to all." },
								function() return ns.AssignCount(cfg, field, key) end,
								function() ns.SetAllAssign(cfg, field, key); clicked() end)
						end
					end
					add(SKIP_ICON, false,
						{ title = greater and "None (Greater Blessings)" or "None (Regular Blessings)",
						  none = "Clear only these blessings in this priority row." },
						function() return 0 end,
						function()
							cfg[field] = cfg[field] or {}
							for _, class in ipairs(ns.TargetClasses) do
								local buff = caster.buffs[ns.AssignValue(cfg, field, class)]
								if buff and (buff.greater == true) == greater then cfg[field][class] = "NONE" end
							end
							clicked()
						end)
				end
			end)
		end
		for i, field in ipairs(ns.RankedBlessingFields) do
			if sectionKey == "others" and i > 3 then break end
			assignRow(BLESSING_RANKS[i] .. " choice", field)
		end
	end
	return y - 6
end

-- The "which buffs on which class" table for one section (Party / Raid or Others): one row per target class,
-- alphabetical by displayed name. Assign mode (Paladin): four ranked dropdowns. Stack mode: one dropdown per buff.
-- Returns the y below the table.
local function buildClassTable(panel, sectionKey, y)
	local caster = WM.caster
	local cfg = WM.db[sectionKey]
	local classes = { unpack(ns.TargetClasses) }
	local available = caster.mode == "stack" and stackOptions(caster, sectionKey) or nil
	table.sort(classes, function(a, b) return className(a):lower() < className(b):lower() end)
	if caster.mode == "stack" then
		local titles = WM.classToken == "DRUID" and { "Mark of the Wild", "Thorns" }
			or WM.classToken == "MAGE" and { "Intellect", "Dampen Magic", "Amplify Magic" }
			or { "Fortitude", "Divine Spirit", "Shadow Prot." }
		for i, title in ipairs(titles) do
			if i <= #available then
			local heading = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
			heading:SetPoint("TOPLEFT", 150 + (i - 1) * 130, y + 4)
			heading:SetWidth(125)
			heading:SetJustifyH("CENTER")
			heading:SetText(title)
			end
		end
		y = y - 16
	end
	if caster.mode == "assign" then
		for i, rank in ipairs(BLESSING_RANKS) do
			if sectionKey == "others" and i > 3 then break end
			local heading = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
			heading:SetPoint("TOPLEFT", 150 + (i - 1) * 62, y + 4)
			heading:SetWidth(56)
			heading:SetJustifyH("CENTER")
			heading:SetText(rank)
		end
		y = y - 12
	end
	for row, class in ipairs(classes) do
        if row % 2 == 0 then
            local stripe = panel:CreateTexture(nil, "BACKGROUND")
            stripe:SetPoint("TOPLEFT", 18, y + 3)
            stripe:SetSize(544, 28)
            stripe:SetColorTexture(.17,.17,.19,1)
        end
        local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if color then
            local marker = panel:CreateTexture(nil, "ARTWORK")
            marker:SetPoint("TOPLEFT", 19, y - 4)
            marker:SetSize(3, 16)
            marker:SetColorTexture(color.r, color.g, color.b, 1)
        end
        local text = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		text:SetPoint("TOPLEFT", 28, y - 4)
		text:SetText(className(class))
		local name = "WellMet" .. sectionKey:sub(1, 1):upper() .. sectionKey:sub(2) .. "Class" .. class
		if caster.mode == "stack" then
			for i, option in ipairs(available) do
				local key = option.value
				local buff = caster.buffs[key]
				local own = makeDropdown(panel, name .. key, 125, 150 + (i - 1) * 130, y + 2,
					function() return {
						{ value = key, label = buffLabel(buff), unknown = unknownBuff(buff) },
						{ value = "NONE", label = iconText(SKIP_ICON) .. " None" },
					} end,
					function() return ns.StackEnabled(buff, class, cfg.stack) and key or "NONE" end,
					function(v)
						ns.StackSet(caster, buff, class, v == key, cfg.stack)
						if buff.exclusive then
							for _, refresh in ipairs(panel.refreshers) do refresh() end
						end
						if panel.refreshBulk then panel.refreshBulk() end
					end,
					function(v) return v == "NONE" and "None" or iconText(ns.SpellIcon(buff), unknownBuff(buff)) .. " On" end)
				panel.refreshers[#panel.refreshers + 1] = own.refresh
			end
		else
			for i, field in ipairs(ns.RankedBlessingFields) do
			if sectionKey == "others" and i > 3 then break end
				local rank = field
				local choice = makeDropdown(panel, name .. rank, 56, 150 + (i - 1) * 62, y + 2,
					function() return assignOptions(caster, sectionKey, true) end,
					function()
						local value = ns.AssignValue(cfg, rank, class)
						local buff = caster.buffs[value]
						if sectionKey == "others" and buff and buff.greater then return "NONE" end
						return value
					end,
					function(v) cfg[rank][class] = v; panel.refreshBulk() end,
					function(value) return assignIcon(caster, value) end)
				panel.refreshers[#panel.refreshers + 1] = choice.refresh
			end
		end
		y = y - 30
	end
	return y
end

local function buildRadius(panel, sectionKey, y)
	local text = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	text:SetPoint("TOPLEFT", 24, y - 4)
	text:SetText("Search radius")
	local name = "WellMet" .. sectionKey:sub(1, 1):upper() .. sectionKey:sub(2) .. "Radius"
	local dd = makeDropdown(panel, name, 170, 150, y + 2, RADIUS_OPTIONS,
		function() return WM.db[sectionKey].radius end, function(v) WM.db[sectionKey].radius = v end)
	panel.refreshers[#panel.refreshers + 1] = dd.refresh
	return y - 36
end

local function sectionToggle(panel, key, label)
    local cb = makeCheck(panel, label, function() return WM.db[key].enabled end,
        function(on)
            WM.db[key].enabled = on and true or false
            WM:RefreshStrip()
            BAFORoot.UpdateDisplays()
        end, 20, -76)
    panel.refreshers[#panel.refreshers + 1] = cb.refresh
    if key~="self" then makeButton(panel,"Assignment grid",168,376,-76,function() BAFORoot.OpenGrid(key) end) end
    return -106
end

local function buildSelfPanel(caster, subtitle)
	local panel = newPanel("WellMetSelfPanel", "Self", "Self", subtitle)
	local y = sectionToggle(panel, "self", "Enable self buffs")
	local editing = ns.ActiveSelfSpec()
	local function cfg() return ns.SelfSetup(WM.db, editing) end
	local function refresh()
		for _, update in ipairs(panel.refreshers) do update() end
	end
	local label = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	label:SetPoint("TOPLEFT", 24, y - 4)
	label:SetText("Edit buff setup")
	local specs = {
		{ value = 1, label = "Primary Specialization" },
		{ value = 2, label = "Secondary Specialization" },
	}
	local selector = makeDropdown(panel, "WellMetSelfSpec", 230, 170, y + 2, specs,
		function() return editing end,
		function(slot) editing = slot; refresh() end)
	panel.refreshers[#panel.refreshers + 1] = selector.refresh
	local active = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	active:SetPoint("TOPLEFT", 24, y - 33)
	panel.refreshers[#panel.refreshers + 1] = function()
		active:SetText("Active buff setup: " .. specs[ns.ActiveSelfSpec()].label)
	end
	WM.refreshSelfOptions = function()
		editing = ns.ActiveSelfSpec()
		if panel.outer:IsVisible() then refresh() end
	end
	panel.outer:SetScript("OnShow", WM.refreshSelfOptions)
	y = y - 60

	if #caster.selfCategories > 0 then
		makeHeader(panel, "Your own buffs", 16, y); y = y - 28
	end
	for _, cat in ipairs(caster.selfCategories) do
		local label = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		label:SetPoint("TOPLEFT", 24, y - 4)
		label:SetText(cat.title)
		local dd = makeDropdown(panel, "WellMetSelfCat" .. cat.key, 230, 170, y + 2, function() return selfOptions(caster, cat) end,
			function() return cfg().choice[cat.key] or cat.default end,
			function(v) cfg().choice[cat.key] = v end)
		panel.refreshers[#panel.refreshers + 1] = dd.refresh
		y = y - 30
	end

	if caster.selfOnly then
		makeText(panel, "Weapon imbues apply to your main-hand weapon.", 24, y - 6)
		return fitPanel(panel, y - 30)
	end

	-- the buff this class puts on others, cast on yourself too (a Paladin's blessing, a Mage's Arcane Intellect)
	do
		y = y - 8
		makeHeader(panel, "On yourself", 16, y); y = y - 28
		local class = WM.classToken
		local label = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		label:SetPoint("TOPLEFT", 24, y - 4)
		label:SetText(caster.mode == "stack" and "Buffs" or "")
		local dd
		if (class == "MAGE" or class == "PRIEST" or class == "DRUID") and caster.mode == "stack" then
			-- Keep the existing per-buff saved values and replacement rules.
			label:SetText("")
			for _, key in ipairs(caster.order) do
				local buff = caster.buffs[key]
				local rowLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
				rowLabel:SetPoint("TOPLEFT", 24, y - 4)
				rowLabel:SetText(buff.name)
				local own = makeDropdown(panel, "WellMetSelfOwn" .. key, 230, 220, y + 2,
					function() return {
						{ value = key, label = buffLabel(buff), unknown = unknownBuff(buff) },
						{ value = "NONE", label = iconText(SKIP_ICON) .. " None" },
					} end,
					function() return ns.StackEnabled(buff, class, cfg().stack) and key or "NONE" end,
					function(v)
						ns.StackSet(caster, buff, class, v == key, cfg().stack)
						-- Dampen / Amplify replace one another: refresh both rows immediately.
						for _, refresh in ipairs(panel.refreshers) do refresh() end
					end)
				panel.refreshers[#panel.refreshers + 1] = own.refresh
				y = y - 32
			end
		elseif caster.mode == "stack" then
			dd = makeChecklist(panel, "WellMetSelfOwn", 110, 170, y + 2, function() return stackOptions(caster, "self") end,
				function(key) return ns.StackEnabled(caster.buffs[key], class, cfg().stack) end,
				function(key)
					local buff = caster.buffs[key]
					ns.StackSet(caster, buff, class, not ns.StackEnabled(buff, class, cfg().stack), cfg().stack)
				end,
				function(on)
					if #on == 0 then return "|cff56504anone|r" end
					local parts = {}
					for _, key in ipairs(on) do
						local buff = caster.buffs[key]
						parts[#parts + 1] = iconText(ns.SpellIcon(buff), unknownBuff(buff))
					end
					return table.concat(parts)
				end)
		else
			for rank = 1, 3 do
				local field = ns.RankedBlessingFields[rank]
				makeText(panel, ({ "1st", "2nd", "3rd" })[rank] .. " blessing", 24, y - 4)
				local blessing = makeDropdown(panel, "WellMetSelfBlessing" .. rank, 230, 170, y + 2,
					function() return assignOptions(caster, "self") end,
					function() return ns.AssignValue(cfg(), field, class) end,
					function(value)
						local setup = cfg()
						setup[field] = setup[field] or {}
						setup[field][class] = value
						WM:RefreshStrip()
					end)
				panel.refreshers[#panel.refreshers + 1] = blessing.refresh
				if rank < 3 then y = y - 32 end
			end
		end
		if dd then panel.refreshers[#panel.refreshers + 1] = dd.refresh end
		y = y - 36

		local oath = caster.buffs.OATH_OF_LIGHT
		if oath then
			makeText(panel, oath.name, 24, y - 4)
			local oathDropdown = makeDropdown(panel, "BAFOSelfOath", 170, 170, y + 2,
				function() return {
					{ value = oath.key, label = buffLabel(oath), unknown = unknownBuff(oath) },
					{ value = "NONE", label = iconText(SKIP_ICON) .. " None" },
				} end,
				function() return cfg().choice.OATH_OF_LIGHT or "NONE" end,
				function(value) cfg().choice.OATH_OF_LIGHT = value; WM:RefreshStrip() end)
			panel.refreshers[#panel.refreshers + 1] = oathDropdown.refresh
			y = y - 36
		end
	end

	return fitPanel(panel, y)
end

local function buildPartyPanel(caster)
	local panel = newPanel("WellMetPartyPanel", "Party / Raid", "Party / Raid",
		"Buffs for the people in your group. Each section has its own choices, so this table can differ from Others.")
	local y = sectionToggle(panel, "party", "Enable party and raid buffs")
	y = buildRadius(panel, "party", y)
	if caster.buffs.OATH_OF_LIGHT then
		makeText(panel, "Oath of Light recipient", 24, y - 4)
		local dd = makeDropdown(panel, "BAFOPartyOathRecipient", 170, 170, y + 2,
			function() return {
				{ value = "normal", label = "Use buff settings" },
				{ value = "focus", label = "Focus" },
			} end,
			function() return WM.db.party.oathFocus and "focus" or "normal" end,
			function(value)
				WM.db.party.oathFocus = value == "focus"
				WM:RefreshStrip()
			end)
		panel.refreshers[#panel.refreshers + 1] = dd.refresh
		y = y - 34
		makeText(panel, "For Focus, target a party or raid member and type /focus.", 24, y)
		y = y - 28
	end
	y = buildSetAll(panel, "party", y)
	local ranked = caster.mode == "assign"
	makeHeader(panel, ranked and "Which blessings on which class, in order" or caster.title, 16, y); y = y - 28
	if ranked then
		makeText(panel, "Casts the first learned blessing the target is missing. Keeps or refreshes your own.", 24, y)
		y = y - 22
	end
	return fitPanel(panel, buildClassTable(panel, "party", y))
end

local function buildOthersPanel(caster)
	local panel = newPanel("WellMetOthersPanel", "Others", "Others",
		"Buff friendly players outside your group. Use the Buff Helper key to scan nearby friendly nameplates.")
	local y = sectionToggle(panel, "others", "Enable buffing others")
	y = buildRadius(panel, "others", y)

	local npStatus = makeText(panel, "", 24, y)
	y = y - 20
	local npButton = makeButton(panel, "Turn on friendly nameplates", 200, 24, y, function()
		if InCombatLockdown() then npStatus:SetText("Change this after combat."); return end
		SetCVar("nameplateShowFriendlyPlayers", 1)
		for _, r in ipairs(panel.refreshers) do r() end
	end)
	panel.refreshers[#panel.refreshers + 1] = function()
		local on = ns.Discovery.NameplatesOn()
		npStatus:SetText("Friendly player nameplates: " .. (on == nil and "unknown" or (on and "ON" or "OFF - you can still buff your current friendly target")))
		npButton:SetShown(on == false)
	end
	y = y - 40
	y = buildSetAll(panel, "others", y)
	local ranked = caster.mode == "assign"
	makeHeader(panel, ranked and "Which blessings on which class, in order" or caster.title, 16, y); y = y - 28
	if ranked then
		makeText(panel, "Casts the first learned blessing the target is missing. Keeps or refreshes your own.", 24, y)
		y = y - 22
	end
	return fitPanel(panel, buildClassTable(panel, "others", y))
end

local function buildMainPanel(subs)
	local panel = newPanel("WellMetOptionsPanel", "Buff Around and Find Out", "Buff Helper",
		"Configure your buff key and which recipients you want to maintain.")
	local y = -76

	makeHeader(panel, "Key", 16, y); y = y - 28
	local keyLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	keyLabel:SetPoint("TOPLEFT", 24, y - 4)
	makeButton(panel, "Open Key Bindings", 150, 190, y, function() WM:OpenKeyBindings() end)
	panel.refreshers[#panel.refreshers + 1] = function()
		local k1, k2 = GetBindingKey(ns.CLICK_ACTION)
		keyLabel:SetText("Key: " .. (k1 and (k1 .. (k2 and (", " .. k2) or "")) or "not set"))
	end
	y = y - 40

	makeHeader(panel, "Sections", 16, y); y = y - 24
	makeText(panel, "Tick a section to enable buffing. You can edit any section while it is off.", 24, y)
	y = y - 30
	-- the section checkboxes sit side by side in one row
	local x = 20
	for _, sectionKey in ipairs(ns.SECTIONS) do
		if sectionKey == "self" or not WM.caster.selfOnly then
			local cb = makeCheck(panel, SECTION_TITLE[sectionKey], function() return WM.db[sectionKey].enabled end,
				function(v)
					WM.db[sectionKey].enabled = v and true or false
					WM:RefreshStrip()
                    BAFORoot.UpdateDisplays()
				end, x, y, "WellMetShow" .. sectionKey:sub(1, 1):upper() .. sectionKey:sub(2))
			panel.refreshers[#panel.refreshers + 1] = cb.refresh
			x = x + SECTION_CHECK_WIDTH[sectionKey]
		end
	end
	y = y - 40

	makeHeader(panel, "General", 16, y); y = y - 28
	local function check(label, get, set)
		local cb = makeCheck(panel, label, get, set, 20, y)
		panel.refreshers[#panel.refreshers + 1] = cb.refresh
		y = y - 26
	end
	check("Skip PvP-Flagged Players", function() return WM.db.skipPvP ~= false end,
		function(v) WM.db.skipPvP = v and true or false end)
	check("Allow casting while mounted (dismounts you)", function() return WM.db.allowMounted end, function(v) WM.db.allowMounted = v and true or false end)
	check("Show the minimap button", function() return not WM.db.minimap.hide end,
		function(v) WM.db.minimap.hide = not v; if WM.minimap then WM.minimap:SetShown(v) end end)
	y = y - 6
	-- Debug records the log and shows why a press did nothing. The button shows the state and flips it.
	local debugButton
	debugButton = makeButton(panel, "", 110, 24, y, function()
		WM:ToggleDebug()
		debugButton:SetText(WM.db.debug and "Debug: On" or "Debug: Off")
	end, "WellMetDebugButton")
	panel.refreshers[#panel.refreshers + 1] = function() debugButton:SetText(WM.db.debug and "Debug: On" or "Debug: Off") end
	makeButton(panel, "Open log", 110, 142, y, function() WM:ShowLog() end, "WellMetLogButton")
	makeButton(panel, "Create macro", 130, 274, y, function() WM:CreateMacro() end, "WellMetMacroButton")
	y = y - 30
	makeText(panel, "Debug records a log you can copy and shows why a press did nothing.", 24, y)
	y = y - 20
	makeText(panel, "Create macro puts a /click WellMetCast macro on your cursor: click an action bar slot. It buffs you and your group, "
		.. "not strangers (the game won't run that from inside a macro), so strangers need the key.", 24, y)
	return fitPanel(panel, y - 40)
end

-- a checkbox row that adds itself to the panel's refreshers; returns a function that places the next one
local function checkRows(panel, y)
	return function(label, get, set)
		local cb = makeCheck(panel, label, get, set, 20, y)
		panel.refreshers[#panel.refreshers + 1] = cb.refresh
		y = y - 26
		return y
	end
end

-- who gets buffed first, and when a buff that is running out is recast
local function buildPriorityPanel()
	local panel = newPanel("WellMetPriorityPanel", "Priority", "Priority",
		"Who the key picks next: whoever just buffed you, then anyone missing a buff, then buffs that are running out.")
	local y = -76
	local row
	makeHeader(panel, "Buff back first", 16, y); y = y - 28
	row = checkRows(panel, y)
	y = row("Buff back first: whoever just buffed you (last 10 seconds)", function() return WM.db.buffBack.enabled end,
		function(v) WM.db.buffBack.enabled = v and true or false; WM:ApplyBuffBack() end)
	makeText(panel, "When another player puts a new buff on you, a key press in the next 10 seconds buffs them first, if they need one.", 24, y)
	y = y - 40

	makeHeader(panel, "Refresh running-out buffs", 16, y); y = y - 28
	row = checkRows(panel, y)
	y = row("Rebuff people whose buff is nearly gone", function() return WM.db.refresh.enabled end,
		function(v) WM.db.refresh.enabled = v and true or false end)
	makeText(panel, "Anyone missing a buff comes first. After that the key refreshes buffs that have this much of their time left or less:", 24, y)
	y = y - 30
	local slider = makeSlider(panel, "WellMetRefreshSlider", 24, y, 10, 90, 10,
		function() return WM.db.refresh.percent end, function(v) WM.db.refresh.percent = v end)
	panel.refreshers[#panel.refreshers + 1] = slider.refresh
	y = y - 40
	makeText(panel, "A Paladin refreshes only his own blessings on you and your group, but anyone's on strangers (Others).", 24, y)
	return fitPanel(panel, y - 20)
end

-- the reminder icons and the chat requests
local function buildGroupToolsPanel()
	local panel = newPanel("WellMetGroupToolsPanel", "Group tools", "Group tools",
		"The Self / Group reminder icons, and buff requests from party and raid chat.")
	local y = -76
	makeHeader(panel, "Buff reminder", 16, y); y = y - 28
	local row = checkRows(panel, y)
	y = row("Show UI buff reminder (Self and Group icons)", function() return WM.db.strip.enabled end,
		function(v) WM.db.strip.enabled = v and true or false; WM:ApplyStrip() end)
	row = checkRows(panel, y)
	y = row("Show only when a buff is missing", function() return WM.db.strip.onlyWhenMissing end,
		function(v) WM.db.strip.onlyWhenMissing = v and true or false; WM:RefreshStrip() end)
	makeButton(panel, "Reset position", 130, 24, y, function() WM:ResetStripPosition() end, "WellMetStripResetButton")
	makeButton(panel, "Style and preview", 172, 164, y, function() BAFORoot.OpenOptionsWindow("reminders") end)

	if WM.caster.selfOnly then return fitPanel(panel, y - 30) end
	y = y - 44
	makeHeader(panel, "Buff requests", 16, y); y = y - 28
	row = checkRows(panel, y)
	y = row("Listen for buff requests", function() return WM.db.requests.enabled end,
		function(v) WM.db.requests.enabled = v and true or false; WM:ApplyRequests() end)
	makeText(panel, "Players say !" .. WM.caster.buffs[WM.caster.order[1]].tags[1] .. ", !none or !default in party / raid chat or whisper you, and the key buffs them with that "
		.. "instead of their class default. Remembered until they change it or you clear it. Chat is hidden during encounters, Mythic+ and PvP, so "
		.. "new requests only arrive outside them.", 24, y)
	y = y - 50
	makeButton(panel, "Announce to group", 150, 24, y, function() WM:Announce() end, "WellMetAnnounceButton")
	makeButton(panel, "Clear requests", 130, 182, y, function() WM:ClearRequests() end, "WellMetClearRequestsButton")
	local countText = makeText(panel, "", 322, y - 5)
	panel.refreshers[#panel.refreshers + 1] = function()
		countText:SetText(ns.Requests.Count(ns.Requests.List()) .. " saved")
	end
	return fitPanel(panel, y)
end

local function buildBuffEmotesPanel()
	local panel = newPanel("WellMetBuffEmotesPanel", "Buff Emotes", "Buff Emotes",
		"Use an emote toward the player you successfully buff with BAFO.")
	local cb = makeCheck(panel, "Enable Emotes", function() return WM.db.emotes.enabled end,
		function(v) WM.db.emotes.enabled = v and true or false end, 20, -76)
	panel.refreshers[#panel.refreshers + 1] = cb.refresh
	for i, audience in ipairs({ { "party", "Party / Raid" }, { "others", "Others" } }) do
		local key = audience[1]
		local toggle = makeCheck(panel, audience[2], function() return WM.db.emotes[key] ~= false end,
			function(value) WM.db.emotes[key] = value and true or false end, 20 + (i - 1) * 170, -101)
		panel.refreshers[#panel.refreshers + 1] = toggle.refresh
	end
	makeHeader(panel, "Select Emotes", 16, -134)
	local box = CreateFrame("Frame", nil, panel, "BackdropTemplate")
	box:SetPoint("TOPLEFT", 16, -152)
	box:SetSize(568, 118)
	BAFORoot.Theme.paint(box,"field")
	for i, emote in ipairs(ns.BuffEmotes) do
		local token = emote[1]
		local choice = makeCheck(panel, emote[2], function() return WM.db.emotes.selected[token] end,
			function(v) WM.db.emotes.selected[token] = v and true or false end,
			26 + ((i - 1) % 4) * 140, -164 - math.floor((i - 1) / 4) * 32)
		panel.refreshers[#panel.refreshers + 1] = choice.refresh
	end
	makeText(panel, "Select one for a fixed emote, or several to pick one at random after each buff.", 24, -286)
	makeText(panel, "No emote is used for self buffs, failed casts, or when nothing is selected.", 24, -312)
	return fitPanel(panel, -346)
end

local function buildBlessingsPanel()
	local panel = newPanel("BAFOBlessingsPanel", "Blessings", "Blessings",
		"Choose the Blessings your BAFO buff key maintains for each type of recipient.")
	for index, sectionKey in ipairs(ns.SECTIONS) do
		makeButton(panel, SECTION_TITLE[sectionKey], 150, 24, -76 - (index - 1) * 34,
			function() WM:OpenOptions(sectionKey) end, "BAFOBlessings" .. sectionKey)
	end
	return fitPanel(panel, -180)
end

function WM:CreateOptions()
    local caster = WM.caster
    local function addPage(id, label, order, builder, visible)
        return BAFORoot.AddOptionsPage(id, label, order, function()
            local panel = builder()
            panels[id] = panel
            if id == "helper" then WM.optionsPanel = panel end
            return panel.outer
        end, visible)
    end
    WM.optionsCategory = addPage("helper", "Buff Helper", 10, buildMainPanel)
    WM.optionsExtra = {
        priority = addPage("priority", "Priority", 11, buildPriorityPanel),
        tools = addPage("tools", "Group tools", 12, buildGroupToolsPanel),
        emotes = addPage("emotes", "Buff Emotes", 13, buildBuffEmotesPanel),
    }
    if WM.classToken == "PALADIN" then
        WM.optionsExtra.blessings = addPage("blessings", "Blessings", 14, buildBlessingsPanel)
    end
    local builders = {
        self = function()
            return buildSelfPanel(caster, "Choose which buffs BAFO maintains on you.")
        end,
        party = function() return buildPartyPanel(caster) end,
        others = function() return buildOthersPanel(caster) end,
    }
    WM.optionsSub = {}
    for index, sectionKey in ipairs(ns.SECTIONS) do
        local key = sectionKey
        if key == "self" or not caster.selfOnly then
            WM.optionsSub[key] = addPage(key, SECTION_TITLE[key], 14 + index, builders[key])
        end
    end
    WM.optionsPanels = panels
    WM.refreshOptions = function()
        -- Hidden pages read current settings when they are next shown.
        for _, panel in pairs(panels) do
            if panel.outer:IsVisible() then
                for _, refresh in ipairs(panel.refreshers) do refresh() end
            end
        end
    end
    WM:ApplySectionVisibility()
end

-- Open Blizzard's Key Bindings screen with its search box filled in so only WellMet's binding is listed. The
-- search matches single words against binding NAMES (not section headers), and ours contains "WellMet"
-- (Core/Cast.lua), which nothing else does. The box is filled a moment after the screen opens, because
-- opening clears it.
local STEP = 0.1
function WM:OpenKeyBindings()
	if InCombatLockdown() then return end
	BAFOOptionsWindow:Hide()
	Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID)
	C_Timer.After(STEP, function()
        if not InCombatLockdown() and SettingsPanel and SettingsPanel:IsShown() and SettingsPanel.SearchBox then
            SettingsPanel.SearchBox:SetText(BINDING_HEADER_WELLMET)
        end
    end)
end

function WM:ApplySectionVisibility()
	BAFORoot.RefreshOptionsNavigation()
end

-- Opening an assignment page never changes its enabled state.
function WM:OpenOptions(sectionKey)
	local category = WM.optionsCategory
	if sectionKey and WM.optionsExtra and WM.optionsExtra[sectionKey] then
		category = WM.optionsExtra[sectionKey]
	elseif sectionKey and WM.optionsSub[sectionKey] then
		category = WM.optionsSub[sectionKey]
	end
	BAFORoot.OpenOptionsWindow(category)
end

end)(BAFOAddon, BAFORoot.WellMet)
