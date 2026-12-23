NEW BUFF, WHO DIS? — v1.0.0
World of Warcraft: Forever beta (tested by user on 1.60.1.70338)

INSTALL
1. Exit World of Warcraft.
2. Remove the previous Interface/AddOns/NewBuffWhoDis folder.
3. Extract the NewBuffWhoDis folder from this ZIP into your beta Interface/AddOns folder.
4. Enable New buff, who dis? at character selection.
5. Hover over a buff on your character. When a verified caster can be resolved,
   the tooltip adds: Cast by: CharacterName.

COMMANDS
/nbwd status — view counters and number of cached caster names
/nbwd debug  — toggle diagnostics (off by default)
/nbwd scan   — rescan current auras
/nbwd last   — show the last hovered aura spell ID

NOTES
- Based on the working v0.9 beta. The buff caster display and caching were
  confirmed in-game, including after a caster moved out of range.
- Debuff handling remains in the code but has NOT been verified in-game.
- Caster names are only shown when the client exposes a resolvable sourceUnit
  while the aura is present, or a previously captured identity for that aura.
- Cache is cleared when an aura disappears or when entering the world.
- No other player needs this addon.
- This release has not been independently tested after repackaging.
