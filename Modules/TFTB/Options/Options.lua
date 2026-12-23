-- BAFO: isolate original module namespace; original source follows.
local BAFOAddon, BAFORoot = ...
(function(...)
local _, ns = ...
local L = ns.L

--------------------------------------------------------------------------------
-- Registration
--------------------------------------------------------------------------------

function ns.RegisterOptionsPanels()
	local AceConfig = LibStub("AceConfig-3.0")
	local AceConfigDialog = LibStub("AceConfigDialog-3.0")
	local registry = ns.OPTIONS_REGISTRY
	local themedApps = {}
	for _, appName in pairs(registry) do themedApps[appName] = true end

	local function styleButtons(widget)
		BAFORoot.Theme.ace(widget)
		if widget.type == "Button" and not widget.bafoButtonStyled then
			local frame = widget.frame
			local highlight = frame:GetHighlightTexture()
			local onRelease = widget.OnRelease
            local normalFont = frame:GetNormalFontObject()
            local highlightFont = frame:GetHighlightFontObject()
            local disabledFont = frame:GetDisabledFontObject()
			BAFORoot.StyleButton(frame)
			widget.bafoButtonStyled = true
			-- AceGUI can lend this widget to another addon after release.
			widget.OnRelease = function(self)
				BAFORoot.UnstyleButton(frame)
				frame:SetHighlightTexture(highlight)
                if normalFont then frame:SetNormalFontObject(normalFont) end
                if highlightFont then frame:SetHighlightFontObject(highlightFont) end
                if disabledFont then frame:SetDisabledFontObject(disabledFont) end
				self.bafoButtonStyled = nil
				self.OnRelease = onRelease
				if onRelease then onRelease(self) end
			end
		end
		if widget.children then
			for _, child in ipairs(widget.children) do styleButtons(child) end
		end
	end

	hooksecurefunc(AceConfigDialog, "Open", function(dialog, appName, container)
		if not themedApps[appName] then return end
		local widget = type(container) == "table" and container or dialog.OpenFrames[appName]
		if widget then styleButtons(widget) end
	end)
	local AceGUI = LibStub("AceGUI-3.0")
	local order = 30
	local function addPage(appName, label)
		order = order + 1
		BAFORoot.AddOptionsPage(appName, label, order, function(parent)
			-- BAFO owns page visibility. Keep AceGUI's container inside that page
			-- so its panel callbacks and pooled children cannot drive tab changes.
			local page = CreateFrame("Frame", nil, parent)
			page:Hide()
			local widget = AceGUI:Create("BlizOptionsGroup")
			widget.frame:SetParent(page)
			widget.frame:ClearAllPoints()
			widget.frame:SetAllPoints(page)
			widget.frame:Show()
			widget:SetUserData("appName", appName)
			-- AceConfigDialog uses this index to refresh visible embedded pages
			-- when the registry changes (for example after a profile switch).
			AceConfigDialog.BlizOptions[appName] = AceConfigDialog.BlizOptions[appName] or {}
			AceConfigDialog.BlizOptions[appName][appName] = widget
			page:SetScript("OnShow", function()
				AceConfigDialog:Open(appName, widget)
			end)
			-- Let the current click finish before releasing pooled controls.
			-- A rapid reopen must keep the newly populated page intact.
			local pending = false
			local function releaseHidden()
				pending = false
				if not page:IsVisible() then widget:ReleaseChildren() end
			end
			page:SetScript("OnHide", function()
				if not pending then
					pending = true
					C_Timer.After(0, releaseHidden)
				end
			end)
			return page
		end, nil, true)
	end

	-- Static options are built once on first request. Dynamic lists below
	-- still rebuild when the registry requests a refresh.
	local function lazy(builder)
		local options
		return function()
			if not options then options = builder() end
			return options
		end
	end
	AceConfig:RegisterOptionsTable(registry.General, lazy(ns.BuildGeneralOptions))
	addPage(registry.General, "Thanks & Alerts")
	ns.optionsRegistered = true

	if ns.BuildStrangersOptions then
		AceConfig:RegisterOptionsTable(registry.StrangerBuffs, lazy(ns.BuildStrangersOptions))
		addPage(registry.StrangerBuffs, L["TAB_STRANGERS"])
	end

	if ns.BuildTeammatesOptions then
		-- Registered as a function (not a prebuilt table) so the tracked list is
		-- rebuilt and re-sorted on open, once lazily-loaded item names are cached.
		AceConfig:RegisterOptionsTable(registry.TeammateBuffs, ns.BuildTeammatesOptions)
		addPage(registry.TeammateBuffs, L["TAB_TEAMMATES"])
	end

	if ns.BuildGoodNewsOptions then
		AceConfig:RegisterOptionsTable(registry.SendGoodNews, ns.BuildGoodNewsOptions)
		addPage(registry.SendGoodNews, L["TAB_GOOD_NEWS"])
	end

	if ns.BuildServicesOptions then
		AceConfig:RegisterOptionsTable(registry.ServiceAlerts, ns.BuildServicesOptions)
		addPage(registry.ServiceAlerts, L["TAB_SERVICES"])
	end

	if ns.BuildPeerPressureOptions then
		AceConfig:RegisterOptionsTable(registry.PeerPressure, ns.BuildPeerPressureOptions)
		addPage(registry.PeerPressure, L["TAB_PEER_PRESSURE"])
	end

	if ns.BuildThankYouButtonOptions then
		AceConfig:RegisterOptionsTable(registry.ThankYouButton, lazy(ns.BuildThankYouButtonOptions))
		addPage(registry.ThankYouButton, L["TAB_THANK_YOU_BUTTON"])
	end

	-- Profiles registers second-to-last, directly above Diagnostic Tools. Its
	-- display name comes already localized from AceDBOptions-3.0.
	if ns.BuildProfilesOptions then
		local profilesOptions = ns.BuildProfilesOptions()
		AceConfig:RegisterOptionsTable(registry.Profiles, profilesOptions)
		addPage(registry.Profiles, profilesOptions.name)
	end

	-- Diagnostic Tools registers last so it sits at the bottom of the tree.
	if ns.BuildDiagnosticsOptions then
		-- Registered as the builder, so every repaint rebuilds it and the enable
		-- gate can leave the tabs out of the table while it is off.
		AceConfig:RegisterOptionsTable(registry.Diagnostics, ns.BuildDiagnosticsOptions)
		addPage(registry.Diagnostics, ns.DiagnosticsStrings.TAB)
	end

	SLASH_TFTB1 = "/tftb"
	SlashCmdList.TFTB = function()
		ns:OpenOptionsPanel()
	end
end

function ns:OpenOptionsPanel()
	-- Combat first: the Settings panel is protected there, so every route below is blocked.
	if InCombatLockdown() then
		ns:PrintMessage(L["CHAT_OPTIONS_IN_COMBAT"])
		return
	end

	if ns.optionsRegistered then
		BAFORoot.OpenOptionsWindow(ns.OPTIONS_REGISTRY.General)
	end
end

--------------------------------------------------------------------------------
-- Slash Commands (/thankyou .. /thankyou5)
--------------------------------------------------------------------------------

--[[
    One command per Thank You button, generated from the same list the macros and
    the options sections come from. The command TEXT is what users and their
    existing macros type, and button 1's is unchanged; only the internal
    SlashCmdList key is namespaced, which nothing outside this file reads.
]]
for index, button in ipairs(ns.Data.THANK_YOU_BUTTONS) do
	local key = "TFTB_THANKYOU" .. index
	_G["SLASH_" .. key .. "1"] = button.command
	SlashCmdList[key] = function()
		if ns.RunThankYou then
			ns.RunThankYou(button)
		end
	end
end

end)(BAFOAddon, BAFORoot.TFTB)
