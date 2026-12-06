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
function A.list(v, me)
	local own = { Heirloom = true }
	for i = 1, S.AddonCount() do
		local name = S.AddonName(i)
		if name and not own[name] and v.known[name] then
			if v.on[name] then
				Safe(C_AddOns.EnableAddOn, name, me.name)
			else
				Safe(C_AddOns.DisableAddOn, name, me.name)
			end
		end
	end
	return true
end

-- Addon saves (at logout) -----------------------------------------------------------------------
-- job: { kind = "pc"|"key"|"acedb"|"gpc", addon, sv, src = guid, path, key, newKey, share }
-- Only what is copied is rewritten for the new character (remap); the recipes
-- (Recipes.lua) leave out data, and the new character keeps its own there.
function A.WriteSave(job, db, me)
	local src = job.from or db.chars[job.src]
	if not src then return false end
	local to = job.to or me
	local _, remap = U.Mapper(src, to, job.renames)
	if job.kind == "pc" then
		local snap = src.saves and src.saves[job.addon] and src.saves[job.addon][job.sv]
		if not snap or R.Dropped(job.addon, { job.sv }, src, to) then return false end
		local current = rawget(_G, job.sv)
		local data = R.Shape(job.addon, { job.sv }, snap.data, current, src, to, remap)
		if data == nil then return false end
		if snap.full or type(current) ~= "table" or type(data) ~= "table" then
			_G[job.sv] = data
		else
			for k, v in pairs(data) do current[k] = v end
		end
		return true
	end
	local root = rawget(_G, job.sv)
	if job.kind == "gpc" then return R.GpcClone(root, job, src, to, remap) end
	if job.kind == "acedb" then return R.AceClone(root, job, src, to, remap) end
	local parent = U.Walk(root, job.path, false)
	if not parent or parent[job.key] == nil then return false end
	local full = { job.sv }
	for _, k in ipairs(job.path) do full[#full + 1] = k end
	full[#full + 1] = job.key
	if R.Dropped(job.addon, full, src, to) then return false end
	local data = R.Shape(job.addon, full, parent[job.key], parent[job.newKey], src, to, remap)
	if data == nil then return false end
	parent[job.newKey] = data
	return true
end

function A.Loaded(addon) return C_AddOns.IsAddOnLoaded(addon) end

-- Writes the jobs whose addon is loaded; returns those left for later.
function A.WriteSaves(jobs, db, me)
	local left = {}
	for _, job in ipairs(jobs) do
		if A.Loaded(job.addon) then
			Safe(A.WriteSave, job, db, me)
		else
			left[#left + 1] = job
		end
	end
	return left
end

-- Everything picked: picks = { [id] = srcGuid }, cats = { [srcGuid] = catalog }
local GAME_ORDER = { "macros", "actions", "bindings", "editMode", "chat", "options", "minimap" }

-- realmOf(guid): the realm to fill in for that source (Forever gives blank ones)
-- share: named profiles point at the source's instead of a copy of their own
function A.Bring(db, picks, cats, realmOf, share)
	local me = Me()
	if not me or InCombatLockdown() then return false end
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
	local listSrc = picks["a:list"] and db.chars[picks["a:list"]]
	if listSrc and listSrc.addons then Safe(A.list, listSrc.addons, me) end

	local jobs = {}
	for id, srcGuid in pairs(picks) do
		local part = cats[srcGuid] and cats[srcGuid].byId[id]
		if part and part.kind then
			local realm = realmOf and realmOf(srcGuid)
			jobs[#jobs + 1] = { kind = part.kind, addon = part.addon, sv = part.sv, src = srcGuid,
				path = part.path, key = part.key, newKey = part.newKey, renames = renames[srcGuid],
				share = (share and part.clone) and true or nil,
				from = U.WithRealm(db.chars[srcGuid], realm), to = U.WithRealm(me, realm) }
		end
	end
	-- (the game makes a fresh character's own entries during this session: ours go last)
	local writer = CreateFrame("Frame")
	writer:RegisterEvent("PLAYER_LOGOUT")
	writer:SetScript("OnEvent", function()
		local left = A.WriteSaves(jobs, db, me)
		db.pending[me.guid] = #left > 0 and left or nil
	end)
	db.brought = db.brought or {}
	db.brought[me.guid] = { time = time(), count = ns.UI and ns.UI.Count and ns.UI.Count() or 0 }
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
		local left = A.WriteSaves(jobs, db, me)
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
