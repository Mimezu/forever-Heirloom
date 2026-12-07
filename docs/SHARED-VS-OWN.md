# Shared vs own: how our addons keep settings per character

An audit for Heirloom, made on 2026-12-06 against the real saves of Alberich
(Paladin, Horde) and Mime Silverstring (Warrior, Alliance, level 1). The
fixes it asked for were built the same day; see "Where each addon stands".

## The short answer

- **Most settings are account-wide by design.** Every character already
  shares them, and that is fine: one nameplate look, one map size, one skin.
  An edit on Mime changes Alberich too, and that is the point.
- **Three addons share things that should be per character.** In these, a
  change on Mime changes Alberich, and Heirloom can't prevent it:
  FrameGambit, Spoken and GamepadCompanion.
- **Heirloom 0.2 copied character data as if it were settings.** Mime now
  carries Alberich's history in about a dozen places (see "Already on Mime").
  The cause was a pre-selection bug, fixed in 9a076ee, and having no list of
  data that must never be copied.

## Three kinds of storage

| Kind | Example | What Heirloom should do |
|---|---|---|
| Account setting | FNN look, FloatingMap size, Halo options | Nothing: already shared |
| Named profile + per-character pointer | GPC controls/feel, AceDB profiles, BindCards sets, FrameGambit | **Clone** the profile under the new name and point the new character at the clone. Never point it at the source's profile. |
| Per-character record | TMG `chars`, WTC album, CJ journal, OpenMap flights | Copy the settings fields only; never copy history, identity or markers |

## Shared where it shouldn't be (addon fixes)

1. **FrameGambit (high).** There is one active pointer, `FrameGambitDB.profile`,
   for the whole account, along with `inputModeProfiles` and
   `cinematic.returnProfile`. Editing frames on Mime edits Alberich's profile,
   and switching profile on Mime switches Alberich too. Action bars, the
   stance bar and pet frames are class-specific.
   *Fix:* add `characterProfiles[GUID]`, with the account pointer as the
   fallback. Heirloom then clones the profile to "Name (Mime)".
2. **GamepadCompanion (high).**
   - Mime has no `use` entry, so profiles are off for her. While she runs
     unprofiled, her bar layout and Feel sit in the raw account globals.
     Alberich's login replaces them and his logout clears them, **so Mime's
     edits are lost whenever Alberich plays.** This bug exists today, with or
     without Heirloom.
   - Pointing Mime at the profiles named "Alberich" would share his key
     bindings, bars, touch zones and haptics.
   - The profiles also hold history (`navLog`, fish and gather journals,
     flight probes), and `keys`, `padBars.stance` and Feel `spells` are tied
     to the class.
   *Fix:* key `use` by GUID, let the start profile name any profile, and move
   history and profession data into a per-character save.
3. **Spoken / Spoken_Quests (high).** Every character, Mime included, points
   at the AceDB profile "Alberich - CAMWOW US2 Realm 11 RP", the old beta key.
   `NewCharacterProfile` names it too. *Fix (Heirloom):* clone it under
   "Mime - …" and point Mime at the clone.
4. **Shared on purpose, but worth knowing:**
   - BindCards: the General set is shared by everyone, and a class set by
     same-class alts.
   - Halo: rings without an owner are shared.
   - Details: the profile "Agonie" is shared.
   - CJ: voice, teller and style are shared.

## Already on Mime (repair with the game closed)

