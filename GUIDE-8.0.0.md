# BAFO 8.0.0 player guide

World of Warcraft Forever • Interface 16001

## First five minutes

1. Type **/reload** after upgrading. **/bafo home** always opens Overview.
2. Use **/bafo setup** to review your current profile or create a separate class profile. Creating one leaves your existing profile selected. Switch profiles explicitly in Profiles.
3. Open **/bafo library**, choose Suggested, then choose Track beside each effect you want. A star marks a favorite. Raid [+] includes an effect in group scans. Tracking and assignment are separate choices.
4. Open **/bafo tracker** to turn the floating tracker on. Choose an alert per effect. Off stays silent. Add an active aura or a custom name or spell ID here.
5. Open **/bafo rules** and set the amount of warning you want. Try the fictional roster in **/bafo practice** without casting or sending messages.

## Class setup

| Class | Useful starting point |
| --- | --- |
| Rogue | Choose both hands under Weapons. Inspect each effect before naming an unknown ID. Add poison item IDs and your preferred minimum in Supplies. |
| Warrior | Choose your shout and relevant weapon timers. Track a stance by its exact aura name if the client exposes it. |
| Hunter | Choose one aspect. Pet effects need a visible pet. Set ammunition and pet food minimums appropriate to your level. |
| Priest | Choose Self and Party/Raid buffs. Preview Fortitude and Spirit changes in Plan assignments. Add candles by item ID. |
| Mage | Select one armor and review Intellect targets. Dampen and Amplify replace each other in the grid. Check powder and portal reagents. |
| Paladin | Rank blessings in Party/Raid and Others. Review Optimize before coordinating a raid. Use one seal and one personal aura reminder. |
| Druid | Choose Mark and Thorns assignments. Track only the form you want to maintain. Review group and resurrection supplies. |
| Shaman | Use Self for shield and imbue choices. Weapons shows both slots. Select an appropriate shield and check ankhs. |
| Warlock | Choose one armor. Add readable demon or soulstone effects in the library. Set a shard minimum in Supplies. |

The spellbook and readable effects determine what BAFO can identify. A suggested spell is not a guarantee that it is appropriate to your current specialization. When adding mutually exclusive effects, the last selected member of a recognized family wins. Existing profile choices are preserved during the upgrade.

## Dashboard and navigation

- Readiness shows healthy effects divided by readable tracked effects. Low charges, missing and expiring effects need attention. Unknowns are shown separately. No readable effects means BAFO cannot give a percentage.
- Click My buffs entries to toggle tracking. Click View all warnings or run **/bafo alerts** to page through warnings, including muted entries and shortages.
- Click a panel heading to collapse it. Drag one heading over another to swap. **/bafo dash** controls panel visibility and compact mode per character. **/bafo details** keeps the detailed overview.
- **/bafo preferences** contains theme, basic navigation, compact navigation and resume-last-page settings. Back, Next and Home navigate the current session. Pinned pages and search keep advanced pages reachable. Right-click a sidebar page to pin it.
- Search a setting, select a matching page and look for highlighted controls. Pages built during the session also index their controls. Settings with a dropdown or toggle generally support Shift-right-click to reset.
- The footer changes window scale and text size independently. The window fits the available screen. Large text can enable horizontal scrolling.

## Tracking and reminders

| Control | Effect |
| --- | --- |
| /bafo rules | Configure adaptive travel, quiet areas, AFK suppression, alert categories, optional entry summaries and ready checks. Adaptive travel dims mounted timers and hides them in flight. |
| Staged alerts | Adds five-minute and one-minute stages to selected alerts. A single effect only alerts when its stage changes. Escalation switches urgent sound alerts to Thunder. Missing alerts occur on the next readable check. |
| /bafo effects | Select an effect with Next or by clicking its timer. Choose group, active color, timer size and sound. Advanced controls include source splitting, order and counters. |
| Left-click / right-click | Open effect settings / open quick dismissal options. Click-through disables interaction. |
| Shift-click / Ctrl-click | Snooze for the configured time / toggle a favorite. |
| Dismiss / Instance / Session | Pause until renewal / instance map changes / UI reload or logout. Use Resume or Resume all to reverse. The reminder hides locally. Coverage still counts it. |
| Drag / Shift-drag | Swap two timer rows in the same group / move a panel. Manual order replaces automatic urgency sorting on the tracker. |
| /bafo panels | Choose split weapons, icon or timer layouts, flow, hover expansion, opacity, sweeps, pulse, snap and click-through. Combat pauses personal data. The optional pause label carries no live data. |
| /bafo move | Enter or finish positioning. A layout backup is saved on entry. |
| /bafo workshop | Change border, font, icon size, texture and display style using the live sample. |
| /bafo weapons | Track main and off hand separately. Positive charges can trigger low-charge reminders. Zero may mean no charge limit. Permanent enchants are excluded. Name unrecognized effects by enchant ID after inspection. |

