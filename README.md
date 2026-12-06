# Heirloom

Bring your settings to a new character. `/heirloom`

Make an alt, log in: Heirloom opens. Pick a character on the left, tick what to bring on the right, press **Bring**. Mix freely: Edit Mode from one character, addon settings from another.

## What comes

| Game | Addons |
|---|---|
| Edit Mode (character layouts, active layout for keyboard and for gamepad) | Addon list (on / off) |
| Action bars (spells this character knows, macros, items) | Each addon's settings: its per-character save and the character's entries in its account save (profiles, profile keys, per-character tables) |
| Key bindings | |
| Macros (character macros) | |
| Chat tabs (names, size, color, messages, channels) | |
| Options (per-character game options) | |
| Minimap buttons (angle, place, shown) | |

Settings only, never data: an addon gives only what its recipe names (`Recipes.lua`); journals, history, prices and who a character is stay behind; data addons are not offered. An addon without a recipe gives at most a tiny per-character save. Class- and faction-bound choices come only between the same class or faction. Named profiles (Gamepad Companion, AceDB) come as an own copy, or **Shared** on the confirm card. **+** opens an addon's parts.

## Good to know

- Each character must log in once with Heirloom on to appear.
- Bring lists what each addon changes, replaces this character's own and reloads.
- **Undo** on the card after a bring (or `/heirloom undo`) puts this character's addon settings back as they were. One undo per character: the latest bring.
- Heirloom never writes under another character's key; one such write stops the whole bring.
- Settings of an addon that was off come after one more reload (**Finish**).
- `/heirloom forget Name` drops a deleted character.
- Addon list: only where the game sets it for one character; else "Not supported".
- Gamepad: d-pad moves, A ticks, X opens parts, L1 / R1 switch character, L2 / R2 jump sections.

## How it works

Heirloom keeps a copy of each character's game setup and per-character addon saves (small ones whole, large ones in their small parts) at login and logout. Account saves are read live: entries keyed by the source character (GUID, `Name - Realm`, `Name-Realm`, `Name Last`, ...) at the places a recipe names are copied under the same form of the new name. `Recipes.lua` says per addon what may come, what never comes, what only comes, and what is bound to class or faction; names are rewritten only inside what is copied. Halo rings and the BindCards character set come through the addons' own copy functions when present. Every write is staged, checked and kept for Undo (`HeirloomDB.undo`) before it is made. Addon saves are written while reloading, after every other addon, so the next load picks them up.

`tools/known-saves.lua` regenerates `Known.lua` (save names, in case the client hides them from addons).

Tests: `lua5.1 tests/Util.lua`, `lua5.1 tests/Flow.lua`, `lua5.1 tests/Recipes.lua`.