| Addon | Wrong data on Mime | Effect |
|---|---|---|
| TenMinuteGoblin | `chars` + `money.chars["mime-silverstring"]` = Alberich's 434 posts, bags, recipes, 5 professions | Account totals count Alberich twice |
| WardrobeTimeCapsule | Album with Alberich's 48 outfits (levels 2-48) | Looks like Mime's own history |
| RPVoice | Per-character save: name "Alberich", his persona | Mime speaks as Alberich |
| FloatingMap, OpenMap | 22 Horde flight paths | Routes use flights Mime lacks |
| Resonance | 6 paladin sound cards on a warrior | Wrong class |
| CompanionJournal | `journalQuests[Mime]` = his 7 quests | Could write false moments into her story |
| ForeverGear | `activeProfile@Mime Silverstring` = "Paladin Schutz" | Warrior uses paladin weights |
| GPC | `CharDB` = `{profiled=1}` marker (wiped her own), `RanksDB` seeded with paladin ranks | No own bindings; ranks never seed |
| Halo | `fishing["Mime-Silverstring"]` = Alberich's poles | Pole swap may try his items (heals itself) |
| Spoken_Quests, Details, Narcissus, Plumber, LevelingBiS, MyMapIsRich | Gossip seen, combat history, alias, outfit number, identity key, migration markers | Mostly harmless; drop |

What was rightly left alone: CJ's story and road (its key forms don't match),
Halo's owned rings, and BindCards' character set (its owner check refused the
copied pointer).

## Heirloom 0.3: the rules

1. **Settings only, never data.** Keep a deny-list per addon, covering the
   tables above. Also drop any `Migrat` / `migrated` / `Done@` key and any
   identity field (name, persona, alias, key). Data addons refuse the copy;
   starting them unticked is not enough.
2. **Copy, never link.** For named profiles (GPC, AceDB, BindCards,
   FrameGambit once fixed), clone the profile under the new name and point the
   new character at the clone.
3. **Class and faction checks.** Skip class-bound choices (ForeverGear
   weights, Resonance cards, GPC keys/stance/spells, the Halo Buffs ring) and
   faction-bound ones (flights, TMG houses) when they differ.
4. **Rewrite only what is copied.** Never rewrite values outside the copied
   subtree. CJ stores `uniqueName = "alberich-noir"`; rewriting it would hand
   Alberich's journal to Mime.
5. **Recipes where the addon has its own copy tool:**
   - Halo: `CopyRing` for owned rings.
   - BindCards: `CopyCharacterSetFrom`.
   - GPC: clone controls and feel.

### Done in 0.3.0

- `Recipes.lua`: per addon `refuse`, `never`, `only`, `classBound`,
  `factionBound`; migration marks (`Migrat`, `Done@`) and identity fields
  (name, persona, race, alias, key, uniqueName, guid) never come. The new
  character keeps its own value wherever something is left out.
- Refused: TenMinuteGoblin, CompanionJournal. Never: FloatingMapCharDB,
  GearGlance `sellItems`, BindCards backup / gamepad storage / `lastCardID` /
  other classes' `classProfileIds`, ForeverNames `fadeCharacters` /
  `hideAllSaved`, Halo `fishing`, Spoken_Quests `hasSeenGossipForNPC`,
  ForeverGear `ignoredGear`, RPVoice name / persona / race, Narcissus
  `PlayerAlias`, LevelingBiS `key`, Plumber `TransmogRestoreLastOutfit`.
- Only: WTC album `auto`; Details `active_profile` + announce and plain
  options; OpenMap `unexplored`, `unexploredOwn`, `cvars`; ForeverGear
  alt-gear `profile`.
- Class-bound: ForeverGear `activeProfile@`, alt-gear profile,
  `equipmentSetProfiles`; Resonance `characters` entry. Faction-bound: the
  mechanism is there, no entries yet (flights are never copied anyway).
- GPC: its saves and `profiles` are never copied directly. The source's
  `use` entry (by `guid`, else `Name-`) is cloned to new Controls and Feel
  profiles named after the new character (free name), without history, and
  across classes without `spell:` keys, stance bar, slot macros and Feel
  spells. `use["Name-<realm>"]` points at them with the new GUID.
- AceDB (`profileKeys` + `profiles`): a key's profile is cloned under
  "Name - rest" (old beta key too) or "Name - Realm", and the new keys point
  at the clone. The confirm card's **Profiles: Shared** points at the
  source's profiles instead (GPC and AceDB).
