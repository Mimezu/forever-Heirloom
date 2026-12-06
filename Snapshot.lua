-- Heirloom: what each character has, kept in HeirloomDB.chars[guid] at login
-- and logout so a new character can take it later. Game parts live on
-- Blizzard's servers per character; addon per-character saves load only for
-- their own character, so both are copied here.
local _, ns = ...
local U = ns.U
local S = {}
ns.S = S

local function Pass(ok, ...)
	if ok then return ... end
	return nil
end
local function Safe(fn, ...)
	if type(fn) ~= "function" then return nil end
	return Pass(pcall(fn, ...))
end
ns.Safe = Safe

local function Plain(v)
	if issecretvalue and issecretvalue(v) then return nil end
	return v
end

-- Who this character is ------------------------------------------------------
function S.Me()
	local guid = Plain(UnitGUID("player"))
	local name, last = Safe(UnitFullName, "player")
	name, last = Plain(name), Plain(last)
	name = (type(name) == "string" and name ~= "") and name or Plain(UnitName("player"))
	if type(guid) ~= "string" or type(name) ~= "string" then return nil end
	local _, class = UnitClass("player")
	local race = UnitRace("player")
	return {
		guid = guid, name = name, last = last,
		realm = Safe(GetRealmName), nrealm = Safe(GetNormalizedRealmName),
		class = class, race = race, level = UnitLevel("player"),
		faction = UnitFactionGroup("player"),
	}
end

-- Edit Mode ---------------------------------------------------------------------
function S.PresetCount()
	local m = EditModePresetLayoutManager
	local presets = m and m.GetCopyOfPresetLayouts and Safe(m.GetCopyOfPresetLayouts, m)
	return type(presets) == "table" and #presets or nil, presets
end

local function CharacterType()
	return Enum and Enum.EditModeLayoutType and Enum.EditModeLayoutType.Character or 2
end

