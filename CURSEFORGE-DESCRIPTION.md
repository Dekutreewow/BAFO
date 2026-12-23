# Buff Around and Find Out (BAFO) 11.0.0

BAFO combines buff-caster tooltips, buff assistance, and thank-you/alert features
for World of Warcraft: Forever (interface 16001). It integrates and modifies
existing addons; those original features remain credited to their projects.

## New in 11.0.0

Try **/bafo home** for the Buff Command Center or **/bafo setup** for five-step setup. Compare and restore loadouts, associate verified enchant IDs with supplies, customize individual panels and review alert history.

See the [11.0 player guide](GUIDE-11.0.0.md) and [release notes](CHANGELOG-11.0.0.txt).

## Features from 10.0.0

**/bafo loadouts** saves personal tracking and supplies. **/bafo poisons** remembers your preferred temporary enhancements. **/bafo hudstyle** sets solo, party and raid layouts. See **/bafo shopping**, **/bafo pull**, **/bafo themes** and **/bafo summary** for the new planning and personalization tools.

Read the [10.0 player guide](GUIDE-10.0.0.md) and [release notes](CHANGELOG-10.0.0.txt).

## Features from 9.0.0

Open **/bafo home** to enable recommended tracking or edit an existing timer. Use **/bafo supplies** to choose bag items and **/bafo effects** to preview, test or copy reminder settings. The Fit button adapts the window to your screen.

See the [9.0 player guide](GUIDE-9.0.0.md) and [release notes](CHANGELOG-9.0.0.txt).

## Features from 8.0.0

Start with **/bafo setup** or open **/bafo preferences**. The redesigned dashboard separates unreadable buffs from known gaps. **/bafo alerts** shows all warnings, including shortages.

- **/bafo rules** adds staged reminders, snoozing and situational controls.
- **/bafo effects** configures timer groups, ordering, color and text size.
- **/bafo supplies** tracks inventory minimums and prepares a shopping list.
- **/bafo batch** previews group assignment edits. **/bafo why** explains skips.
- **/bafo etiquette** configures optional thank-you pools and Do Not Disturb.
- **/bafo performance** shows timings and prepares a sanitized diagnostic report.

Read the [8.0 player guide](GUIDE-8.0.0.md) and [release notes](CHANGELOG-8.0.0.txt). Purchases and casting remain manual. Optional party replies start disabled.

## Features from 7.0.0

- **/bafo** opens customizable panels with readiness, warnings and weapon status.
- **/bafo library** searches buffs, favorites and class suggestions.
- **/bafo weapons** configures both hands, charge alerts and consumable counts.
- **/bafo panels** separates weapons from other floating timers.
- **/bafo raidplan** shows a class-colored roster and suggested assignments.
- **/bafo sections** transfers selected settings. **/bafo help7** searches help.

See the [7.0 release guide](CHANGELOG-7.0.0.txt) for controls and limitations.

## Features from 6.0.0

- **/bafo** adds class suggestions and personal tracking shortcuts.
- **/bafo tracker** supports both weapon slots, active aura selection and an icon layout.
- **/bafo practice** adds timed class drills, roster events and a priority score.
- **/bafo center** breaks down coverage and forecasts renewals due in five minutes.
- **Appearance** adds compact navigation. Right-click a sidebar page to pin it.

See the [6.0 release guide](CHANGELOG-6.0.0.txt) for controls and limitations.

## Features from 5.0.0

Use **/bafo manager** to preview player and class assignments. **/bafo tracker**
monitors personal buffs on every class. Mark spells for **/bafo center**
to check readable group coverage. Sending reports requires a separate click.

- **/bafo workshop** edits display themes and accessible presets.
- **/bafo insights** controls optional local analytics.
- **/bafo modules** offers diagnostics and specialization profiles.
- **/bafo practice** opens an interactive fictional roster.

Read the [5.0 release guide](CHANGELOG-5.0.0.txt) for controls and limitations.

## Dashboard and floating assistant

Open **/bafo** for Dashboard 2.0. Your Self, Party / Raid and Others choices
remain available. **/bafo classic** opens the previous overview.

- **/bafo hud** enables the optional floating assistant.
- **/bafo readiness** reviews missing buffs, blockers and estimated mana.
- **/bafo duties** opens optional leader offers and backup assignments.
- **/bafo personal** controls the theme, dashboard and lightweight mode.
- **/bafo archive** stores local snapshots and shares display layouts.
- **/bafo guide** searches the practice lessons.

The floating assistant and duty messaging start off. Your keypress controls
every cast. Read the [4.0 release guide](CHANGELOG-4.0.0.txt) for details.

## Smart Buff Assistant

Open **/bafo assistant** and turn on Next Buff to see up to three predicted
casts and estimated mana use. **/bafo layout** opens filters, automatic raid
layout and a simulated monitor. Paladins can preview temporary suggestions
with **/bafo optimize**. The key checks the current target and spell again.

Use **/bafo compare** for Basic mode, profile comparison and access to the
full profile manager. **/bafo stats** includes daily and weekly totals.
See the [3.5 guide](CHANGELOG-3.5.0.txt) for defaults and limitations.

