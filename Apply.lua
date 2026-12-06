-- Heirloom: puts the picked things on this character.
-- Game parts apply at once (out of combat). Addon saves are written while
-- logging out or reloading, from a frame registered at that moment, so it
-- runs after every other addon has written its own data; the reload that
-- follows loads them. A save of an addon that is not loaded yet waits in
-- HeirloomDB.pending for the next reload.
local _, ns = ...
local U, S, R = ns.U, ns.S, ns.R
local Safe = ns.Safe
local A = {}
ns.A = A

local function Me() return S.Me() end

-- Edit Mode ----------------------------------------------------------------------------
local function CharacterType()
	return Enum and Enum.EditModeLayoutType and Enum.EditModeLayoutType.Character or 2
end

local function Rename(name, from, to)
	if type(name) ~= "string" or not from or from == "" then return name end
	local a, b = name:find(from, 1, true)
	if not a then return name end
	return name:sub(1, a - 1) .. to .. name:sub(b + 1)
end

-- The layout a snapshot names, as SetActiveLayout's index (presets first).
local function IndexOf(data, count, info)
	if not info then return nil end
	if info.preset then return info.preset <= count and info.preset or nil end
	for i, layout in ipairs(data.layouts) do
		if layout.layoutName == info.name and (layout.layoutType == CharacterType()) == (info.character == true) then
			return count + i
		end
	end
end

-- Makes this layout the active one for the mode the UI is in now.
function A.Activate(info)
	local data = Safe(C_EditMode.GetLayouts)
	local count = S.PresetCount()
	if type(data) ~= "table" or not count then return false end
	local index = IndexOf(data, count, info)
	if not index then return false end
	if data.activeLayout == index then return true end
	if not pcall(C_EditMode.SetActiveLayout, index) then return false end
	local back = Safe(C_EditMode.GetLayouts)
	return back and back.activeLayout == index or false
end

-- The gamepad layout Gamepad Companion made and selected for this character
local function CompanionPad(src)
	local db = rawget(_G, "GamepadCompanionEditModeDB")
	local state = type(db) == "table" and type(db.characters) == "table" and db.characters[src.guid]
	local native = type(state) == "table" and state.native
	if type(native) == "table" and native.status == "selected" and type(native.layoutName) == "string" then
		return { name = native.layoutName, character = true }
	end
end