Sources and stack counts appear only when readable. A percentage threshold requires a known full duration. For weapons, use minutes or seconds. Click-through and hidden displays can be reconfigured with slash commands.

## Supplies

Open **/bafo supplies**. Choose Leveling, Dungeon, Raid or Auto. Auto uses raid membership or the current instance type. Enter an item ID, minimum and number of items per application. Click Add or update. Clicking a row reuses its ID. Add weapon supplies copies IDs from the Weapons page with the selected minimum. Shopping list only shows deficits. Remove affects only the current list.

Bag counts exclude banks. Applications are estimates. Merchant and bag alerts are optional, local and never purchase anything. With analytics enabled, the performance page counts successful casts matching a tracked item spell outside combat. This is a usage estimate because several items can share a spell. Items without identifiable spells are excluded.

## Assignments and readiness

Self, Party/Raid and Others remain at the top for group casters. Shaman has Self. Other classes use personal tracking. **/bafo grid** changes assignments immediately. **/bafo batch** provides a preview. Choose a section, click a cell, row or column, or drag between cells to paint a rectangle. Brackets flag changed cells. Select Apply preview to commit. Discard and switching sections clear the draft. If the active profile or source grid changed, refresh your preview. Mana and greater cast estimates assume one cast per changed choice. Live costs depend on the roster.

Save role is separate from Apply preview. A supported group role can select a learned spell. Individual exceptions take priority. Default clears the role rule. **/bafo manager** previews individual exceptions. **/bafo why** shows the selected player's current check, reason, mana and reagent information. Check **/bafo assistant** and **/bafo strategy** for thresholds, resource rules, preferred roles and per-spell priorities.

**/bafo center** scans selected effects and shows a forecast. **/bafo raidplan** displays group coverage and suggests responsible casters. Player IDs distinguish identical names. Scan again after changes. **/bafo duties** handles optional sharing. Messages and acknowledgments need explicit actions. Actual buffs always require player input.

## Social settings

**/bafo social** contains existing audience, mute and duplicate controls. **/bafo etiquette** adds opt-in custom phrases and a second per-player cooldown. Select All, friends, guild, group or strangers. An optional spell ID takes priority. Separate alternatives with a slash and save before previewing. A buff link is appended. Clear the field and save to remove a pool. Existing whisper and emote settings still control eligibility.

Party routing is off by default. Enabling it makes qualifying teammate replies visible to your current party outside combat. It does not route to raid chat. Target a player to toggle Do Not Disturb. Recent providers require recording in Buff history. Return-buff hints are local.

## Analytics, support and recovery

- **/bafo insights** controls optional local recording and retention. Gaps counts observed transitions into missing and time missing. Weapons shows observed uptime. Unknown readings and long sampling gaps are excluded.
- **/bafo performance** shows cached memory where supported, average times, restricted reads and guarded error counts. Check library reports unresolved IDs and fallback icons. Copy diagnostic report selects sanitized text. Press Ctrl+C to copy. **/bafo health** contains raw local errors and can include private data.
- **/bafo modules** controls features, checks and CPU budgets. **/bafo safe** toggles safe mode. **/bafo help7** searches in-game topics. **/bafo news** shows release changes.
- **/bafo undo** and **/bafo redo** navigate recent settings changes. **/bafo archive** saves snapshots and layout codes. Restoring a snapshot creates an inactive profile copy. **/bafo compare** switches profiles. **/bafo sections** transfers selected preferences. **/bafo sharing** imports a separate profile. Do not treat these codes as complete SavedVariables backups.
- For a rollback from 8.0.0 to 7.0.0, exit WoW, back up your current BAFO folder and SavedVariables, then replace only Interface/AddOns/BAFO with your saved 7.0.0 folder. The installation backup contains addon code only. Use a matching SavedVariables backup if needed, or use /bafo recovery to restore an available pre-upgrade profile copy. Do not delete unrelated SavedVariables.
