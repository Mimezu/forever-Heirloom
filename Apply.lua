-- Heirloom: puts the picked things on this character.
-- Game parts apply at once (out of combat). Addon saves are written while
-- logging out or reloading, from a frame registered at that moment, so it
-- runs after every other addon has written its own data; the reload that
-- follows loads them. A save of an addon that is not loaded yet waits in
-- HeirloomDB.pending for the next reload.
local _, ns = ...
local U, S = ns.U, ns.S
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

function A.editMode(v, src, me)
	local data = Safe(C_EditMode.GetLayouts)
	local count, presets = S.PresetCount()
	if type(data) ~= "table" or type(data.layouts) ~= "table" or not count then return false end
	local maxPerType = Constants and Constants.EditModeConsts and Constants.EditModeConsts.EditModeMaxLayoutsPerType or 5
	local function Find(name, character)
		for i, layout in ipairs(data.layouts) do
			if layout.layoutName == name and (layout.layoutType == CharacterType()) == character then return i end
		end
	end
	local function Mine()
		local n = 0
		for _, layout in ipairs(data.layouts) do if layout.layoutType == CharacterType() then n = n + 1 end end
		return n
	end
	local names = {}
	for _, layout in ipairs(v.layouts or {}) do
		local copy = U.Copy(layout)
		copy.layoutName = Rename(layout.layoutName, src.name, me.name)
		copy.layoutType = CharacterType()
		names[layout.layoutName] = copy.layoutName
		local at = Find(copy.layoutName, true)
		if at then
			data.layouts[at] = copy
		elseif Mine() < maxPerType then
			data.layouts[#data.layouts + 1] = copy
		end
	end
	local active = v.active
	if active then
		if active.preset and active.preset <= count then
			data.activeLayout = active.preset
		else
			local at = active.character and Find(names[active.name] or active.name, true)
				or Find(active.name, false)
			if at then data.activeLayout = count + at end
		end
	end
	local ok = pcall(C_EditMode.SaveLayouts, data)
	return ok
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
-- job: { kind = "pc"|"key", addon, sv, src = guid, path, key, newKey }
function A.WriteSave(job, db, me)
	local src = db.chars[job.src]
	if not src then return false end
	local _, remap = U.Mapper(src, me)
	if job.kind == "pc" then
		local snap = src.saves and src.saves[job.addon] and src.saves[job.addon][job.sv]
		if not snap then return false end
		_G[job.sv] = U.Restore(rawget(_G, job.sv), snap, remap)
		return true
	end
	local root = rawget(_G, job.sv)
	local parent = U.Walk(root, job.path, false)
	if not parent or parent[job.key] == nil then return false end
	parent[job.newKey] = U.Copy(parent[job.key], remap)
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
local GAME_ORDER = { "macros", "actions", "bindings", "editMode", "chat", "options" }

function A.Bring(db, picks, cats)
	local me = Me()
	if not me or InCombatLockdown() then return false end
	local done = {}
	for _, key in ipairs(GAME_ORDER) do
		local srcGuid = picks["g:" .. key]
		local src = srcGuid and db.chars[srcGuid]
		local v = src and src.game and src.game[key]
		if v then done[#done + 1] = { key, Safe(A[key], v, src, me) and true or false } end
	end
	local listSrc = picks["a:list"] and db.chars[picks["a:list"]]
	if listSrc and listSrc.addons then Safe(A.list, listSrc.addons, me) end

	local jobs = {}
	for id, srcGuid in pairs(picks) do
		local part = cats[srcGuid] and cats[srcGuid].byId[id]
		if part and part.kind then
			jobs[#jobs + 1] = { kind = part.kind, addon = part.addon, sv = part.sv, src = srcGuid,
				path = part.path, key = part.key, newKey = part.newKey }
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
