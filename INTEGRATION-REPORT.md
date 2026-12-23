# BAFO 1.0.6 integration report

Version 1.0.6 adds secure post-hooks at the ElvUI module entry points confirmed
in the supplied source: Auras:SetTooltip, Tooltip:SetUnitAura,
Tooltip:SetUnitAuraByAuraInstanceID and oUF:SetTooltipByAuraInstanceID.
It retries installation at login/entering world, without installing duplicate hooks.
The callbacks use explicit unit/index/instance arguments and the existing verified
caster lookup, not tooltip text scraping or guessed self-casts. /nbwd status now
identifies BAFO 1.0.6 and reports installed setter hooks, installed ElvUI hooks and
ElvUI callback counts. Simulated late initialization and both aura-bar/unit-frame
entry paths pass, including rejection of other units. Live behavior is unverified;
the previous build was confirmed installed but its lower-level callbacks did not
fire in the user's client, so this is a new integration route plus diagnostics.

Version 1.0.5 was checked against all three user-supplied ElvUI archives.
ElvUI/Game/Shared/Modules/Auras/Auras.lua, A:SetTooltip, calls
GameTooltip:SetUnitAura(unit, index, filter). ElvUI_Libraries/Game/Shared/oUF/auraskip.lua,
oUF:SetTooltipByAuraInstanceID, calls SetUnitBuffByAuraInstanceID or
SetUnitDebuffByAuraInstanceID, falling back to indexed setters. The earlier
assumption that this setup uses a separate custom tooltip was incorrect.
ElvUI's own Tooltip.lua also uses secure post-hooks on these setters.

BAFO now adds secure post-hooks on the available GameTooltip aura/buff/debuff
setters, including instance-ID variants, without replacing ElvUI's methods.
The exact method arguments resolve the player's aura even if the data callback
does not run. Other players' auras and forbidden tooltips are skipped. Caster
identity still requires a readable sourceUnit or the existing aura-instance cache.
An OnTooltipCleared marker prevents double insertion when both routes run;
the direct hook calls Show to update tooltip dimensions after adding its line.
Mock tests cover both ElvUI call paths without a data callback, duplicate
suppression, clear/rebuild, non-player rejection and forbidden-tooltip rejection.
The ElvUI code was inspected, not executed as a complete live UI, and none of it
is included in BAFO. In-game verification remains required.

Version 1.0.4 removes the original caster-tooltip module's blanket rejection of
custom tooltip frames. It reads GetProcessingTooltipInfo getterName/getterArgs
(defined in the pinned Forever TooltipDataHandler.lua) to resolve the actual
player aura by index or aura instance ID. Non-player units and unreadable or
unknown custom contexts are skipped, rather than borrowing a same-spell caster
from the player's cache. The original GameTooltip spell-match fallback remains
when getter context is unavailable. Self-casts use the same verified sourceUnit
lookup as other casts; no self-caster name is fabricated. Mock checks cover custom
frames, duplicate spell IDs, instance cache reuse and non-player rejection.
This addresses a concrete compatibility restriction, but the user's installed
ElvUI tooltip route and live aura source availability still require in-game testing.
Custom tooltips constructed as plain spell tooltips rather than UnitAura data are
not handled by this change. If unresolved, /nbwd scan, hover, /nbwd status and
/nbwd last distinguish a missing tooltip callback from unavailable caster data.

Version 1.0.3 uses the user's supplied BAFO artwork for both the AddOns-list icon
and minimap button. The full square image is resized to 256 x 256 and stored as
an uncompressed 24-bit RGB TGA at Media/BAFO-Icon.tga. Both manifests and the
minimap texture refer to that same bundled asset. No gameplay or settings change.

Version 1.0.2 creates a single shared top-level Settings category with an overview
and navigation buttons. Both modules use that same cached category; Buff Helper,
Thanks & Alerts and their section pages are direct children, respecting AceConfig's
single-level subcategory limitation. The Buff Helper's section visibility and
original command openers still target their own pages. The root is created on
demand, so registration works even on classes without Buff Helper support.
Bare /bafo opens the shared overview, while /bafo help retains command guidance.
An offline regression check verifies shared-root reuse, thank-you child registration,
the absence of a separate Buff Helper root registration, and /bafo routing.

Version 1.0.1 corrects the visible branding left in 1.0.0: the minimap tooltip,
startup prefix/message, buff settings category, binding display labels, reminder
tooltip, debug window/report, request announcement and aura diagnostic prefix now
use Buff Around and Find Out or BAFO. TFTB's settings and announcement label use
BAFO branding. A stock buff icon replaces the visible WM minimap artwork; original
assets and credits remain bundled. Internal globals, database keys, macro bodies,
binding action IDs and command aliases retain their original names for compatibility.
Existing BAFO users replace the addon folder only and need no settings migration.

Inputs: NewBuffWhoDis(3).zip (1.0.0), TFTB(3).zip (2026.10.08.A), WellMet(5).zip (1.2.2). Each declares interface 16001. All supplied source, assets, documentation and original manifests are retained under Modules. SOURCE-HASHES.json records the extracted originals before modification.

## Resolved integration conflicts

