# BAFO 11.0.0 player guide

World of Warcraft Forever • Interface 16001

## BAFO 11.0.0 quick start

Open **/bafo home** for the Buff Command Center. Self, Party/Raid and Others stay at the top for eligible casters. Click a heading to collapse it, right-click for half or full width, or drag onto another heading to swap. Customize changes three character shortcuts. The active loadout button lets you switch directly or open the manager.

### Setup and loadouts

- **/bafo setup** builds a new named loadout in five steps. Choose your playstyle, review learned class effects and equipped weapons, preview the display, select reminder intensity and enter a unique name. Save and activate switches to manual mode, enables tracking and leaves previous sets available. Advanced setup opens the older guided walkthrough.
- The wizard starts with your active supply lists and weapon preferences. Selected effects replace the list in the new copy. Quiet keeps alerts off, Balanced uses local chat at one minute and Detailed at five. The new loadout has separate display settings. PvP and Custom apply the chosen style to all group sizes. For Leveling, Dungeon and Raid it applies to Solo, Party and Raid respectively.
- **/bafo loadouts** compares two saved selections, including unique effects and weapon IDs. Use this session temporarily overrides automatic routing until reload or logout. End override restores routing. Use selected makes a permanent manual choice. Deletion takes two clicks. Restore last recovers the most recent of up to five deletions. Rename any conflicting loadout first and reassign routes after restoring.
- Import accepts BAFO10 and BAFO11 codes into unused names. Export creates BAFO11 codes. Class suggestions depend on the local spellbook. Custom spell names may differ across languages.

### Poison and weapon tracking

Open **/bafo poisons**, apply your intended enhancement, choose the matching bag item and verify the enchant ID before linking it. A local link helps identify that specific enchant ID on future readings. Manual names take priority. Different ranks may have different IDs. Select Prefer for hand to clear an equipped override for that hand. Use Prefer for weapon to pin an exception. Automatic application is never performed.

Charge estimates require at least three observed charges spent over at least 30 seconds. They restart after a swap, refill or long sample gap. Suggested stock estimates one hour from locally recorded item use after at least one observed minute. Record analytics and include the item on the supply list to collect use samples. **/bafo supplies** can filter your bags using English class supply names.

### HUD and reminders

Use **/bafo hudstyle** for Micro, Compact, Progress, Vertical, Radial, Minimal, Classic, Icons, Horizontal and Grid layouts. Inherit follows the existing settings. Choose a panel to adjust scaling, locks, icon borders and ready-state fading. Grid spacing 0 allows free placement. Shift-drag moves a panel. A normal timer drag swaps order. Combat pauses readings and optionally shows a paused label.

Icons use ! for missing, X for a mismatch, # for low charges, ~ for expiry and ? for an unknown reading. On **/bafo rules**, set quiet periods and review up to 25 recent personal notifications per profile. **/bafo effects** uses Quiet (s) for the selected effect's minimum alert interval. **/bafo alerts** lists warnings in priority order. Hover for the reason or Shift-click to snooze a timer.

### Thank-you controls

Use **/bafo etiquette** to preview messages, pause thanks for 15 minutes or enable optional class phrases as a fallback for custom replies. The duplicate guard defaults to a ten-second minimum per player. A longer configured delay takes priority. **/bafo history** uses portraits when the provider is available as a group member, target or player. Other entries use a spell icon. Select + to favorite a provider. Favorites do not change who receives messages.

## Other tools

Open **/bafo home** to revisit Quick setup. Set up the effects you want before saving your first loadout.

| Command | How to use it |
| --- | --- |
| /bafo poisons | Apply your preferred enhancement and save it for that hand or weapon item ID. A weapon-specific choice wins. Enable tracking under Weapons. |
| /bafo hudstyle | Choose Solo, Party or Raid. Preview / move uses your current group layout. Use /bafo move to leave positioning mode. |
| /bafo loadouts | Enter a name, save the current setup and choose Use selected. To switch automatically, select a saved entry, assign it to a situation and enable Auto switch. |
| /bafo shopping | Pick planned applications per supply. Open a merchant to see bundle prices. Optional shopping panel and minimap button are off initially. |
| /bafo pull | Mark raid effects in the library and scan out of combat. Filter by subgroup or your learned group buffs. Hover cells for details. |
| /bafo themes | Preview one of seven styles. Apply or restore defaults. Status color changes are immediate. |
| /bafo summary | Enable local recording for session, UTC day and seven-day summaries. |

### Weapon setup for a Rogue

1. Apply your main-hand poison manually. Open **/bafo weapons** and inspect the item. If the enchantment shows a number, give that observed enchant ID a name in the top box and press Name effect.
2. The second box accepts the bag item ID for stock checks. This differs from the enchant ID. Choose Supply item ID and enable Track hand.
3. Open **/bafo poisons**, choose Prefer for hand, then repeat on the other hand. Prefer for weapon ties a choice to this item ID on this hand. Identical copies share that preference. Clear preference clears the hand default and equipped override.
4. BAFO compares readable temporary enchant IDs. Names come from known mappings and your labels. Different ranks can use different IDs. Duration bars for weapons use the longest time observed on the current application. A missing charge count means no readable positive count.

### Loadout behavior

