-- Heirloom: what each addon may give (docs/SHARED-VS-OWN.md). An allow-list:
-- an addon gives only what its recipe names. Settings only, never data; copy,
-- never link; class and faction checks.
--
-- A path names a place in a save: "Save/key/key", one segment per table
-- level. A segment is "*" (any key), "%OTHERCLASS" (a key other than the new
-- character's class) or a Lua pattern for the whole key.
--   refuse        the addon is never offered (data, not settings)
--   pc            its per-character saves that may come (true: all)
--   keys          the places in its account saves where a character's entry
--                 may come from ("Save/characters/*"); nowhere else
--   ace           AceDB account saves: the profile is cloned (R.AceClone)
--   api           the addon's own copy function (Apply.lua: A.API)
--   never         dropped; the new character keeps its own there
--   only          below these places nothing else is copied
--   classBound    dropped when the classes differ
--   factionBound  dropped when the factions differ
-- An addon without a recipe: only a tiny per-character save (U.DEFAULT_CAP),
-- never anything from its account saves.
-- Named profiles are cloned, never linked: GamepadCompanion's (R.GpcClone)
-- and AceDB's (R.AceClone); job.share points at the source's instead.
local _, ns = ...
ns = ns or {}
local U = ns.U
local R = {}
ns.R = R

local REFUSE = { refuse = true }
-- Account-wide by design (every character already shares it): nothing to bring
local SHARED = {}

R.ADDONS = {
	-- data: journals, history, prices, collections, logs, run state
	TenMinuteGoblin = REFUSE, TenMinuteGoblinData = REFUSE, CompanionJournal = REFUSE,
	Mastercraft = REFUSE, ForeverProfiteer = REFUSE, ForeverDungeonJournal = REFUSE,
	LoreForever = REFUSE, RunLog = REFUSE, social_diary = REFUSE, SpokenContributions = REFUSE,
	Spoken_Bosses = REFUSE, Spoken_Places = REFUSE, Spoken_Readables = REFUSE, WaylaidCost = REFUSE,
	Details_DataStorage = REFUSE, Details_EncounterDetails = REFUSE, Details_Vanguard = REFUSE,
	Details_Streamer = REFUSE, ForeverRestore = REFUSE, LibreriaTracker = REFUSE, Auctionator = REFUSE,
	KorwinEconomy = REFUSE, DungeonNav = REFUSE, ForeverLevelingBiS = REFUSE, Plumber = REFUSE,
	CameraProbe = REFUSE, PerfProbe = REFUSE, ForeverInstallerProbe = REFUSE, WowHelperData = REFUSE,
	["!BugGrabber"] = REFUSE, BugSack = REFUSE, Heirloom = REFUSE,
	GatherMate2Storage_Dragonflight = REFUSE, GatherMate2Storage_Midnight = REFUSE,
	GatherMate2Storage_TheWarWithin = REFUSE,
	-- account-wide settings
	AutocorrectForever = SHARED, CDMCustomTTS = SHARED, CVarAtlas = SHARED, DialogueUI = SHARED,
	DungeonMap = SHARED, ForeverAppearanceBrowser = SHARED, ForeverWindows = SHARED,
	FrameGambit = SHARED, GraphicsLab = SHARED, Horizon = SHARED, LayerSwap = SHARED,
	Leatrix_Plus = SHARED, MapMementos = SHARED, OpenMapOnGamepad = SHARED, PETAL = SHARED,
	VoicePad = SHARED, Narcissus_Achievements = SHARED, Narcissus_BagFilter = SHARED,
	Narcissus_Barbershop = SHARED, ForeverNames = SHARED,
	-- (flights known: data)
	FloatingMap = SHARED,
	-- settings that may come
	WardrobeTimeCapsule = { keys = { "WardrobeTimeCapsuleDB/forever/characters/*" },
		only = { "WardrobeTimeCapsuleDB/forever/characters/*/auto" } },
	GearGlance = { pc = { "GearGlanceCharDB" }, never = { "GearGlanceCharDB/sellItems" } },
	BindCards = { keys = { "BindCardsDB/selections/characters/*" }, api = "bindcards",
		only = { "BindCardsDB/selections/characters/*/generalProfileId",
			"BindCardsDB/selections/characters/*/classProfileIds" },
		never = { "BindCardsDB/selections/characters/*/classProfileIds/%OTHERCLASS" } },
	Halo = { api = "halo" },
	Spoken = { ace = { "SpokenSettings" }, keys = { "SpokenSettings/char/*" } },
	Spoken_Quests = { ace = { "SpokenQuestsSettings" }, keys = { "SpokenQuestsSettings/char/*" },
		never = { "SpokenQuestsSettings/char/*/hasSeenGossipForNPC" } },
	GatherMate2 = { ace = { "GatherMate2DB" } },
	Details = { pc = { "_detalhes_database" },
		only = { "_detalhes_database/active_profile", "_detalhes_database/announce_.*",
		"_detalhes_database/auto_combatlog", "_detalhes_database/force_font_outline",
		"_detalhes_database/ignore_nicktag", "_detalhes_database/on_death_menu" } },
	OpenMap = { pc = { "OpenMapCharDB" },
		only = { "OpenMapCharDB/worldmap/unexplored", "OpenMapCharDB/worldmap/unexploredOwn",
		"OpenMapCharDB/worldmap/cvars" } },
	RPVoice = { pc = { "RPVoiceCharDB" }, never = { "RPVoiceCharDB/name", "RPVoiceCharDB/persona", "RPVoiceCharDB/race" } },
	Narcissus = { pc = { "NarcissusDB_PC" },
		never = { "NarcissusDB_PC/PlayerAlias", "NarcissusDB_PC/EquipmentSetDB" } },
	ImprovedForever = { pc = { "ImprovedForeverCharDB" }, only = { "ImprovedForeverCharDB/questTracker" } },
	MyMapIsRich = { pc = { "MyMapIsRichCharDB", "MyMapIsRichPlusCharDB" } },
	WhatsTraining = { pc = { "WT_PriceFaction", "WT_HideWeaponSkillSwitcher" } },
	ForeverGear = { keys = { "ForeverGearDB/activeProfile@.*", "ForeverGearDB/altGear/*", "ForeverGearDB/equipmentSetProfiles/*",
			"ForeverGearDB/tooltipProfiles/*", "ForeverGearDB/specSwitchCharacters/*" },
		never = { "ForeverGearDB/ignoredGear" },
		classBound = { "ForeverGearDB/activeProfile@.*", "ForeverGearDB/altGear/*", "ForeverGearDB/equipmentSetProfiles/*",
			"ForeverGearDB/tooltipProfiles/*", "ForeverGearDB/specSwitchCharacters/*" },
		only = { "ForeverGearDB/altGear/*/profile" } },
	Resonance = { keys = { "ResonanceForeverDB/characters/*" }, classBound = { "ResonanceForeverDB/characters/*" } },
	-- (only its own clone: R.GpcClone)
	GamepadCompanion = { never = { "GamepadCompanionCharDB", "GamepadCompanionRanksDB",
		"GamepadCompanionHapticsDB/characters", "GamepadCompanionHapticsDB/profiles" } },
}

-- Keys dropped anywhere in what is copied: migration marks
R.MARKS = { "[Mm]igrat", "Done@" }
-- Keys dropped at the top of a character's own record: who it is
R.IDENTITY = { name = true, persona = true, race = true, guid = true, key = true, alias = true,
	PlayerAlias = true, uniqueName = true, fullName = true }

local function Split(path)
	local out = {}
	for seg in path:gmatch("[^/]+") do out[#out + 1] = seg end
	return out
end

local parsed = setmetatable({}, { __mode = "k" })
local function Rules(list)
	if not list then return {} end
	if not parsed[list] then
		local out = {}
		for i, p in ipairs(list) do out[i] = Split(p) end
		parsed[list] = out
	end
	return parsed[list]
end

-- Unknown counts as different (the safe side)
local function Differ(a, b) return not (a ~= nil and a == b) end
R.Differ = Differ

function R.Refused(addon)
	local r = R.ADDONS[addon]
	return r and r.refuse == true or false
end

-- A recipe says what the addon may give (refused: nothing)
function R.Known(addon)
	local r = R.ADDONS[addon]
	return r ~= nil and r.refuse ~= true
end

local function Listed(list, name)
	if list == true then return true end
	for _, x in ipairs(list or {}) do if x == name then return true end end
	return false
end

-- A per-character save: "yes" (its recipe names it), "tiny" (no recipe: only
-- when tiny) or nil (never)
function R.PcAllowed(addon, sv)
	local r = R.ADDONS[addon]
	if r == nil then return "tiny" end
	if r.refuse then return nil end
	return Listed(r.pc, sv) and "yes" or nil
end

-- An AceDB account save whose profile may be cloned
function R.AceAllowed(addon, sv)
	local r = R.ADDONS[addon]
	return r ~= nil and not r.refuse and Listed(r.ace, sv)
end

-- The addon's own copy function, if its recipe names one
function R.API(addon)
	local r = R.ADDONS[addon]
	return r and not r.refuse and r.api or nil
end

local function Seg(pat, key, me)
	if pat == "*" then return true end
	if pat == "%OTHERCLASS" then return me ~= nil and me.class ~= nil and key ~= me.class end
	local kind = type(key)
	if kind ~= "string" and kind ~= "number" then return false end
	return tostring(key):find("^" .. pat .. "$") ~= nil
end

local function Mark(key)
	if type(key) ~= "string" then return false end
	for _, p in ipairs(R.MARKS) do if key:find(p) then return true end end
	return false
end

-- The drop rules for this pair of characters
local function Drops(addon, src, me)
	local r = R.ADDONS[addon]
	local out = {}
	if not r then return out end
	for _, rule in ipairs(Rules(r.never)) do out[#out + 1] = rule end
	if Differ(src and src.class, me and me.class) then
		for _, rule in ipairs(Rules(r.classBound)) do out[#out + 1] = rule end
	end
	if Differ(src and src.faction, me and me.faction) then
		for _, rule in ipairs(Rules(r.factionBound)) do out[#out + 1] = rule end
	end
	return out
end

-- A rule names this path or a place above it
local function Covers(rule, path, me)
	if #rule > #path then return false end
	for i = 1, #rule do
		if not Seg(rule[i], path[i], me) then return false end
	end
	return true
end

local function Hit(drops, path, me)
	for _, rule in ipairs(drops) do if Covers(rule, path, me) then return true end end
	return false
end

-- An entry of an account save ({ sv, key, ..., key }) at a place its recipe names
function R.KeyAllowed(addon, full, me)
	local r = R.ADDONS[addon]
	if not r or r.refuse or not r.keys then return false end
	for _, rule in ipairs(Rules(r.keys)) do
		if #rule == #full and Covers(rule, full, me) then return true end
	end
	return false
end

-- A save, or an entry of one ({ sv, key, ..., key }), is not to be copied at all
function R.Dropped(addon, path, src, me)
	if R.Refused(addon) then return true end
	for i = 2, #path do if Mark(path[i]) then return true end end
	return Hit(Drops(addon, src, me), path, me)
end

-- The places below root that "only" allows (relative paths), or nil: all
local function Only(addon, root, me)
	local r = R.ADDONS[addon]
	if not (r and r.only) then return nil end
	local out
	for _, rule in ipairs(Rules(r.only)) do
		if #rule > #root then
			local hit = true
			for i = 1, #root do
				if not Seg(rule[i], root[i], me) then hit = false; break end
			end
			if hit then
				local rel = {}
				for i = #root + 1, #rule do rel[#rel + 1] = rule[i] end
				out = out or {}
				out[#out + 1] = rel
			end
		end
	end
	return out
end

local function Get(t, path)
	for _, k in ipairs(path) do
		if type(t) ~= "table" then return nil end
		t = t[k]
	end
	return t
end

local function Set(t, path, v)
	for i = 1, #path - 1 do
		local k = path[i]
		if type(t[k]) ~= "table" then t[k] = {} end
		t = t[k]
	end
	t[path[#path]] = v
end

local function Append(list, k)
	local out = {}
	for i = 1, #list do out[i] = list[i] end
	out[#out + 1] = k
	return out
end

-- A deep copy without the dropped places; dropped: their paths in the copy
local function Filter(v, path, out_path, ctx)
	if type(v) ~= "table" then return U.Copy(v, ctx.remap) end
	local out = {}
	for k, x in pairs(v) do
		local p = Append(path, k)
		local nk = U.Copy(k, ctx.remap)
		if nk ~= nil then
			local op = Append(out_path, nk)
			local top = #path == ctx.depth
			if Mark(k) or (top and ctx.record and R.IDENTITY[k]) or Hit(ctx.drops, p, ctx.me) then
				ctx.dropped[#ctx.dropped + 1] = op
			else
				local c = Filter(x, p, op, ctx)
				if c ~= nil then out[nk] = c end
			end
		end
	end
	return out
end

-- Each place in t matching rel: fn(path, value)
local function Each(t, rel, i, path, me, fn)
	if i > #rel then
		local p = {}
		for j = 1, #path do p[j] = path[j] end
		fn(p, t)
		return
	end
	if type(t) ~= "table" then return end
	for k, x in pairs(t) do
		if Seg(rel[i], k, me) then
			path[#path + 1] = k
			Each(x, rel, i + 1, path, me, fn)
			path[#path] = nil
		end
	end
end

-- What this root (a save { sv } or an entry { sv, ..., key }) becomes on the
-- new character: value as allowed, over current (the new character's own).
-- plain: a shared profile, not a character's record (its top keys are kept).
-- Returns nil when nothing is allowed.
function R.Shape(addon, root, value, current, src, me, remap, plain)
	local ctx = { drops = Drops(addon, src, me), me = me, remap = remap, dropped = {},
		depth = #root, record = not plain }
	local only = Only(addon, root, me)
	if only then
		-- (over a copy: the live table is only replaced when the write is checked)
		local out = type(current) == "table" and U.Copy(current) or {}
		local any = false
		for _, rel in ipairs(only) do
			Each(value, rel, 1, {}, me, function(path, v)
				local full = {}
				for i = 1, #root do full[i] = root[i] end
				local skip = false
				for _, k in ipairs(path) do
					full[#full + 1] = k
					if Mark(k) then skip = true end
				end
				if skip or Hit(ctx.drops, full, me) then return end
				local to = {}
				for i, k in ipairs(path) do to[i] = U.Copy(k, remap) end
				Set(out, to, Filter(v, full, to, ctx))
				any = true
			end)
		end
		return any and out or nil
	end
	local out = Filter(value, root, {}, ctx)
	if type(out) == "table" and type(current) == "table" then
		for _, p in ipairs(ctx.dropped) do
			local own = Get(current, p)
			if own ~= nil then Set(out, p, U.Copy(own)) end
		end
		-- (the new character's own keys the source has not: kept)
		for k, own in pairs(current) do
			if out[k] == nil then out[k] = U.Copy(own) end
		end
	end
	return out
end

-- How much of this root would come (0: nothing)
function R.Size(addon, root, value, src, me)
	local shaped = R.Shape(addon, root, value, nil, src, me, nil)
	if shaped == nil then return 0 end
	if type(shaped) == "table" and next(shaped) == nil and type(value) == "table" and next(value) ~= nil then return 0 end
	return U.Count(shaped)
end

-- AceDB --------------------------------------------------------------------------------------
function R.IsAceDB(root)
	return type(root) == "table" and type(root.profileKeys) == "table" and type(root.profiles) == "table"
end

-- The clone's name: "Source - rest" (the old beta key too) becomes "Target - rest",
-- any other profile the new character's own "Name - Realm".
function R.AceName(v, src, me)
	local prefix = src.name .. " - "
	if v:sub(1, #prefix) == prefix then return me.name .. " - " .. v:sub(#prefix + 1), true end
	return me.name .. " - " .. (me.realm or ""), false
end

-- What cloning writes, without writing: { { path, value } } inside the save.
-- job: path { "profileKeys" }, key (the source's), newKey (the new character's)
function R.AcePlan(root, job, src, me, remap)
	if not R.IsAceDB(root) then return nil end
	local v = root.profileKeys[job.key]
	if type(v) ~= "string" then return nil end
	if job.share then return { { { "profileKeys", job.newKey }, v } } end
	local name, own = R.AceName(v, src, me)
	local profile = root.profiles[v]
	if type(profile) == "table" then
		return { { { "profiles", name }, R.Shape(job.addon, { job.sv, "profiles", v }, profile, nil, src, me, remap, true) or {} },
			{ { "profileKeys", job.newKey }, name } }
	elseif own then
		-- (an empty profile is not saved: its own name, empty)
		return { { { "profileKeys", job.newKey }, name } }
	end
	return { { { "profileKeys", job.newKey }, v } }
end

local function Put(root, writes)
	if type(root) ~= "table" or not writes then return false end
	for _, w in ipairs(writes) do Set(root, w[1], w[2]) end
	return true
end

function R.AceClone(root, job, src, me, remap) return Put(root, R.AcePlan(root, job, src, me, remap)) end

-- GamepadCompanion ------------------------------------------------------------------------------
R.GPC_SV = "GamepadCompanionHapticsDB"
R.GPC_HISTORY = { "navLog", "flightLast", "flightProbe", "fishJournal", "gatherJournal", "fishingWeapons",
	"profiled", "fresh" }
R.GPC_LEARNED = { "hitTiming", "strikes" }

local function GpcProfiles(h)
	local p = type(h) == "table" and h.profiles
	if type(p) == "table" and type(p.use) == "table" and type(p.controls) == "table" and type(p.feel) == "table" then
		return p
	end
end

-- The source's use entry: by its guid, else by "Name-" (not another's guid)
function R.GpcSource(use, src)
	local byName
	for k, u in pairs(use) do
		if type(k) == "string" and type(u) == "table" then
			if src.guid and u.guid == src.guid then return k, u end
			if k:sub(1, #src.name + 1) == src.name .. "-" and (u.guid == nil or u.guid == src.guid)
				and (not byName or k < byName) then
				byName = k
			end
		end
	end
	if byName then return byName, use[byName] end
end

-- The catalog's part for GPC (or none)
function R.GpcPart(tables, src, me)
	local p = GpcProfiles(tables[R.GPC_SV])
	if not p then return nil end
	local key, use = R.GpcSource(p.use, src)
	local controls, feel = use and p.controls[use.controls], use and p.feel[use.feel]
	if type(controls) ~= "table" or type(feel) ~= "table" then return nil end
	return { kind = "gpc", sv = R.GPC_SV, path = { "profiles", "use" }, key = key,
		newKey = me.name .. key:sub(#src.name + 1), size = U.Count(controls) + U.Count(feel),
		label = "Profiles", clone = true }
end

local function FreeName(list, name)
	if list[name] == nil then return name end
	local n = 2
	while list[name .. " " .. n] ~= nil do n = n + 1 end
	return name .. " " .. n
end
R.FreeName = FreeName

local function StripSpells(keys)
	if type(keys) ~= "table" then return end
	for key, layers in pairs(keys) do
		if type(layers) == "string" then
			if layers:find("^spell:") then keys[key] = nil end
		elseif type(layers) == "table" then
			for layer, action in pairs(layers) do
				if type(action) == "string" and action:find("^spell:") then layers[layer] = nil end
			end
			if next(layers) == nil then keys[key] = nil end
		end
	end
end

local function StripLearned(vibration)
	if type(vibration) ~= "table" then return end
	for _, k in ipairs(R.GPC_LEARNED) do vibration[k] = nil end
end

-- A copy of the source's Controls and Feel under the new character's name:
-- what it writes, { { path, value } } inside the save (nothing written)
function R.GpcPlan(h, job, src, me, remap)
	local p = GpcProfiles(h)
	if not p then return nil end
	local key, use = job.key, p.use[job.key]
	if type(use) ~= "table" then key, use = R.GpcSource(p.use, src) end
	if not use or type(p.controls[use.controls]) ~= "table" or type(p.feel[use.feel]) ~= "table" then return nil end
	local newKey = job.newKey or (me.name .. key:sub(#src.name + 1))
	if job.share then
		return { { { "profiles", "use", newKey }, { controls = use.controls, feel = use.feel, guid = me.guid } } }
	end
	local otherClass = Differ(src.class, me.class)
	local controls = U.Copy(p.controls[use.controls], remap)
	local char = type(controls.char) == "table" and controls.char or nil
	if char then
		for _, k in ipairs(R.GPC_HISTORY) do char[k] = nil end
		StripLearned(char.vibration)
		if otherClass then
			StripSpells(char.keys)
			if type(char.padBars) == "table" then char.padBars.stance = nil end
			char.slotMacros = nil
		end
	end
	local feel = U.Copy(p.feel[use.feel], remap)
	StripLearned(feel.vibration)
	if otherClass then feel.spells = nil end
	local cname = FreeName(p.controls, me.name)
	local fname = FreeName(p.feel, me.name)
	return { { { "profiles", "controls", cname }, controls }, { { "profiles", "feel", fname }, feel },
		{ { "profiles", "use", newKey }, { controls = cname, feel = fname, guid = me.guid } } }
end

function R.GpcClone(h, job, src, me, remap) return Put(h, R.GpcPlan(h, job, src, me, remap)) end

return R