- **Shared addon namespace:** WoW passes one private namespace to every loaded BAFO chunk. Each original non-library Lua file is wrapped in a function receiving a separate module namespace and the actual addon name BAFO. This preserves original chunk-local scope, varargs, early returns and closures. Libraries remain unmodified and use LibStub's standard version negotiation, including when ElvUI shares Ace libraries.
- **Load order and lifecycle:** BAFO loads every entry of each original Camelot manifest in its original order. WellMet sees ADDON_LOADED for BAFO and initializes its database normally. TFTB still initializes on PLAYER_LOGIN. No custom event multiplexer replaces either original dispatcher.
- **Assets:** The minimap and root addon icon use a stock buff texture in 1.0.1; the original minimap asset remains bundled. TFTB's dynamic sound directory points into BAFO/Modules. Other stock textures and nested library XML paths stay unchanged.
- **Metadata:** BAFO declares X-Flavor Camelot so TFTB does not mistake Forever's Mainline project ID for Retail. Separate metadata retains each module's original version reporting. Both BAFO_Camelot.toc and the identical BAFO.toc fallback are supplied; the client selects one manifest, not both.
- **Localization identity:** TFTB locales register under the hard-coded AceLocale key TFTB. Its data lookup explicitly retains that key instead of looking up BAFO, preventing a missing-locale load error after renaming.
- **Bindings and public API:** WellMet's automatic root Bindings.xml is copied to BAFO's root. WellMetCast, original binding action IDs, macros and slash commands remain intact. Display labels are branded as BAFO in 1.0.1. BAFO adds a help/router command. Original globals are retained for compatibility; disable the standalone originals to avoid duplicate frames and command handlers.
- **Saved settings:** WellMetDB and TFTBDB keep their original names and formats. BAFO declares both; WoW now persists them in BAFO.lua. The optional offline migration helper copies existing account-level settings verbatim without executing Lua or modifying the original files. It refuses to overwrite an existing BAFO.lua. NewBuffWhoDis's session-only cache/debug counters remain session-only.

## ElvUI assessment

OptionalDeps ElvUI requests load order when enabled without requiring ElvUI. No ElvUI frames, skins, action bars or scripts are replaced. The caster module keeps its additive UnitAura data post-call and, as of 1.0.5, observes the direct GameTooltip setter paths confirmed in the supplied ElvUI source. The original GameTooltip-only data-callback restriction was removed in 1.0.4; neither change fabricates caster identities. Tooltip appearance and square/minimap button layout remain unverified in-game. WellMet's original minimap positioning is retained; /wellmet remains an alternative route to settings. Friendly-player nameplates and secure key casting depend on the actual client and settings. Source inspection and mocked execution do not certify live ElvUI compatibility.

## Behavior deliberately retained

No combined praise/buff-back policy is added: TFTB's thank-you cooldowns and WellMet's return-buff prioritization remain independent. NewBuffWhoDis only observes auras/tooltips. WellMet supports only Paladin, Mage, Druid and Priest; other classes intentionally return early. The original TFTB Camelot manifest omits Features/Peer-Pressure.lua and Options/Options-Peer-Pressure.lua even though files and setup checks exist. BAFO keeps those files but does not activate them. Defaults, profiles, chat messages, spell tables and feature limits are preserved, including any pre-existing defects. See each original README for upstream claims and limitations.

## Verification scope

The user-designated source of truth, [Gethe/wow-ui-source, forever branch](https://github.com/Gethe/wow-ui-source/tree/forever), was checked at commit `735496de78ebd30ce816a0637982c556987f258c` on 2026-10-15. `Blizzard_APIDocumentationGenerated/UnitAuraDocumentation.lua` defines C_UnitAuras.GetAuraDataByIndex with unit/index/filter arguments, nullable AuraData, and aura-access/secret restrictions. `TooltipInfoSharedDocumentation.lua` defines TooltipDataType.UnitAura (7). `Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua` provides AddTooltipPostCall and SetUnitAura routes. `AddOnsDocumentation.lua` documents C_AddOns.GetAddOnMetadata and the addon private table passed as the second chunk argument. `Blizzard_FrameXML/SecureTemplates.xml` and `.lua` define SecureActionButtonTemplate and its key-down/key-up handling. These support the retained integration points; they do not prove dynamic targeting or unrestricted aura access. No Blizzard source is redistributed in this ZIP. The checked commit is a branch snapshot, not proof that the user's installed 1.60.1 build exactly matches it. The earlier structural binding check verifies BAFO packaging; automatic addon Bindings.xml loading was not independently proven by these selected source files.

See VALIDATION.txt for the actual offline check results. Offline checks cannot prove game API availability, secret-value handling, combat permissions/taint, live cast selection, server chat throttling, localization correctness, sound output, UI layout, ElvUI tooltip behavior or real persistence. Use INSTALL-AND-TEST.txt for the required in-game acceptance pass. The ZIP is an installable integration candidate, not an in-game certified release.

## Attributions

See THIRD-PARTY-NOTICES.txt and Licenses. NewBuffWhoDis is credited to DairyManilow and distributed with the owner-authorized MIT notice added on 2026-10-19. BAFO's owner confirmed ownership of its product icon. Other original module notices remain retained. Earlier validation results above are historical and were not rerun by this documentation update.