Base profile returns to your original reminder sets. Loadouts isolate tracked effects, their individual settings, custom tracked auras, preferred enchantments, weapon supplies and shopping lists. The visibility switch, general reminder rules, ordinary HUD layouts and local enchant labels are shared in the parent profile. Update a selected loadout by editing its effects or supplies after activation. Duplicate first to keep the original.

Auto maps battlegrounds and arenas to PvP, raids to Raid, parties to Dungeon and other play to Leveling. Unassigned situations use the base profile. Use selected holds a manual override until Auto is turned on. Supply lists have their own Auto selector using the same group and instance rules. A list change clears unsaved item entry.

Use Select to browse saved loadouts. The preview lists the count and up to three effects. For sharing, export a selection and copy the code. Import requires a new name and a code of at most 32,000 characters. Only portable loadout fields transfer. Class availability and spell names can differ on another character.

### Reading estimates

Shopping uses the larger of the saved minimum and planned applications times items per use. Only items with known prices and sufficient vendor stock count toward the total. Special currencies are excluded. Categories use item data and English name hints. Use All if your item is missing from a category.

The pull report is a snapshot. Scan again after buffs or roster changes. Overlap indicates multiple living, connected characters of a class capable of providing a spell. Their actual spellbooks and assignments may differ. Mana and reagents model covering missing and soon-expiring targets, assuming a learned group variant for eligible subgroups of three or more. These are planning estimates.

Optional analytics use successful item spell matches outside combat. Items sharing a spell can be ambiguous. Estimated use cost uses last observed vendor prices. Unpriced uses are counted separately. Session starts at login or reload. Rates are approximate and use sampled out-of-combat time.

## First five minutes

1. Type **/reload** after upgrading. **/bafo home** always opens Overview.
2. Use **/bafo setup** to create a named loadout, or select an existing profile from Profiles.
3. Open **/bafo library**, choose Suggested, then choose Track beside each effect you want. A star marks a favorite. Raid [+] includes an effect in group scans. Tracking and assignment are separate choices.
4. Open **/bafo tracker** to turn the floating tracker on. Choose an alert per effect. Off stays silent. Add an active aura or a custom name or spell ID here.
5. Open **/bafo rules** and set the amount of warning you want. Try the fictional roster in **/bafo practice** without casting or sending messages.

The sidebar groups pages under My buffs, Preparation, Reminders, Appearance and More. Self, Party/Raid and Others stay at the top for eligible casters. Profile changes switch the active reminder set.

Hover a warning for its cause. Shift-click a timer to snooze or right-click for dismissal and editing. Simultaneous personal alerts share a summary. Combat pauses readings. Slice and Dice, Bestial Wrath and Mend Pet never generate upkeep alerts. An untracked hand is informational. Empty slots and non-melee equipment do not count against readiness.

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
- With an empty set, select suggestions and press Enable selected. Track both weapons adds both eligible melee slots. Click a tracked row to edit it or use Stop tracking in the editor. Click View all warnings or run **/bafo alerts** to page through warnings, including muted entries and shortages.
- Click a panel heading to collapse it. Drag one heading over another to swap. **/bafo dash** controls panel visibility and compact mode per character. **/bafo details** keeps the detailed overview.
- **/bafo preferences** contains theme, basic navigation, compact navigation and resume-last-page settings. Back, Next and Home navigate the current session. Pinned pages and search keep advanced pages reachable. Right-click a sidebar page to pin it.
- Search a setting, select a matching page and look for highlighted controls. Pages built during the session also index their controls. Settings with a dropdown or toggle generally support Shift-right-click to reset.
- The footer changes window scale and text size independently. Fit uses the available space up to 200%. The percentage next to BAFO shows the actual scale. Enter a manual maximum to leave Fit. Large text can enable horizontal scrolling.

## Tracking and reminders

| Control | Effect |
| --- | --- |
| /bafo rules | Configure adaptive travel, quiet areas, AFK suppression, alert categories, optional entry summaries and ready checks. Adaptive travel dims mounted timers and hides them in flight. |
| Staged alerts | Adds five-minute and one-minute stages to selected alerts. A single effect only alerts when its stage changes. Escalation switches urgent sound alerts to Thunder. Missing alerts occur on the next readable check. |
| /bafo effects | Pick a row or click a timer. Preview active color, size and grouping. Copy style, select another effect and Paste style to transfer the appearance, warning threshold and sound. Reset style preserves tracking and raid assignments. Test alert previews Off as a chat message. Advanced controls include source splitting, order and counters. |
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

Open **/bafo supplies**. Select Auto, Leveling, Dungeon, Raid or PvP. Auto follows the instance and raid membership. Choose from bags and search an item name, drop an item into the field, or paste an item link or numeric ID. English class-related name matches appear first with a star. Click a result, set the minimum and items per use, then press Save item. Selecting or dropping an item alone does not save it.

Click a saved row to change its values. Shopping list only shows deficits. Add weapon supplies imports configured item IDs without replacing current entries. Remove affects the active list. Purchases are manual.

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
- For a rollback from 11.0.0 to 10.0.0, exit WoW, back up your current BAFO folder and SavedVariables, then replace only Interface/AddOns/BAFO with your saved 10.0.0 folder. The installation backup contains addon code only. Use a matching SavedVariables backup if needed, or use /bafo recovery to restore an available pre-upgrade profile copy. Do not delete unrelated SavedVariables.