- Rewriting stays inside the copied subtree (tested with a CJ-like
  `uniqueName` outside it).
- Edit Mode: a 0.1 snapshot's `active` (no mode) is no longer guessed as the
  keyboard layout; it waits for the source's next login, and the confirm
  card says so. The active layout is retaken when the input mode changes and
  at logout while the UI is still in the same mode.
- Out of scope: Halo owned rings, the BindCards character set, TMG's
  account settings.

### Done in 0.4.0

- Allow-list: every installed addon has a recipe (refused, account-wide, or
  what may come: `pc`, `keys`, `ace`, `api`). Account saves give only at the
  places a recipe names; an addon without one gives at most a tiny whole
  per-character save. Regression test: the 0.2 CompanionJournal incident.
- Guard: every write is staged first; a write under another character's key
  (any form, `x@form` too) stops the whole bring, nothing written. The new
  character's own keys are never removed; staging never touches live tables.
- Undo: the values each write replaces are kept in `HeirloomDB.undo[guid]`
  (one per character, capped; a part too big to keep is not brought).
- Halo `CopyOwnedRings` and BindCards `CopyCharacterSetFrom` are called when
  present (pcall), their changes kept for Undo.
- Addon list: decided per addon from the game (loaded, `DISABLED`), never from
  the account-wide state; set only with a character argument proven to be read
  as this character. 0.3 lists with every addon on are not offered.

## Where each addon stands (2026-12-06 evening)

All committed, none pushed or checked in game yet.

| Addon | Shared | Own per character |
|---|---|---|
| GamepadCompanion 0.99.2 | Controls/Feel profiles, bar places (Base, L2, R2, both, compact bars) | Spells per class (`char.classKeys`); stance bar and class buttons placed per class; history in `GamepadCompanionStateDB`; `use` by GUID; Profiles tab, live switch, safety copies |
| FrameGambit 1.3.25 | One profile pointer by default | Optional `characterProfiles[GUID]` ("For: This character", "Make my own") |
| Resonance 2.8.0 | Account sound sets (`sets`), new characters start on `DB.shared` | Set choice by GUID; "Only <character>" sections; other classes in folds |
| BindCards 0.6.5 | General and class sets | Character set; "Start from…" offer; `CopyCharacterSetFrom` |
| Halo 0.9.53 | Rings for everyone | Owned rings (`OwnerKey`: Name-Last, else GUID); "Copy all rings" |
| CompanionJournal 1.60.3 | Voice, teller, style | Record stamped with `guid`; foreign records never written |
| TenMinuteGoblin 0.16.4 | Prices of the faction in use (`houses.sides`) | `chars` / `money.chars` stamped with `guid`; a copy is reset |
| RPVoice 0.8.1 | Phrases, avoid list | Name, persona, race (`owner` GUID) |
| WardrobeTimeCapsule 1.3.3 | `autoDefault` for new albums | Albums by GUID |
| ForeverNames 1.26.1, FloatingMap 0.15.2, GearGlance 2.6.3 | Looks | CVar memory per GUID; flights healed; sale marks stamped |

Still open: the GPC Controller page editing each stance's bar (in progress);
Details profiles beyond `active_profile`; Narcissus starts unticked.

## Smaller addon fixes found

- **TMG:** stamp the GUID on each `chars` record. Key `houses` and
  `mailWhere` by faction, because Horde and Alliance prices mix today.
- **RPVoice:** stamp the owner; on a mismatch, clear name and persona.
- **ForeverNames:** `previousCVars` is account-wide, but these CVars are
  saved per character. Key it per GUID.
- **FloatingMap:** heal `flightsKnown` from what the map shows.
- **Resonance:** hide cards for spells the character doesn't know.
- **BindCards:** offer "Copy from…" when a new character's set is created.
- **WTC:** take a new album's `auto` from an account default.
