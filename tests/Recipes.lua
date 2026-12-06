-- lua5.1 tests\Recipes.lua  (from the addon folder)
-- Settings only, never data; copy, never link; class and faction checks
-- (docs/SHARED-VS-OWN.md), and Edit Mode's legacy active layout.
local pass, fail = 0, 0
local function ok(cond, name)
	if cond then pass = pass + 1 else fail = fail + 1; print("FAIL " .. name) end
end

-- A world for the addon's files: game API stubs over the real globals
local G = setmetatable({}, { __index = _G })
G._G = G
local ns = {}
local function Load(file)
	local chunk = assert(loadfile(file))
	setfenv(chunk, G)
	chunk("Heirloom", ns)
end
Load("Util.lua")
Load("Snapshot.lua")
Load("Recipes.lua")
Load("Catalog.lua")
Load("Apply.lua")
local U, R, C, A, S = ns.U, ns.R, ns.C, ns.A, ns.S

local REALM = "CAMWOW US2 Realm 11 RP"
local alb = { guid = "Player-1-AAA", name = "Alberich", last = "Noir", realm = REALM, nrealm = "CAMWOWUS2Realm11RP",
	class = "PALADIN", faction = "Horde" }
local mime = { guid = "Player-1-MMM", name = "Mime", last = "Silverstring", realm = REALM, nrealm = alb.nrealm,
	class = "WARRIOR", faction = "Alliance" }
local pal = { guid = "Player-1-PPP", name = "Pala", last = "Din", realm = REALM, nrealm = alb.nrealm,
	class = "PALADIN", faction = "Horde" }

-- The account saves as Alberich left them
local function Saves()
	return {
		TenMinuteGoblin = { TenMinuteGoblinDB = { chars = { ["alberich-noir"] = { posts = 434 } } } },
		CompanionJournal = { CompanionJournalDB = { journalQuests = { ["Alberich"] = {}, ["Alberich Noir"] = { 1 } } } },
		Halo = { HaloDB = { fishing = { ["Alberich-Noir"] = { pole = 1 } }, options = {} } },
		Resonance = { ResonanceForeverDB = { characters = { ["Alberich-Noir"] = { cards = { 1, 2 } } } } },
		ForeverGear = { ForeverGearDB = { ["activeProfile@Alberich Noir"] = "Paladin Schutz",
			["profileMacroMigrationDone@Alberich Noir"] = true,
			altGear = { ["Player-1-AAA"] = { class = "PALADIN", name = "Alberich Noir", profile = "Paladin Schutz", equipment = { 1 } } },
			ignoredGear = { ["Alberich Noir"] = { 123 } } } },
		BindCards = {
			BindCardsDB = { selections = { characters = { ["Player-1-AAA"] = { generalProfileId = "g1",
				lastCardID = "card-9", classProfileIds = { PALADIN = "p1", WARRIOR = "w1" } } } } },
			BindCardsDBBackup = { selections = { characters = { ["Player-1-AAA"] = { generalProfileId = "g0" } } } },
		},
		WardrobeTimeCapsule = { WardrobeTimeCapsuleDB = { forever = { characters = {
			["Player-1-AAA"] = { auto = true, entries = { { level = 2 }, { level = 48 } }, lastAutoLevel = 48, name = "Alberich" } } } } },
		Spoken_Quests = { SpokenQuestsSettings = {
			char = { ["Alberich - " .. REALM] = { hasSeenGossipForNPC = { [1] = true }, volume = 0.5 } },
			profileKeys = { ["Alberich - " .. REALM] = "Alberich - " .. REALM, ["Alberich Noir"] = "Alberich - " .. REALM },
			profiles = { ["Alberich - " .. REALM] = { speed = 1.2, voices = { a = 1 }, uiMigrated = true } } } },
		Spoken = { SpokenSettings = {
			profileKeys = { ["Alberich - " .. REALM] = "Default" },
			profiles = { Default = { layout = "wide" } } } },
		GamepadCompanion = { GamepadCompanionHapticsDB = {
			characters = { ["Player-1-AAA"] = { x = 1 } },
			profiles = {
				use = { ["Alberich-" .. REALM] = { controls = "Alberich", feel = "Alberich", guid = "Player-1-AAA" },
					["Celes-" .. REALM] = { controls = "Celes", feel = "Celes", guid = "Player-1-CCC" } },
				controls = {
					Alberich = { bars = { 1 }, char = { version = 1, navLog = { 1, 2 }, flightLast = 5, flightProbe = {},
						fishJournal = { 1 }, gatherJournal = { 1 }, fishingWeapons = { 1 }, profiled = 1, fresh = 1,
						keys = { PAD1 = { base = "bind:jump", l2 = "spell:635" }, PAD2 = { base = "spell:19740" },
							PAD3 = { base = "window:bags" }, PAD4 = { base = "halo:1" }, PAD5 = { base = "macro:Mount" } },
						padBars = { stance = { 1 }, main = { 2 } }, slotMacros = { M = "spell:1" },
						vibration = { hitTiming = { 1 }, strikes = { 1 }, intensity = 1 } } },
					Celes = { char = {} } },
				feel = {
					Alberich = { events = { hit = { on = false } }, spells = { [635] = "pulse" },
						vibration = { hitTiming = { 1 }, strikes = { 1 }, intensity = 0.8 } },
					Celes = {} },
				beforeChar = { ["Alberich-" .. REALM] = { x = 1 } },
				kept = { { kind = "feel", name = "Alberich" } },
			} } },
	}