-- Copies the character layouts (renamed) and selects the active one of each
-- mode: this mode now, the other when the UI next switches to it. Returns ok,
-- the renames, and the wait for the other mode.
function A.editMode(v, src, me)
	local data = Safe(C_EditMode.GetLayouts)
	local count = S.PresetCount()
	if type(data) ~= "table" or type(data.layouts) ~= "table" or not count then return false end
	local maxPerType = Constants and Constants.EditModeConsts and Constants.EditModeConsts.EditModeMaxLayoutsPerType or 5
	local function Find(name)
		for i, layout in ipairs(data.layouts) do
			if layout.layoutName == name and layout.layoutType == CharacterType() then return i end
		end
	end
	local function Mine()
		local n = 0
		for _, layout in ipairs(data.layouts) do if layout.layoutType == CharacterType() then n = n + 1 end end
		return n
	end
	local renames = {}
	for _, layout in ipairs(v.layouts or {}) do
		local copy = U.Copy(layout)
		copy.layoutName = Rename(layout.layoutName, src.name, me.name)
		copy.layoutType = CharacterType()
		renames[layout.layoutName] = copy.layoutName
		local at = Find(copy.layoutName)
		if at then
			data.layouts[at] = copy
		elseif Mine() < maxPerType then
			data.layouts[#data.layouts + 1] = copy
		end
	end
	if not pcall(C_EditMode.SaveLayouts, data) then return false end

	local by = {}
	for k, info in pairs(v.activeBy or {}) do by[k] = info end
	by.pad = by.pad or CompanionPad(src)
	local function Mapped(info)
		if not info then return nil end
		if info.character then return { name = renames[info.name] or info.name, character = true } end
		return { preset = info.preset, name = info.name }
	end
	local now = S.Style()
	local other = now == "pad" and "kbm" or "pad"
	if by[now] then A.Activate(Mapped(by[now])) end
	local wait = by[other] and { style = other, info = Mapped(by[other]) } or nil
	return true, renames, wait
end

-- Key bindings ----------------------------------------------------------------------------
function A.bindings(v)
	local ACCOUNT, CHARACTER = ACCOUNT_BINDINGS or 1, CHARACTER_BINDINGS or 2
	if v.set == ACCOUNT then
		Safe(LoadBindings, ACCOUNT)
		Safe(SaveBindings, ACCOUNT)
		return true
	end
	-- the source's set exactly: free every key, then bind its keys
	for i = 1, GetNumBindings() do
		local b = { Safe(GetBinding, i) }
		for j = 3, #b do if type(b[j]) == "string" then Safe(SetBinding, b[j]) end end
	end
	for _, entry in ipairs(v.list) do
		for j = 2, #entry do Safe(SetBinding, entry[j], entry[1]) end
	end
	Safe(SaveBindings, CHARACTER)
	return true
end

-- Macros, then action bars (they find macros by name) --------------------------------------
function A.macros(v)
	local first = (MAX_ACCOUNT_MACROS or 120) + 1
	local have = {}
	for i = first, first + (MAX_CHARACTER_MACROS or 30) - 1 do
		local name = Safe(GetMacroInfo, i)
		if name then have[name] = true end
	end
	local made = 0
	for _, m in ipairs(v) do
		if not have[m.name] and Safe(CreateMacro, m.name, m.icon, m.body, true) then
			made = made + 1
			have[m.name] = true
		end
	end
	return true, made
end

local PickupSpell = (C_Spell and C_Spell.PickupSpell) or PickupSpell
local PickupItem = (C_Item and C_Item.PickupItem) or PickupItem
local function Known(id)
	return (IsPlayerSpell and Safe(IsPlayerSpell, id)) or (IsSpellKnown and Safe(IsSpellKnown, id))
end

function A.actions(v)
	local placed = 0
	ClearCursor()
	for slot, a in pairs(v.slots or {}) do
		if a.t == "spell" and Known(a.id) then
			Safe(PickupSpell, a.id)
		elseif a.t == "macro" then
			local index = Safe(GetMacroIndexByName, a.name)
			if index and index > 0 then Safe(PickupMacro, index) end
		elseif a.t == "item" then
			Safe(PickupItem, a.id)
		end
		if GetCursorInfo() then
			Safe(PlaceAction, slot)
			placed = placed + 1
			ClearCursor()
		end
	end
	return true, placed
end

-- Chat tabs ------------------------------------------------------------------------------------
function A.chat(v)
	for _, w in ipairs(v) do
		local frame = _G["ChatFrame" .. w.index]
		local shown = frame and select(7, Safe(GetChatWindowInfo, w.index))
		if w.index ~= 1 and not shown then frame = Safe(FCF_OpenNewWindow, w.name, true) end
		if frame then
			Safe(FCF_SetWindowName, frame, w.name)
			if w.size then Safe(FCF_SetChatWindowFontSize, nil, frame, w.size) end
			local c = w.color
			if c and c[1] then
				Safe(FCF_SetWindowColor, frame, c[1], c[2], c[3])
				if c[4] then Safe(FCF_SetWindowAlpha, frame, c[4]) end
			end
			Safe(frame.RemoveAllMessageGroups, frame)
			for _, group in ipairs(w.groups) do Safe(frame.AddMessageGroup, frame, group) end
			Safe(frame.RemoveAllChannels, frame)
			for _, channel in ipairs(w.channels) do Safe(frame.AddChannel, frame, channel) end
		end
	end
	return true
end

-- Options ----------------------------------------------------------------------------------------
function A.options(v)
	local set = 0
	for name, value in pairs(v) do
		if Safe(GetCVar, name) ~= value and Safe(SetCVar, name, value) ~= nil then set = set + 1 end
	end
	return true, set
end

-- Minimap buttons ---------------------------------------------------------------------------------
function A.minimap(v)
	local ldb = LibStub and Safe(LibStub, "LibDBIcon-1.0", true)
	local placed = 0
	for _, b in ipairs(v) do
		if b.ldb then
			local button = type(ldb) == "table" and type(ldb.objects) == "table" and ldb.objects[b.ldb]
			if button then
				if type(button.db) == "table" then
					button.db.minimapPos = b.pos
					button.db.hide = b.hide or nil
				end
				Safe(ldb.Refresh, ldb, b.ldb)
				if b.hide then Safe(ldb.Hide, ldb, b.ldb) else Safe(ldb.Show, ldb, b.ldb) end
				placed = placed + 1
			end
		else
			local f = rawget(_G, b.name)
			if type(f) == "table" and f.ClearAllPoints then
				Safe(f.ClearAllPoints, f)
				for _, p in ipairs(b.points) do
					Safe(f.SetPoint, f, p[1], rawget(_G, p[2]) or rawget(_G, "Minimap"), p[3], p[4], p[5])
				end
				Safe(f.SetShown, f, b.shown)
				if Safe(f.IsMovable, f) then Safe(f.SetUserPlaced, f, true) end
				placed = placed + 1
			end
		end
	end
	return true, placed
end

-- Addon list (applies at the reload) ----------------------------------------------------------
-- Only with the character argument this client answers to (S.EnableArg), each
-- change read back; never without one (that would change every character).
local function StateFor(name, arg) return S.Plain(Safe(C_AddOns.GetAddOnEnableState, name, arg)) end

function A.list(v, me)
	local arg = S.EnableArg()
	if not arg then return false, "Addon list: not supported" end
	local own = { Heirloom = true }
	for i = 1, S.AddonCount() do
		local name = S.AddonName(i)
		if name and not own[name] and v.known[name] then
			local want = v.on[name] and 2 or 0
			if StateFor(name, arg) ~= want then
				if want == 2 then
					Safe(C_AddOns.EnableAddOn, name, arg)
				else
					Safe(C_AddOns.DisableAddOn, name, arg)
				end
				if StateFor(name, arg) ~= want then return false, "Addon list: not supported" end
			end
		end
	end
	return true
end

-- Addon saves (at logout) -----------------------------------------------------------------------
-- job: { kind = "pc"|"key"|"acedb"|"gpc"|"api", addon, sv, src = guid, path, key, newKey, share }
-- Each job is first staged: the writes it would make, { sv, path, value },
-- nothing changed yet. Then every write is checked (A.Check: never under
-- another character's key), the new character's values there are kept for
-- Undo (HeirloomDB.undo), and only then written. One bad write stops them all.
U.UNDO_PART_CAP = 5000  -- values kept for Undo per part; a bigger part is not brought
U.UNDO_CAP = 30000      -- per bring

local function Get(root, path)
	local t = root
	for _, k in ipairs(path) do
		if type(t) ~= "table" then return nil end
		t = t[k]
	end
	return t
end

-- Puts value at sv/path in the game's globals (nil: removes it)
local function Put(sv, path, value)
	if #path == 0 then _G[sv] = value; return end
	if value == nil and type(Get(rawget(_G, sv), { unpack(path, 1, #path - 1) })) ~= "table" then return end
	if type(rawget(_G, sv)) ~= "table" then _G[sv] = {} end
	local t = _G[sv]
	for i = 1, #path - 1 do
		if type(t[path[i]]) ~= "table" then t[path[i]] = {} end
		t = t[path[i]]
	end
	t[path[#path]] = value
end

local function Prefixed(prefix, path)
	local out = {}
	for i, k in ipairs(prefix) do out[i] = k end
	for _, k in ipairs(path) do out[#out + 1] = k end
	return out
end

-- The other characters' keys for this bring (the source's included)
function A.Foreign(db, src, to)
	local list = { src }
	for guid, c in pairs(db.chars or {}) do
		if guid ~= to.guid and type(c) == "table" then
			list[#list + 1] = c
			list[#list + 1] = U.WithRealm(c, to.realm)
		end
	end
	return U.Foreign(to, list)
end

-- A write under another character's key: the key, else nil
function A.Check(writes, foreign)
	for _, w in ipairs(writes) do
		if U.IsForeign(foreign, w.sv) then return w.sv end
		for _, k in ipairs(w.path) do
			if U.IsForeign(foreign, k) then return k end
		end
	end
	return nil
end

-- The writes of one job, or nil
function A.Stage(job, db, me)
	local src = job.from or db.chars[job.src]
	if not src then return nil end
	local to = job.to or me
	local _, remap = U.Mapper(src, to, job.renames)
	local writes = {}
	if job.kind == "pc" then
		local snap = src.saves and src.saves[job.addon] and src.saves[job.addon][job.sv]
		local allowed = R.PcAllowed(job.addon, job.sv)
		if not snap or not allowed or R.Dropped(job.addon, { job.sv }, src, to) then return nil end
		if allowed == "tiny" and (not snap.full or (snap.size or U.Count(snap.data)) > U.DEFAULT_CAP) then return nil end
		local current = rawget(_G, job.sv)
		local data = R.Shape(job.addon, { job.sv }, snap.data, current, src, to, remap)
		if data == nil then return nil end
		if type(current) ~= "table" or type(data) ~= "table" then
			writes[1] = { sv = job.sv, path = {}, value = data }
		else
			-- (key by key: what the new character has and the source has not stays)
			for k, v in pairs(data) do
				if not U.Same(current[k], v) then writes[#writes + 1] = { sv = job.sv, path = { k }, value = v } end
			end
		end
		return writes
	end
	local root = rawget(_G, job.sv)
	local plan
	if job.kind == "gpc" then
		if job.addon ~= "GamepadCompanion" or job.sv ~= R.GPC_SV then return nil end
		plan = R.GpcPlan(root, job, src, to, remap)
	elseif job.kind == "acedb" then
		if not R.AceAllowed(job.addon, job.sv) then return nil end
		plan = R.AcePlan(root, job, src, to, remap)
	elseif job.kind == "key" then
		local parent = U.Walk(root, job.path, false)
		if not parent or parent[job.key] == nil then return nil end
		local full = Prefixed({ job.sv }, job.path)
		full[#full + 1] = job.key
		-- (an account save gives only where its recipe says: never by key alone)
		if not R.KeyAllowed(job.addon, full, to) or R.Dropped(job.addon, full, src, to) then return nil end
		local data = R.Shape(job.addon, full, parent[job.key], parent[job.newKey], src, to, remap)
		if data == nil then return nil end
		local path = Prefixed(job.path, { job.newKey })
		plan = { { path, data } }
	end
	if not plan then return nil end
	for _, w in ipairs(plan) do writes[#writes + 1] = { sv = job.sv, path = w[1], value = w[2] } end
	return writes
end

-- Undo -----------------------------------------------------------------------------------------
-- HeirloomDB.undo[guid] = { at, labels, items = { { sv, path, value, absent } or
-- { sv, path, remove = { ids }, owner } } }: the new character's values before
-- its latest bring.
local function Now() return type(time) == "function" and time() or 0 end

local function UndoOf(db, me, fresh)
	db.undo = type(db.undo) == "table" and db.undo or {}
	if fresh or type(db.undo[me.guid]) ~= "table" then
		db.undo[me.guid] = { at = Now(), items = {}, labels = {} }
	end
	return db.undo[me.guid]
end
A.UndoOf = UndoOf

local function PathKey(sv, path)
	local parts = { sv }
	for _, k in ipairs(path) do parts[#parts + 1] = tostring(k) end
	return table.concat(parts, "\001")
end

-- The undo items of these writes (the first value seen of a place is kept) and their size
local function Keep(writes, undo)
	local have = {}
	for _, item in ipairs(undo.items) do if item.path then have[PathKey(item.sv, item.path)] = true end end
	local items, size = {}, 0
	for _, w in ipairs(writes) do
		local key = PathKey(w.sv, w.path)
		if not have[key] then
			have[key] = true
			local now = Get(rawget(_G, w.sv), w.path)
			if #w.path == 0 then now = rawget(_G, w.sv) end
			size = size + U.Count(now, U.UNDO_CAP + 1)
			items[#items + 1] = { sv = w.sv, path = U.Copy(w.path), value = U.Copy(now), absent = now == nil or nil }
		end
	end
	return items, size
end

local function Label(job)
	return job.label or job.addon
end

-- Writes the jobs whose addon is loaded; returns those left for later, the
-- key that stopped them all (nothing written) if one did, and how many were written.
function A.WriteSaves(jobs, db, me, undo)
	local left, staged = {}, {}
	for _, job in ipairs(jobs) do
		if A.Loaded(job.addon) then
			local writes = Safe(A.Stage, job, db, me)
			if writes and #writes > 0 then
				local bad = A.Check(writes, A.Foreign(db, job.from or db.chars[job.src] or {}, job.to or me))
				if bad then return left, bad end
				staged[#staged + 1] = { job = job, writes = writes }
			end
		else
			left[#left + 1] = job
		end
	end
	undo = undo or UndoOf(db, me)
	local total, written = 0, 0
	for _, item in ipairs(undo.items) do total = total + U.Count(item.value, U.UNDO_CAP + 1) end
	for _, s in ipairs(staged) do
		local items, size = Keep(s.writes, undo)
		-- (too big to keep for Undo: not brought)
		if size <= U.UNDO_PART_CAP and total + size <= U.UNDO_CAP then
			total = total + size
			for _, item in ipairs(items) do undo.items[#undo.items + 1] = item end
			for _, w in ipairs(s.writes) do Put(w.sv, w.path, w.value) end
			undo.labels[Label(s.job)] = true
			written = written + 1
		else
			db.tooBig = db.tooBig or {}
			db.tooBig[#db.tooBig + 1] = Label(s.job)
		end
	end
	return left, nil, written
end

-- One job (tests): staged, checked, kept for Undo, written
function A.WriteSave(job, db, me)
	db.chars = db.chars or {}
	local saveLoaded = A.Loaded
	A.Loaded = function() return true end
	local ok, _, bad, written = pcall(A.WriteSaves, { job }, db, job.to or me, UndoOf(db, job.to or me))
	A.Loaded = saveLoaded
	if not ok or bad then return false, bad end
	return (written or 0) > 0
end

function A.Loaded(addon) return C_AddOns.IsAddOnLoaded(addon) end

-- Puts the new character's values back as they were before its last bring
-- (at logout, like a bring). Returns false when there is none.
function A.Restore(db, me)
	local undo = type(db.undo) == "table" and db.undo[me.guid]
	if type(undo) ~= "table" then return false end
	local foreign = A.Foreign(db, {}, me)
	for _, item in ipairs(undo.items) do
		if A.Check({ item }, foreign) then return false end
	end
	for _, item in ipairs(undo.items) do
		if item.remove then
			local list = Get(rawget(_G, item.sv), item.path)
			if type(list) == "table" then
				local ids = {}
				for _, id in ipairs(item.remove) do ids[id] = true end
				for i = #list, 1, -1 do
					local x = list[i]
					if type(x) == "table" and ids[x.id] and x.owner == item.owner then table.remove(list, i) end
				end
			end
		else
			Put(item.sv, item.path, (not item.absent) and U.Copy(item.value) or nil)
		end
	end
	db.undo[me.guid] = nil
	return true
end

function A.Undo(db)
	local me = Me()
	if not me or type(db.undo) ~= "table" or not db.undo[me.guid] then return false end
	local writer = CreateFrame("Frame")
	writer:RegisterEvent("PLAYER_LOGOUT")
	writer:SetScript("OnEvent", function()
		if A.Restore(db, me) then
			db.pending[me.guid] = nil
			db.undone = { [me.guid] = true }
		end
	end)
	return true
end

-- The addon's own copy functions --------------------------------------------------------------
-- Called at once (only when present, in pcall); their changes are kept for Undo.
local API = {}
A.API = API

local function Owns(c, key)
	for _, f in pairs(U.Forms(c)) do if f == key then return true end end
	return false
end

-- BindCards: the source's character set copied into this one's
API.bindcards = {
	find = function()
		local B = rawget(_G, "BindCards")
		if type(B) ~= "table" or type(B.CopyCharacterSetFrom) ~= "function" then return nil end
		local bdb = type(B.db) == "table" and B.db or rawget(_G, "BindCardsDB")
		if type(bdb) ~= "table" or type(bdb.profiles) ~= "table" then return nil end
		return B, bdb
	end,
	part = function(self, src)
		local B, bdb = self.find()
		local chars = B and type(bdb.selections) == "table" and bdb.selections.characters
		local rec = type(chars) == "table" and src.guid and chars[src.guid]
		local id = type(rec) == "table" and rec.characterProfileId
		local profile = id and bdb.profiles[id]
		if type(profile) ~= "table" or profile.ownerKey ~= src.guid then return nil end
		return { kind = "api", api = "bindcards", sv = "BindCardsDB", path = {}, key = id,
			label = "Character set", size = U.Count(profile.cards) }
	end,
	run = function(self, job, src, me)
		local B, bdb = self.find()
		if not B then return nil end
		local target = Safe(B.GetSelectedProfileSet, B, B.CHARACTER_BINDER_ID)
		if type(target) ~= "table" or target.ownerKey ~= me.guid or bdb.profiles[target.id] ~= target then return nil end
		local source = bdb.profiles[job.key]
		if type(source) ~= "table" or source.ownerKey ~= src.guid or source == target then return nil end
		local items = { { sv = "BindCardsDB", path = { "profiles", target.id }, value = U.Copy(target) } }
		if U.Count(items[1].value, U.UNDO_PART_CAP + 1) > U.UNDO_PART_CAP then return nil, "big" end
		local ok, result = pcall(B.CopyCharacterSetFrom, B, job.key)
		if not ok or not result then return nil end
		return items
	end,
}

-- Halo: the source's own rings copied, owned by this character
API.halo = {
	find = function()
		local H = rawget(_G, "Halo")
		if type(H) ~= "table" or type(H.CopyOwnedRings) ~= "function" then return nil end
		local hdb = type(H.db) == "table" and H.db or rawget(_G, "HaloDB")
		if type(hdb) ~= "table" or type(hdb.rings) ~= "table" then return nil end
		return H, hdb
	end,
	-- (Halo's owner key: "Name-" .. what UnitFullName gives as realm, the last name here)
	key = function(c)
		local rest = (c.last and c.last ~= "") and c.last or c.realm
		return type(c.name) == "string" and type(rest) == "string" and rest ~= "" and (c.name .. "-" .. rest) or nil
	end,
	part = function(self, src)
		local H, hdb = self.find()
		local from = H and self.key(src)
		if not from then return nil end
		local n = 0
		for _, ring in ipairs(hdb.rings) do if type(ring) == "table" and ring.owner == from then n = n + 1 end end
		if n == 0 then return nil end
		return { kind = "api", api = "halo", sv = "HaloDB", path = {}, key = from, label = "Rings", size = n }
	end,
	run = function(self, job, src, me)
		local H, hdb = self.find()
		if not H then return nil end
		local to = Safe(H.CharacterKey)
		if type(to) ~= "string" or not Owns(me, to) or Owns(src, to) then return nil end
		if not Owns(src, job.key) or job.key == to then return nil end
		local before = {}
		for _, ring in ipairs(hdb.rings) do if type(ring) == "table" then before[ring] = true end end
		local ok = pcall(H.CopyOwnedRings, job.key, to)
		if not ok then return nil end
		local ids = {}
		for _, ring in ipairs(hdb.rings) do
			if type(ring) == "table" and not before[ring] and ring.owner == to and ring.id ~= nil then ids[#ids + 1] = ring.id end
		end
		return { { sv = "HaloDB", path = { "rings" }, remove = ids, owner = to } }
	end,
}

-- The parts an addon's copy function offers (Catalog's apis)
function A.APIParts(addon, src, me)
	local api = API[R.API(addon) or ""]
	local part = api and Safe(api.part, api, src, me)
	return part and { part } or {}
end

-- Everything picked: picks = { [id] = srcGuid }, cats = { [srcGuid] = catalog }
local GAME_ORDER = { "macros", "actions", "bindings", "editMode", "chat", "options", "minimap" }

-- The addon jobs of these picks
function A.Jobs(db, picks, cats, realmOf, share, me, renames)
	local jobs = {}
	for id, srcGuid in pairs(picks) do
		local part = cats[srcGuid] and cats[srcGuid].byId[id]
		if part and part.kind then
			local realm = realmOf and realmOf(srcGuid)
			local entry = cats[srcGuid].byId["addon:" .. tostring(part.addon)]
			jobs[#jobs + 1] = { kind = part.kind, addon = part.addon, sv = part.sv, src = srcGuid, api = part.api,
				path = part.path, key = part.key, newKey = part.newKey, renames = renames and renames[srcGuid],
				share = (share and part.clone) and true or nil, label = entry and entry.label or part.addon,
				part = part.label,
				from = U.WithRealm(db.chars[srcGuid], realm), to = U.WithRealm(me, realm) }
		end
	end
	table.sort(jobs, function(x, y) return tostring(x.addon) .. tostring(x.part) < tostring(y.addon) .. tostring(y.part) end)
	return jobs
end

-- What a bring would change, without changing it: { changes = { { label, parts } },
-- big = { labels } (too big to keep for Undo), stop = key (it would stop) }
function A.Preview(db, picks, cats, realmOf, share)
	local me = Me()
	local out = { changes = {}, big = {} }
	if not me then return out end
	local by, order = {}, {}
	for _, job in ipairs(A.Jobs(db, picks, cats, realmOf, share, me)) do
		local fine = true
		if A.Loaded(job.addon) and job.kind ~= "api" then
			local writes = Safe(A.Stage, job, db, me)
			if writes and #writes > 0 then
				local bad = A.Check(writes, A.Foreign(db, job.from, job.to))
				if bad then out.stop = out.stop or bad; fine = false end
				local _, size = Keep(writes, { items = {} })
				if fine and size > U.UNDO_PART_CAP then out.big[#out.big + 1] = job.label; fine = false end
			else
				fine = false
			end
		end
		if fine then
			if not by[job.label] then
				by[job.label] = {}
				order[#order + 1] = job.label
			end
			local list = by[job.label]
			if job.part and not list[job.part] then list[job.part] = true; list[#list + 1] = job.part end
		end
	end
	table.sort(order, function(x, y) return x:lower() < y:lower() end)
	for _, label in ipairs(order) do out.changes[#out.changes + 1] = { label, by[label] } end
	return out
end

-- realmOf(guid): the realm to fill in for that source (Forever gives blank ones)
-- share: named profiles point at the source's instead of a copy of their own
-- Returns false and why when it does nothing.
function A.Bring(db, picks, cats, realmOf, share)
	local me = Me()
	if not me or InCombatLockdown() then return false end
	-- (first the addon saves, dry: one write under another character's key stops it all)
	local jobs = A.Jobs(db, picks, cats, realmOf, share, me)
	for _, job in ipairs(jobs) do
		if A.Loaded(job.addon) and job.kind ~= "api" then
			local writes = Safe(A.Stage, job, db, me)
			local bad = writes and A.Check(writes, A.Foreign(db, job.from, job.to))
			if bad then return false, "Stopped: " .. tostring(bad) end
		end
	end
	local renames = {}
	db.layoutWait = type(db.layoutWait) == "table" and db.layoutWait or {}
	for _, key in ipairs(GAME_ORDER) do
		local srcGuid = picks["g:" .. key]
		local src = srcGuid and db.chars[srcGuid]
		local v = src and src.game and src.game[key]
		if v then
			local ok, a, b = Safe(A[key], v, src, me)
			if key == "editMode" and ok then
				renames[srcGuid] = a
				db.layoutWait[me.guid] = b
			end
		end
	end
	local said
	local listSrc = picks["a:list"] and db.chars[picks["a:list"]]
	if listSrc and listSrc.addons then
		local ok, why = Safe(A.list, listSrc.addons, me)
		if not ok then said = why or "Addon list: not supported" end
	end

	-- one undo per character: this bring's
	local undo = UndoOf(db, me, true)
	db.tooBig = nil
	local saves = {}
	for _, job in ipairs(A.Jobs(db, picks, cats, realmOf, share, me, renames)) do
		if job.kind == "api" then
			local api = API[job.api or ""]
			if api and A.Loaded(job.addon) then
				local ok, items, why = pcall(api.run, api, job, job.from, job.to)
				if ok and items then
					for _, item in ipairs(items) do undo.items[#undo.items + 1] = item end
					undo.labels[Label(job)] = true
				elseif ok and why == "big" then
					db.tooBig = db.tooBig or {}
					db.tooBig[#db.tooBig + 1] = Label(job)
				end
			end
		else
			saves[#saves + 1] = job
		end
	end
	-- (the game makes a fresh character's own entries during this session: ours go last)
	local writer = CreateFrame("Frame")
	writer:RegisterEvent("PLAYER_LOGOUT")
	writer:SetScript("OnEvent", function()
		local left, bad = A.WriteSaves(saves, db, me, undo)
		if bad then
			db.stopped = tostring(bad)
			db.pending[me.guid] = nil
		else
			db.pending[me.guid] = #left > 0 and left or nil
		end
	end)
	db.brought = db.brought or {}
	db.brought[me.guid] = { time = time(), count = ns.UI and ns.UI.Count and ns.UI.Count() or 0, said = said }
	return true
end

-- Pending saves from the last bring, now that their addons may be loaded
function A.Finish(db)
	local me = Me()
	local jobs = me and db.pending[me.guid]
	if not jobs then return false end
	local writer = CreateFrame("Frame")
	writer:RegisterEvent("PLAYER_LOGOUT")
	writer:SetScript("OnEvent", function()
		local left, bad = A.WriteSaves(jobs, db, me)
		if bad then db.stopped = tostring(bad) end
		-- (an addon still off after this: dropped)
		db.pending[me.guid] = nil
		if #left > 0 then db.dropped = #left end
	end)
	return true
end

function A.PendingReady(db)
	local me = Me()
	local jobs = me and db.pending[me.guid]
	if not jobs then return 0 end
	local n = 0
	for _, job in ipairs(jobs) do if A.Loaded(job.addon) then n = n + 1 end end
	return n
end