## Settings and reminders in 3.0.0

Right-click a settings page to pin it. Use **/bafo templates** for saved
buff setups and **/bafo designer** for draggable spell order, colors and timers.
Enable the group monitor under **/bafo displays**. Left-click a player to
prioritize them or right-click to assign a buff or exclude them temporarily.

**/bafo coordination** shows group coverage and optional manual role sharing.
**/bafo notices** configures local alerts. Both features start with messaging
off. **/bafo health** opens the local error report and **/bafo safe** toggles
safe mode. See the [3.0 guide](CHANGELOG-3.0.0.txt) for details.

## Dashboard and buff grid

Open **/bafo** to see your character, assigned self buffs, coverage and recent
buffs. Choose **Self**, **Party / Raid** or **Others** at the top. Use
**/bafo grid** to assign spells by class, rank Paladin blessings, copy
compatible choices and save separate PvE and PvP setups. Your original
dropdowns use the same settings.

- **/bafo visual** selects themes, spell timers and compact raid coverage.
- **/bafo strategy** configures priority, mana and group spells.
- **/bafo setup** opens the setup wizard.
- **/bafo undo** restores the last tracked settings edit.
- **/bafo recovery** opens profile recovery and diagnostic export.

The new casting preferences start off. Casting still requires your keypress.
Read the [2.4 release guide](CHANGELOG-2.4.0.txt) for requirements and limits.

## Credits and original functionality

The caster-tooltip feature is derived from **[New buff, who dis? by DairyManilow](https://www.curseforge.com/wow/addons/new-buff-who-dis)**.
The supplied standalone version identifies readable buff casters, retains names
by aura instance while the aura is active, and displays class-colored caster
names on hover. It includes scan/status/debug commands. Identification depends
on client-provided caster information; unavailable identities are not guaranteed.
Its README reports buff testing by the user and unverified debuff handling.

BAFO modifies that module with namespace isolation and branding, explicit aura
context lookup, GameTooltip setter hooks, ElvUI integration hooks, duplicate-line
suppression and extra diagnostics. These are compatibility/integration changes;
caster tracking and caching originate in NewBuffWhoDis. Live ElvUI compatibility
has not been verified by this documentation review.

BAFO also integrates **[WellMet](https://github.com/tekHudson/WellMet)** by tek /
Tek Hudson (buff helper, supported classes Paladin, Mage, Druid, Priest and self-only Shaman), and
**[Thanks for the Buff](https://github.com/Gogo1951/Thanks-for-the-Buff)** by
Gogo1951 and contributors (thank-you and alert features). BAFO adds a shared
settings overview and command router. This release improves settings readability, lazy-loads the buff-helper pages and hardens aura tracking.
These additional features are separate from NewBuffWhoDis's caster tooltip.

## Use and limitations

Place the BAFO folder in Interface/AddOns. Disable standalone copies of the
integrated addons to avoid duplicate handlers. Keep existing saved variables.
Use /bafo for settings; /bafo help for routing; /nbwd status, debug, scan or last
for caster diagnostics. Casting requires the existing user key/button action.

## Choosing buffs in 1.7.1

Open **/bafo** and choose **Self**, **Party / Raid** or **Others** from the
Overview buttons or the top of the sidebar. The shortcuts are **/bafo self**,
**/bafo party** (also **/bafo raid**) and **/bafo others**. You can configure a
disabled section without enabling it. Each page has its own enable checkbox.
Shamans have Self only. Classes without Buff Helper keep the other BAFO tools.

## Features added in 1.7.0

Open **/bafo displays** to enable the group monitor and Next Buff. Use
**/bafo move** to position them. Alt-click the minimap button for shortcuts.
Choose **/bafo people** for favorites, exclusions and thank-you rotation,
**/bafo situations** for automatic profiles and quiet rules, **/bafo stats**
for optional counters, and **/bafo sharing** for portable profile codes.

Open **/bafo** for keybindings, profile, buff coverage, and automatic thanks.
Use **/bafo reminders** to preview or customize the strip. **/bafo history**
opens the optional session log. **/bafo status** prints diagnostics.
The existing Profiles menu now covers all three modules. Legacy helper
settings seed profiles that have no helper data. Keep your saved variables.

Read [the release guide](CHANGELOG-1.7.0.txt) for controls, defaults, privacy,
and in-game checks. Earlier development reports apply to previous versions.

## Credits and licenses

NewBuffWhoDis is licensed under MIT, copyright 2026 DairyManilow. Its owner
authorized the included license. BAFO retains its attribution and documents
the modifications above. WellMet and Thanks for the Buff retain their MIT
notices; Ace3 retains its own bundled license; LibStub retains its public-domain
declaration. BAFO's integration additions retain their supplied MIT terms.

BAFO's product icon was created and is owned by the BAFO project owner.
It is included with that owner's authorization; no separate artwork reuse
license is granted. Component licenses do not relicense unrelated artwork.
See LICENSE.txt, THIRD-PARTY-NOTICES.txt and the Licenses folder for details.
No endorsement by the original projects is claimed.