end

local SNAP = {
	RPVoice = { RPVoiceCharDB = { full = true, data = { name = "Alberich", persona = "poet", race = "Dwarf", tone = "grim" } } },
	FloatingMap = { FloatingMapCharDB = { full = true, data = { flightsKnown = { a = true } } } },
	OpenMap = { OpenMapCharDB = { full = true, data = { worldmap = { unexplored = "hide", unexploredOwn = true,
		cvars = { a = "1" }, flightsKnown = { x = true }, entered = { 1 } } } } },
	Details = { _detalhes_database = { full = false, data = { active_profile = "Agonie", announce_deaths = { enabled = false },
		tabela_historico = { 1 }, logons = 469, cached_specs = { 1 } } } },
	MyMapIsRich = { MyMapIsRichPlusCharDB = { full = true, data = { map = { migrated = { 1 }, settings = { pins = true } } } } },
	GamepadCompanion = { GamepadCompanionCharDB = { full = true, data = { profiled = 1 } },
		GamepadCompanionRanksDB = { full = true, data = { ranks = { 1 } } } },
	GearGlance = { GearGlanceCharDB = { full = true, data = { sellItems = { 1 }, compact = true } } },
}

local NAMES = { "TenMinuteGoblin", "CompanionJournal", "Halo", "Resonance", "ForeverGear", "BindCards",
	"WardrobeTimeCapsule", "Spoken_Quests", "Spoken", "GamepadCompanion", "RPVoice", "FloatingMap", "OpenMap",
	"Details", "MyMapIsRich", "GearGlance" }