local function EditMode()
	if not (C_EditMode and C_EditMode.GetLayouts) then return nil end
	local data = Safe(C_EditMode.GetLayouts)
	local count, presets = S.PresetCount()
	if type(data) ~= "table" or type(data.layouts) ~= "table" or not count then return nil end
	local out = { layouts = {} }
	for _, layout in ipairs(data.layouts) do
		if layout.layoutType == CharacterType() then out.layouts[#out.layouts + 1] = U.Copy(layout) end
	end
	local active = data.activeLayout
	if type(active) == "number" then
		if active <= count then
			out.active = { preset = active, name = presets[active] and presets[active].layoutName }
		elseif data.layouts[active - count] then
			local layout = data.layouts[active - count]
			out.active = { name = layout.layoutName, character = layout.layoutType == CharacterType() }
		end
	end
	return out
end

-- Key bindings ------------------------------------------------------------------
local function Bindings()
	if not GetNumBindings then return nil end
	local set = Safe(GetCurrentBindingSet)
	local list = {}
	for i = 1, GetNumBindings() do
		local b = { Safe(GetBinding, i) }
		if b[1] and b[3] then
			local entry = { b[1] }
			for j = 3, #b do entry[#entry + 1] = b[j] end
			list[#list + 1] = entry
		end
	end
	return { set = set, list = list }
end

-- Macros and action bars ----------------------------------------------------------
local function Macros()
	local first = (MAX_ACCOUNT_MACROS or 120) + 1
	local last = first + (MAX_CHARACTER_MACROS or 30) - 1
	local out = {}
	for i = first, last do
		local name, icon, body = Safe(GetMacroInfo, i)
		if name then out[#out + 1] = { name = name, icon = icon, body = body } end
	end
	return out
end

local function Actions()
	local out, count = {}, 0
	for slot = 1, 180 do
		if Safe(HasAction, slot) then
			local kind, id, sub = Safe(GetActionInfo, slot)
			if kind == "macro" then
				local name = Safe(GetMacroInfo, id)
				if name then out[slot] = { t = "macro", name = name }; count = count + 1 end
			elseif kind == "spell" or kind == "item" then
				out[slot] = { t = kind, id = id }; count = count + 1
			elseif kind and id then
				out[slot] = { t = kind, id = id, sub = sub }; count = count + 1
			end
		end
	end
	return { slots = out, count = count }
end

-- Chat tabs -------------------------------------------------------------------------
local function Chat()
	if not GetChatWindowInfo then return nil end
	local out = {}
	for i = 1, (NUM_CHAT_WINDOWS or 10) do
		local name, size, r, g, b, a, shown, _, docked = Safe(GetChatWindowInfo, i)
		if name and (shown or docked or i == 1) and i ~= 2 then
			local w = { index = i, name = name, size = size, color = { r, g, b, a }, groups = {}, channels = {} }
			local groups = { Safe(GetChatWindowMessages, i) }
			for _, group in ipairs(groups) do w.groups[#w.groups + 1] = group end
			local channels = { Safe(GetChatWindowChannels, i) }
			for j = 1, #channels, 2 do
				if type(channels[j]) == "string" then w.channels[#w.channels + 1] = channels[j] end
			end
			out[#out + 1] = w
		end
	end
	return out
end

-- Character options (CVars kept per character), not the passing ones
local SKIP = { "^tracked", "Tracked", "[Cc]ollapsed", "^last", "^num", "^EJ", "closedInfoFrames",
	"Saved", "Seen", "Shown$", "^lfg", "Viewed", "^hard" }
local function Options()
	local all = C_Console and C_Console.GetAllCommands and Safe(C_Console.GetAllCommands)
		or ConsoleGetAllCommands and Safe(ConsoleGetAllCommands)
	local info = C_CVar and C_CVar.GetCVarInfo
	if type(all) ~= "table" or not info then return nil end
	local cvarType = Enum and Enum.ConsoleCommandType and Enum.ConsoleCommandType.Cvar or 0
	local out = {}
	for _, c in ipairs(all) do
		local name = c.command
		if c.commandType == cvarType and type(name) == "string" then
			local value, default, _, perCharacter, locked, secure, readOnly = Safe(info, name)
			if perCharacter and value ~= nil and value ~= default and not (locked or secure or readOnly) then
				local skip = false
				for _, p in ipairs(SKIP) do if name:find(p) then skip = true; break end end
				if not skip then out[name] = value end
			end
		end
	end
	return out
end

-- Addons on this character ----------------------------------------------------------
function S.AddonCount() return C_AddOns and C_AddOns.GetNumAddOns() or 0 end

function S.AddonName(i)
	local name, title = C_AddOns.GetAddOnInfo(i)
	return name, title
end

local function AddonList(me)
	if not C_AddOns then return nil end
	local on, known = {}, {}
	for i = 1, S.AddonCount() do
		local name = S.AddonName(i)
		if name then
			known[name] = true
			local state = Safe(C_AddOns.GetAddOnEnableState, name, me.name)
			if type(state) == "number" and state > 0 then on[name] = true end
		end
	end
	return { on = on, known = known }
end

-- An addon's save names: from its .toc when the game gives them, else Known.lua
function S.SaveNames(name, perCharacter)
	local key = perCharacter and "SavedVariablesPerCharacter" or "SavedVariables"
	local list = Safe(C_AddOns.GetAddOnMetadata, name, key)
	if type(list) ~= "string" or list == "" then
		local known = ns.KNOWN and ns.KNOWN[name]
		list = known and known[perCharacter and "pc" or "sv"]
	end
	return U.Split(list)
end

-- Per-character saves of the loaded addons
local function PerCharacter()
	local out = {}
	for i = 1, S.AddonCount() do
		local name = S.AddonName(i)
		if name and name ~= "Heirloom" and C_AddOns.IsAddOnLoaded(name) then
			local svs = S.SaveNames(name, true)
			for _, sv in ipairs(svs) do
				local value = rawget(_G, sv)
				if value ~= nil then
					out[name] = out[name] or {}
					out[name][sv] = U.Snap(value)
				end
			end
		end
	end
	return out
end

-- Keep this character's things; each part fails on its own.
function S.Take(db, withSaves)
	local me = S.Me()
	if not me then return nil end
	local c = db.chars[me.guid] or {}
	db.chars[me.guid] = c
	for k, v in pairs(me) do c[k] = v end
	c.seen = time()
	c.game = c.game or {}
	local parts = { editMode = EditMode, bindings = Bindings, macros = Macros, actions = Actions,
		chat = Chat, options = Options }
	for key, fn in pairs(parts) do
		local value = Safe(fn)
		if value ~= nil then c.game[key] = value end
	end
	local list = Safe(AddonList, me)
	if list then c.addons = list end
	if withSaves then
		local saves = Safe(PerCharacter)
		if saves then c.saves = saves end
	end
	return c
end