local function Addons()
	local out = {}
	for _, n in ipairs(NAMES) do out[#out + 1] = { name = n, title = n, loaded = true } end
	return out
end

local function Build(saves, src, me)
	local s = U.WithRealm(src, REALM)
	s.saves = SNAP
	return C.Build(s, me, Addons(), function(name) return saves[name] or {} end), s
end

local function Entry(cat, name)
	for _, e in ipairs(cat.addons) do if e.name == name then return e end end
end
local function Part(cat, name, fn)
	local e = Entry(cat, name)
	for _, p in ipairs(e and e.parts or {}) do if fn(p) then return p end end
end

-- Puts the saves in the world, writes one part, returns the world
local function Write(saves, part, src, me, share)
	for k in pairs(G) do if k ~= "_G" then G[k] = nil end end
	for _, tables in pairs(saves) do for sv, t in pairs(tables) do G[sv] = t end end
	local job = { kind = part.kind, addon = part.addon, sv = part.sv, path = part.path, key = part.key,
		newKey = part.newKey, share = share and part.clone or nil, from = src, to = me }
	return A.WriteSave(job, { chars = {} }, me)
end

-- 1. Across classes and factions (Alberich -> Mime) ----------------------------------------------
local saves = Saves()
local cat, src = Build(saves, alb, mime)
ok(not Entry(cat, "TenMinuteGoblin"), "TMG refused")
ok(not Entry(cat, "CompanionJournal"), "CJ refused")
ok(not Entry(cat, "Halo"), "Halo fishing never (nothing else keyed)")
ok(not Entry(cat, "FloatingMap"), "FloatingMapCharDB refused")
ok(not Entry(cat, "Resonance"), "Resonance cards: other class")
ok(not Part(cat, "ForeverGear", function(p) return p.key and p.key:find("^activeProfile@") end), "FG weights: other class")
ok(not Part(cat, "ForeverGear", function(p) return p.key and p.key:find("Migration") end), "migration marks never")
ok(not Part(cat, "ForeverGear", function(p) return p.path and p.path[1] == "altGear" end), "alt gear: other class")
ok(not Part(cat, "ForeverGear", function(p) return p.path and p.path[1] == "ignoredGear" end), "ignored gear never")
ok(not Part(cat, "BindCards", function(p) return p.sv == "BindCardsDBBackup" end), "BindCards backup never")
ok(not Part(cat, "GamepadCompanion", function(p) return p.kind == "pc" end), "GPC per-character saves never")
ok(not Part(cat, "GamepadCompanion", function(p) return p.kind == "key" end), "GPC account entries never directly")
local gpc = Part(cat, "GamepadCompanion", function(p) return p.kind == "gpc" end)
ok(gpc and gpc.newKey == "Mime-" .. REALM and gpc.default, "GPC clone offered, ticked")

-- RPVoice: identity never; Mime's own name kept
local rp = Part(cat, "RPVoice", function(p) return p.kind == "pc" end)
G.RPVoiceCharDB = nil
ok(rp and Write(saves, rp, src, mime), "RPVoice written")
G.RPVoiceCharDB = nil
G.RPVoiceCharDB = { name = "Mime" }
A.WriteSave({ kind = "pc", addon = "RPVoice", sv = "RPVoiceCharDB", from = src, to = mime }, { chars = {} }, mime)
ok(G.RPVoiceCharDB.tone == "grim" and G.RPVoiceCharDB.name == "Mime" and G.RPVoiceCharDB.persona == nil
	and G.RPVoiceCharDB.race == nil, "RPVoice: settings, not who")

-- GearGlance sellItems, MyMapIsRich migrated
G.GearGlanceCharDB = nil
A.WriteSave({ kind = "pc", addon = "GearGlance", sv = "GearGlanceCharDB", from = src, to = mime }, { chars = {} }, mime)
ok(G.GearGlanceCharDB.compact == true and G.GearGlanceCharDB.sellItems == nil, "sell list never")
A.WriteSave({ kind = "pc", addon = "MyMapIsRich", sv = "MyMapIsRichPlusCharDB", from = src, to = mime }, { chars = {} }, mime)
ok(G.MyMapIsRichPlusCharDB.map.settings.pins and G.MyMapIsRichPlusCharDB.map.migrated == nil, "migrated marks never")

-- Only: OpenMap, Details (part over Mime's own), WTC auto
G.OpenMapCharDB = { worldmap = { flightsKnown = { mine = true } } }
A.WriteSave({ kind = "pc", addon = "OpenMap", sv = "OpenMapCharDB", from = src, to = mime }, { chars = {} }, mime)
local wm = G.OpenMapCharDB.worldmap
ok(wm.unexplored == "hide" and wm.unexploredOwn and wm.cvars.a == "1", "OpenMap settings")
ok(wm.flightsKnown.mine and not wm.flightsKnown.x and wm.entered == nil, "OpenMap flights and history her own")
G._detalhes_database = { logons = 2 }
A.WriteSave({ kind = "pc", addon = "Details", sv = "_detalhes_database", from = src, to = mime }, { chars = {} }, mime)
local det = G._detalhes_database
ok(det.active_profile == "Agonie" and det.announce_deaths and det.logons == 2 and det.tabela_historico == nil
	and det.cached_specs == nil, "Details: profile and settings only")
local wtc = Part(cat, "WardrobeTimeCapsule", function(p) return p.kind == "key" end)
ok(wtc and wtc.size == 1 and wtc.default, "WTC: auto only, small, ticked")
Write(saves, wtc, src, mime)
local album = saves.WardrobeTimeCapsule.WardrobeTimeCapsuleDB.forever.characters["Player-1-MMM"]
ok(album and album.auto == true and album.entries == nil and album.name == nil, "WTC: no album copied")

-- BindCards: no last card, no other class's set
local bc = Part(cat, "BindCards", function(p) return p.sv == "BindCardsDB" end)
Write(saves, bc, src, mime)
local sel = saves.BindCards.BindCardsDB.selections.characters["Player-1-MMM"]
ok(sel and sel.generalProfileId == "g1" and sel.lastCardID == nil, "BindCards: last card never")
ok(sel.classProfileIds.WARRIOR == "w1" and sel.classProfileIds.PALADIN == nil, "BindCards: own class only")

-- Spoken_Quests: char entry without gossip seen
local sqc = Part(cat, "Spoken_Quests", function(p) return p.path[1] == "char" end)
Write(saves, sqc, src, mime)
local sq = saves.Spoken_Quests.SpokenQuestsSettings
ok(sq.char["Mime - " .. REALM].volume == 0.5 and sq.char["Mime - " .. REALM].hasSeenGossipForNPC == nil, "gossip seen never")

-- AceDB: own copy of the old beta key profile, every key form pointed at it
ok(not Part(cat, "Spoken_Quests", function(p) return p.path[1] == "profiles" end), "profiles not copied by key")
for _, p in ipairs(Entry(cat, "Spoken_Quests").parts) do
	if p.kind == "acedb" then ok(p.clone and Write(saves, p, src, mime), "acedb part " .. p.key) end
end
local clone = sq.profiles["Mime - " .. REALM]
ok(clone and clone.speed == 1.2 and clone.voices.a == 1 and clone.uiMigrated == nil, "AceDB profile cloned")
ok(clone ~= sq.profiles["Alberich - " .. REALM] and clone.voices ~= sq.profiles["Alberich - " .. REALM].voices, "a copy, not a link")
ok(sq.profileKeys["Mime - " .. REALM] == "Mime - " .. REALM and sq.profileKeys["Mime Silverstring"] == "Mime - " .. REALM, "keys point at the clone")
ok(sq.profiles["Alberich - " .. REALM].uiMigrated == true and sq.profileKeys["Alberich Noir"] == "Alberich - " .. REALM, "source untouched")
-- a shared profile (Default): cloned under Mime's own name
local sp = Part(cat, "Spoken", function(p) return p.kind == "acedb" end)
Write(saves, sp, src, mime)
local spk = saves.Spoken.SpokenSettings
ok(spk.profileKeys["Mime - " .. REALM] == "Mime - " .. REALM and spk.profiles["Mime - " .. REALM].layout == "wide", "Default cloned")
ok(spk.profiles.Default.layout == "wide", "Default untouched")
-- Share: the same profile
local shared = Saves()
Write(shared, sp, src, mime, true)
ok(shared.Spoken.SpokenSettings.profileKeys["Mime - " .. REALM] == "Default"
	and shared.Spoken.SpokenSettings.profiles["Mime - " .. REALM] == nil, "AceDB share points at the source's")

-- GPC: own copy named Mime, history and class keys left out
ok(Write(saves, gpc, src, mime), "GPC clone written")
local p = saves.GamepadCompanion.GamepadCompanionHapticsDB.profiles
local use = p.use["Mime-" .. REALM]
ok(use and use.controls == "Mime" and use.feel == "Mime" and use.guid == "Player-1-MMM", "GPC use: own Mime profiles")
local ch = p.controls.Mime.char
ok(ch.navLog == nil and ch.flightLast == nil and ch.flightProbe == nil and ch.fishJournal == nil and ch.gatherJournal == nil
	and ch.fishingWeapons == nil and ch.profiled == nil and ch.fresh == nil, "GPC history stripped")
ok(ch.keys.PAD1.base == "bind:jump" and ch.keys.PAD1.l2 == nil and ch.keys.PAD2 == nil and ch.keys.PAD3.base == "window:bags"
	and ch.keys.PAD4.base == "halo:1" and ch.keys.PAD5.base == "macro:Mount", "GPC spell keys dropped, generic kept")
ok(ch.padBars.stance == nil and ch.padBars.main[1] == 2 and ch.slotMacros == nil, "GPC stance bar and slot macros dropped")
ok(ch.vibration.hitTiming == nil and ch.vibration.intensity == 1, "GPC learned timings not in controls")
local feel = p.feel.Mime
ok(feel.spells == nil and feel.vibration.hitTiming == nil and feel.vibration.strikes == nil
	and feel.vibration.intensity == 0.8 and feel.events.hit.on == false, "GPC feel copied without spells or learned")
local src_ch = p.controls.Alberich.char
ok(src_ch.navLog[2] == 2 and src_ch.keys.PAD2.base == "spell:19740" and src_ch.padBars.stance
	and p.feel.Alberich.spells[635] and p.use["Alberich-" .. REALM].controls == "Alberich", "GPC source untouched")
ok(p.use["Celes-" .. REALM].controls == "Celes", "GPC others untouched")
-- again: a free name
Write(saves, gpc, src, mime)
ok(p.use["Mime-" .. REALM].controls == "Mime 2" and p.feel["Mime 2"], "GPC free name")
-- Share: points at Alberich's
shared = Saves()
Write(shared, gpc, src, mime, true)
local su = shared.GamepadCompanion.GamepadCompanionHapticsDB.profiles
ok(su.use["Mime-" .. REALM].controls == "Alberich" and su.use["Mime-" .. REALM].feel == "Alberich"
	and su.use["Mime-" .. REALM].guid == "Player-1-MMM" and su.controls.Mime == nil, "GPC share points at the source's")
-- the source found by name when its use entry has no guid yet
local byName = Saves()
byName.GamepadCompanion.GamepadCompanionHapticsDB.profiles.use["Alberich-" .. REALM].guid = nil
local cat3 = Build(byName, alb, mime)
ok(Part(cat3, "GamepadCompanion", function(x) return x.kind == "gpc" end), "GPC source by name")

-- 2. Same class and faction (Alberich -> Pala) -----------------------------------------------------
saves = Saves()
cat, src = Build(saves, alb, pal)
ok(Entry(cat, "Resonance") ~= nil, "Resonance kept for the same class")
ok(Part(cat, "ForeverGear", function(x) return x.key == "activeProfile@Alberich Noir" end), "FG weights same class")
local alt = Part(cat, "ForeverGear", function(x) return x.path[1] == "altGear" end)
saves.ForeverGear.ForeverGearDB.altGear["Player-1-PPP"] = { class = "PALADIN", name = "Pala Din", equipment = { 9 } }
Write(saves, alt, src, pal)
local pg = saves.ForeverGear.ForeverGearDB.altGear["Player-1-PPP"]
ok(pg.profile == "Paladin Schutz" and pg.equipment[1] == 9 and pg.name == "Pala Din", "alt gear: weights only, over her own")
Write(saves, Part(cat, "GamepadCompanion", function(x) return x.kind == "gpc" end), src, pal)
local pc = saves.GamepadCompanion.GamepadCompanionHapticsDB.profiles
ok(pc.controls.Pala.char.keys.PAD2.base == "spell:19740" and pc.controls.Pala.char.padBars.stance
	and pc.feel.Pala.spells[635], "GPC same class keeps spells")
ok(pc.controls.Pala.char.navLog == nil, "GPC history stripped, same class too")

-- 3. Faction-bound ---------------------------------------------------------------------------------
R.ADDONS.Test = { keys = { "TestDB/houses/*" }, factionBound = { "TestDB/houses/*" } }
local fsaves = { Test = { TestDB = { houses = { ["Alberich-Noir"] = { h = 1 } } } } }
local function Has(me)
	local s = U.WithRealm(alb, REALM)
	local c = C.Build(s, me, { { name = "Test", loaded = true } }, function(n) return fsaves[n] or {} end)
	return Entry(c, "Test") ~= nil
end
ok(not Has(mime) and Has(pal), "faction-bound")
R.ADDONS.Test = nil

-- 4. Edit Mode: a 0.1 active layout without its mode is never guessed ------------------------------
local layouts = { { layoutName = "Shared", layoutType = 1 } }
local active, padUI = 1, true
G.Enum = { EditModeLayoutType = { Character = 2 } }
G.EditModePresetLayoutManager = { GetCopyOfPresetLayouts = function() return { { layoutName = "Modern" }, { layoutName = "Gamepad" } } end }
G.C_EditMode = { GetLayouts = function() return { layouts = layouts, activeLayout = active } end,
	SaveLayouts = function() end, SetActiveLayout = function(i) active = i end }
G.InputUtil = { IsGamepadUIEnabled = function() return padUI end }
G.UnitGUID = function() return "Player-1-AAA" end
G.UnitFullName = function() return "Alberich", "Noir" end
G.UnitName = function() return "Alberich" end
G.UnitClass = function() return "Paladin", "PALADIN" end
G.UnitRace = function() return "Dwarf" end
G.UnitLevel = function() return 36 end
G.UnitFactionGroup = function() return "Horde" end
G.time = os.time
local legacy = { layouts = {}, active = { preset = 2, name = "Gamepad" } }
local db = { chars = { ["Player-1-AAA"] = { game = { editMode = legacy } } } }
-- applying a legacy snapshot selects nothing
local set = 0
G.C_EditMode.SetActiveLayout = function(i) set = set + 1; active = i end
local done, _, wait = A.editMode(legacy, { name = "Alberich" }, { name = "Mime" })
ok(done and set == 0 and wait == nil, "legacy active: no mode set")
ok(C.Build({ game = { editMode = legacy } }, mime, {}, nil).byId["g:editMode"].avail == false, "legacy: nothing to show as active")
-- Alberich logs in, in keyboard mode: the keyboard one is known, the gamepad one still unknown
padUI, active = false, 1
S.Take(db, false)
local by = db.chars["Player-1-AAA"].game.editMode.activeBy
ok(by.kbm and by.kbm.preset == 1 and by.pad == nil, "login fills the mode in use only")
ok(db.chars["Player-1-AAA"].game.editMode.active == nil, "legacy dropped")
-- the mode switches: its own layout joins
padUI, active = true, 2
S.Take(db, false)
by = db.chars["Player-1-AAA"].game.editMode.activeBy
ok(by.kbm.preset == 1 and by.pad.preset == 2, "each mode its own")
-- at logout the UI already left gamepad mode: nothing taken
padUI, active = false, 1
S.Take(db, false, true)
by = db.chars["Player-1-AAA"].game.editMode.activeBy
ok(by.pad.preset == 2 and by.kbm.preset == 1, "logout in another mode: kept as it was")
padUI = true
active = 1
S.lastStyle = "pad"
S.Take(db, false, true)
ok(db.chars["Player-1-AAA"].game.editMode.activeBy.pad.preset == 1, "logout in the same mode: taken")

-- 5. Allow-list: an addon gives only what its recipe names --------------------------------------
local function Only(name, tables, snaps, me)
	local s = U.WithRealm(alb, REALM)
	s.saves = snaps or {}
	return C.Build(s, me or mime, { { name = name, loaded = true } }, function() return tables or {} end)
end
-- the 0.2 incident: CompanionJournal-like data in an addon without a recipe
local journal = { characters = { ["alberich-camwowus2realm11rp"] = { uniqueName = "alberich-noir", pages = 40 },
	["mime-camwowus2realm11rp"] = { uniqueName = "mime-silverstring", pages = 2 } } }
ok(not Entry(Only("Journalish", { JournalishDB = journal }), "Journalish"), "CJ incident: no recipe, nothing offered")
for k in pairs(G) do if k ~= "_G" then G[k] = nil end end
G.JournalishDB = journal
local forged = { kind = "key", addon = "Journalish", sv = "JournalishDB", path = { "characters" },
	key = "alberich-camwowus2realm11rp", newKey = "mime-camwowus2realm11rp", from = U.WithRealm(alb, REALM), to = U.WithRealm(mime, REALM) }
ok(not A.WriteSave(forged, { chars = {} }, mime), "CJ incident: a forged job writes nothing")
ok(journal.characters["mime-camwowus2realm11rp"].uniqueName == "mime-silverstring"
	and journal.characters["mime-camwowus2realm11rp"].pages == 2, "CJ incident: her journal stays hers")
ok(journal.characters["alberich-camwowus2realm11rp"].pages == 40, "CJ incident: his journal stays his")
-- known addons: only the places named
ok(not Part(Only("Halo", { HaloDB = { window = { folders = { ["Alberich-Noir"] = 1 } } } }), "Halo", function() return true end),
	"Halo: no keyed entries")
-- unknown per-character saves: tiny only, whole only
local tiny = { Unknown = { UnknownCharDB = { full = true, data = { scale = 2 }, size = 1 } } }
ok(Part(Only("Unknown", {}, tiny), "Unknown", function(x) return x.kind == "pc" end), "unknown tiny per-char save offered")
local big = {}
for i = 1, U.DEFAULT_CAP + 10 do big["k" .. i] = i end
local bigSnap = { Unknown = { UnknownCharDB = { full = true, data = big } } }
ok(not Entry(Only("Unknown", {}, bigSnap), "Unknown"), "unknown big per-char save never")
local part = { Unknown = { UnknownCharDB = { full = false, data = { scale = 2 }, dropped = 3 } } }
ok(not Entry(Only("Unknown", {}, part), "Unknown"), "unknown partial per-char save never")
ok(not Entry(Only("ForeverProfiteer", {}, { ForeverProfiteer = { ForeverProfiteerCharDB = { full = true, data = { a = 1 } } } }),
	"ForeverProfiteer"), "refused per-char save never")
ok(not Entry(Only("FloatingMap", {}, { FloatingMap = { FloatingMapCharDB = { full = true, data = { a = 1 } } } }), "FloatingMap"),
	"known addon: per-char save only when named")
-- every addon with saves is decided by a recipe (Known.lua)
G.ns_dummy = nil
local kns = {}
local kchunk = assert(loadfile("Known.lua"))
kchunk("Heirloom", kns)
local missing = {}
for name in pairs(kns.KNOWN) do if R.ADDONS[name] == nil then missing[#missing + 1] = name end end
table.sort(missing)
ok(#missing == 0, "a recipe for every installed addon with saves: " .. table.concat(missing, ", "))

-- 6. Source guard: never a write under another character's key -----------------------------------
local chars = { [alb.guid] = alb, [mime.guid] = mime, [pal.guid] = pal }
local function Fresh()
	for k in pairs(G) do if k ~= "_G" then G[k] = nil end end
	G.ResonanceForeverDB = { characters = { ["Alberich-Noir"] = { cards = { 1 } }, ["Pala-Din"] = { cards = { 7 } } } }
	return G.ResonanceForeverDB
end
local rdb = Fresh()
local bad = { kind = "key", addon = "Resonance", sv = "ResonanceForeverDB", path = { "characters" }, key = "Alberich-Noir",
	newKey = "Pala-Din", from = U.WithRealm(alb, REALM), to = U.WithRealm(pal, REALM) }
-- (to Pala the key is hers: fine; written for Mime, it is another character's)
local wrong = {}
for k, v in pairs(bad) do wrong[k] = v end
-- (Mime as a paladin: Resonance cards are class-bound)
wrong.to = U.WithRealm(mime, REALM)
wrong.to.class = "PALADIN"
local okw, why = A.WriteSave(wrong, { chars = chars }, mime)
ok(not okw and why == "Pala-Din" and rdb.characters["Pala-Din"].cards[1] == 7, "guard: another character's key stops it")
local source = {}
for k, v in pairs(bad) do source[k] = v end
source.newKey, source.to = "Alberich-Noir", U.WithRealm(pal, REALM)
okw = A.WriteSave(source, { chars = chars }, pal)
ok(not okw and rdb.characters["Alberich-Noir"].cards[1] == 1, "guard: the source's key stops it")
-- one bad job stops them all: nothing written
rdb = Fresh()
G.RPVoiceCharDB = { tone = "mine" }
local db6 = { chars = chars }
local goodJob = { kind = "pc", addon = "RPVoice", sv = "RPVoiceCharDB", from = src, to = U.WithRealm(mime, REALM) }
local saveLoaded = A.Loaded
A.Loaded = function() return true end
local _, stop = A.WriteSaves({ goodJob, wrong }, db6, mime)
A.Loaded = saveLoaded
ok(stop == "Pala-Din" and G.RPVoiceCharDB.tone == "mine" and rdb.characters["Pala-Din"].cards[1] == 7
	and rdb.characters["Mime-Silverstring"] == nil, "guard: one bad write, nothing written")
ok(U.IsForeign(U.Foreign(mime, { alb }), "activeProfile@Alberich Noir"), "guard: prefix@ keys")
-- two characters of one name: "Name-" is the target's own key too
local mime2 = { guid = "Player-1-MM2", name = "Mime", last = "Other", realm = REALM, nrealm = alb.nrealm }
local f2 = U.Foreign(mime, { mime2 })
ok(not f2["Mime-"] and not f2["Mime - "] and f2["Mime-Other"] and f2["Player-1-MM2"], "guard: shared name keys stay the target's")

-- 7. Target guard and Undo ---------------------------------------------------------------------------
for k in pairs(G) do if k ~= "_G" then G[k] = nil end end
G.WardrobeTimeCapsuleDB = { forever = { characters = {
	["Player-1-AAA"] = { auto = true, entries = { { level = 2 } } },
	["Player-1-MMM"] = { auto = false, entries = { { level = 1 } }, name = "Mime" } } } }
local mineBefore = G.WardrobeTimeCapsuleDB.forever.characters["Player-1-MMM"]
local wjob = { kind = "key", addon = "WardrobeTimeCapsule", sv = "WardrobeTimeCapsuleDB", path = { "forever", "characters" },
	key = "Player-1-AAA", newKey = "Player-1-MMM", from = U.WithRealm(alb, REALM), to = U.WithRealm(mime, REALM) }
local staged = A.Stage(wjob, { chars = chars }, mime)
ok(staged and mineBefore.auto == false, "staging changes nothing live")
local db7 = { chars = chars }
ok(A.WriteSave(wjob, db7, mime), "WTC written")
local mineNow = G.WardrobeTimeCapsuleDB.forever.characters["Player-1-MMM"]
ok(mineNow.auto == true and mineNow.entries[1].level == 1 and mineNow.name == "Mime", "target's own album and name kept")
-- (and a per-character save: her own keys stay)
G.GearGlanceCharDB = { sellItems = { 5 }, mineOnly = 1 }
ok(A.WriteSave({ kind = "pc", addon = "GearGlance", sv = "GearGlanceCharDB", from = src, to = mime }, db7, mime), "GG written")
ok(G.GearGlanceCharDB.compact == true and G.GearGlanceCharDB.mineOnly == 1 and G.GearGlanceCharDB.sellItems[1] == 5,
	"per-char: her own keys and data kept")
local u = db7.undo[mime.guid]
ok(u and #u.items == 2 and u.labels.WardrobeTimeCapsule and u.labels.GearGlance, "undo items kept")
ok(A.Restore(db7, mime), "undo restores")
local back = G.WardrobeTimeCapsuleDB.forever.characters["Player-1-MMM"]
ok(back.auto == false and back.entries[1].level == 1 and back.name == "Mime", "undo: her entry exactly back")
ok(G.GearGlanceCharDB.compact == nil and G.GearGlanceCharDB.mineOnly == 1, "undo: per-char save back")
ok(G.WardrobeTimeCapsuleDB.forever.characters["Player-1-AAA"].auto == true, "undo: source untouched")
ok(db7.undo[mime.guid] == nil and not A.Restore(db7, mime), "one undo, used")
-- too big to keep for Undo: not brought
for k in pairs(G) do if k ~= "_G" then G[k] = nil end end
local huge = { auto = false, entries = {} }
for i = 1, U.UNDO_PART_CAP + 5 do huge.entries[i] = i end
G.WardrobeTimeCapsuleDB = { forever = { characters = { ["Player-1-AAA"] = { auto = true }, ["Player-1-MMM"] = huge } } }
local db8 = { chars = chars }
A.WriteSave(wjob, db8, mime)
ok(G.WardrobeTimeCapsuleDB.forever.characters["Player-1-MMM"].auto == false and db8.tooBig and db8.tooBig[1] == "WardrobeTimeCapsule",
	"too big to undo: not brought, said")

-- 8. Own copy functions (BindCards, Halo), only when present -----------------------------------------
for k in pairs(G) do if k ~= "_G" then G[k] = nil end end
G.BindCardsDB = { profiles = {
	pa = { id = "pa", binderId = "character", ownerKey = alb.guid, cards = { { id = "c1" } } },
	pm = { id = "pm", binderId = "character", ownerKey = mime.guid, cards = { { id = "own" } } } },
	selections = { characters = { [alb.guid] = { characterProfileId = "pa" }, [mime.guid] = { characterProfileId = "pm" } } } }
local copied
G.BindCards = { CHARACTER_BINDER_ID = "character", db = G.BindCardsDB,
	GetSelectedProfileSet = function(self) return self.db.profiles.pm end,
	CopyCharacterSetFrom = function(self, id) copied = id; self.db.profiles.pm.cards = { { id = "new" } }; return self.db.profiles.pm end }
local bcParts = A.APIParts("BindCards", alb, mime)
ok(#bcParts == 1 and bcParts[1].key == "pa" and bcParts[1].label == "Character set", "BindCards set offered")
local items = A.API.bindcards:run({ key = "pa" }, alb, mime)
ok(copied == "pa" and items and items[1].value.cards[1].id == "own", "BindCards copy called, her set kept for undo")
local db9 = { chars = chars, undo = { [mime.guid] = { items = items, labels = {} } } }
A.Restore(db9, mime)
ok(G.BindCardsDB.profiles.pm.cards[1].id == "own" and G.BindCardsDB.profiles.pa.cards[1].id == "c1", "BindCards undo")
G.BindCards.CopyCharacterSetFrom = nil
ok(#A.APIParts("BindCards", alb, mime) == 0, "BindCards without the function: nothing")
G.HaloDB = { rings = { { id = 1, owner = "Alberich-Noir" }, { id = 2 }, { id = 3, owner = "Mime-Silverstring" } } }
local calls
G.Halo = { db = G.HaloDB, CharacterKey = function() return "Mime-Silverstring" end,
	CopyOwnedRings = function(from, to)
		calls = from .. ">" .. to
		table.insert(G.HaloDB.rings, { id = 9, owner = to })
	end }
local hp = A.APIParts("Halo", alb, mime)
ok(#hp == 1 and hp[1].key == "Alberich-Noir" and hp[1].size == 1, "Halo rings offered")
items = A.API.halo:run({ key = "Alberich-Noir" }, alb, mime)
ok(calls == "Alberich-Noir>Mime-Silverstring" and items and items[1].remove[1] == 9, "Halo copy called, new rings kept for undo")
A.Restore({ chars = chars, undo = { [mime.guid] = { items = items, labels = {} } } }, mime)
ok(#G.HaloDB.rings == 3 and G.HaloDB.rings[3].id == 3, "Halo undo: only the copies removed")
G.Halo.CharacterKey = function() return "Alberich-Noir" end
calls = nil
ok(A.API.halo:run({ key = "Alberich-Noir" }, alb, mime) == nil and calls == nil, "Halo: never into another character's key")

-- 9. Addon list: the 0.3 snapshot that saw every addon on --------------------------------------------
local all = { on = {}, known = {} }
for i = 1, 20 do all.on["A" .. i] = true; all.known["A" .. i] = true end
ok(not C.ListSure(all), "suspect old list: not offered")
all.sure = true
ok(C.ListSure(all), "a new list with all on: offered")
ok(not C.ListSure({ on = {}, known = { A = true }, unknown = true }), "unknown list: not offered")
ok(C.ListSure({ on = { A = true }, known = { A = true, B = true } }), "old list with some off: offered")
ok(C.Build({ addons = all, game = {} }, mime, {}, nil).byId["a:list"].avail, "catalog: list item")

print(("Recipes: %d passed, %d failed"):format(pass, fail))
os.exit(fail == 0 and 0 or 1)
