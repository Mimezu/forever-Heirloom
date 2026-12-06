-- lua5.1 tests\Flow.lua  (from the addon folder)
-- Three sessions against a mocked game: Alberich logs in and out; Celes, new,
-- opens the window, brings everything, reloads; then the save of an addon that
-- was off is finished.
local pass, fail = 0, 0
local function ok(cond, name)
	if cond then pass = pass + 1 else fail = fail + 1; print("FAIL " .. name) end
end

local REAL = {}
for k, v in pairs(_G) do REAL[k] = v end

-- The "server": what each character has on Blizzard's side --------------------------------
local server = {
	["Player-1-AAA"] = {
		layouts = { { layoutName = "Alberich Native", layoutType = 2, systems = { { system = 1 } } },
			{ layoutName = "Alberich Gamepad", layoutType = 2, systems = {} } },
		-- presets 1-2, Shared 3, Alberich Native 4, Alberich Gamepad 5; one active per mode
		style = "pad", activeBy = { kbm = 4, pad = 5 },
		bindSet = 2, bindings = { { "MOVEFORWARD", "W" }, { "JUMP", "SPACE", "PAD1" } },
		macros = { { name = "Mount", icon = 1, body = "/cast Horse" } },
		actions = { [1] = { "spell", 6603 }, [2] = { "macro", 121 }, [3] = { "item", 6948 }, [4] = { "spell", 999 } },
		chat = { { "General", 14, true, { "SAY", "GUILD" }, { "Trade", 2 } } },
		cvars = { nameplateMaxDistance = "150", trackedQuests = "v21" },
		addons = { TestAddon = true, OffAddon = true },
		ldb = { TestAddon = { minimapPos = 200 } }, narci = { "RIGHT", "Minimap", "RIGHT", -10, 5 },
	},
	["Player-1-BBB"] = {
		layouts = {}, style = "kbm", activeBy = {}, bindSet = 1, bindings = { { "MOVEFORWARD", "W" } }, macros = {},
		actions = { [1] = { "spell", 6603 } }, chat = { { "General", 12, true, { "SAY" }, {} } },
		cvars = {}, addons = { TestAddon = true },
		ldb = { TestAddon = { minimapPos = 45, hide = true } }, narci = { "TOP", "Minimap", "TOP", 0, 0 },
	},
}
local who = { ["Player-1-AAA"] = { "Alberich", "Noir", "PALADIN", "Dwarf", 36 },
	["Player-1-BBB"] = { "Celes", "Aria", "PRIEST", "Human", 1 } }

-- Mock frames ----------------------------------------------------------------------------
local frames, timers, log, tickers = {}, {}, {}, {}
local M = {}
local function Obj(parent)
	local o = { _shown = true, _scripts = {}, _events = {}, _parent = parent, _enabled = true }
	return setmetatable(o, { __index = function(_, k)
		if M[k] then return M[k] end
		if type(k) == "string" and k:match("^%u") then return function() end end
	end })
end
function M:Show() self._shown = true end
function M:Hide()
	local was = self._shown
	self._shown = false
	if was and self._scripts.OnHide then self._scripts.OnHide(self) end
end
function M:SetShown(on) if on then self:Show() else self:Hide() end end
function M:IsShown() return self._shown end
function M:IsVisible() return self._shown end
function M:SetScript(k, fn) self._scripts[k] = fn end
function M:GetScript(k) return self._scripts[k] end
function M:HookScript(k, fn) local old = self._scripts[k]; self._scripts[k] = function(...) if old then old(...) end fn(...) end end
function M:RegisterEvent(e) self._events[e] = true end
function M:UnregisterEvent(e) self._events[e] = nil end
function M:IsEventRegistered(e) return self._events[e] end
function M:CreateTexture() return Obj(self) end
function M:CreateFontString() return Obj(self) end
function M:CreateAnimationGroup() return Obj(self) end
function M:GetStringWidth() return 40 end
function M:SetText(t) self._text = t end
function M:GetText() return self._text end
function M:IsEnabled() return self._enabled end
function M:SetEnabled(on) self._enabled = on and true or false end
function M:Enable() self._enabled = true end
function M:Disable() self._enabled = false end
function M:GetFrameLevel() return 1 end
function M:GetHeight() return 300 end
function M:GetWidth() return 300 end
function M:GetEffectiveScale() return 1 end
function M:GetParent() return self._parent end
function M:GetName() return self._name end
function M:Click(button) if self._scripts.OnClick then self._scripts.OnClick(self, button or "LeftButton") end end
function M:GetNumPoints() return 0 end
function M:GetChildren() return end
function M:GetRegions() return end

local G = setmetatable({}, { __index = _G })
local function Fire(event, ...)
	for _, f in ipairs(frames) do
		if f._events[event] and f._scripts.OnEvent then f._scripts.OnEvent(f, event, ...) end
	end
end
local function RunTimers()
	while #timers > 0 do
		local list = timers; timers = {}
		for _, fn in ipairs(list) do fn() end
	end
end

-- The game API for one character ------------------------------------------------------------
local broken = false -- (a client that reads no character argument)
local function Game(guid, loaded)
	local s = server[guid]
	local w = who[guid]
	local cursor
	local api = {}
	api.UnitGUID = function() return guid end
	api.UnitFullName = function() return w[1], w[2] end
	api.UnitName = function() return w[1] end
	api.UnitClass = function() return w[3], w[3] end
	api.UnitRace = function() return w[4] end
	api.UnitLevel = function() return w[5] end
	api.UnitFactionGroup = function() return "Alliance" end
	-- (Forever: addons get a blank realm)
	api.GetRealmName = function() return "" end
	api.GetNormalizedRealmName = function() return "" end
	api.time = os.time
	api.issecretvalue = nil
	api.Enum = { EditModeLayoutType = { Preset = 0, Account = 1, Character = 2 }, ConsoleCommandType = { Cvar = 0 } }
	api.EditModePresetLayoutManager = { GetCopyOfPresetLayouts = function() return { { layoutName = "Modern" }, { layoutName = "Classic" } } end }
	api.C_EditMode = {
		GetLayouts = function()
			local l = { { layoutName = "Shared", layoutType = 1, systems = {} } }
			for _, x in ipairs(s.layouts) do l[#l + 1] = x end
			return { layouts = l, activeLayout = s.activeBy[s.style] or 1 }
		end,
		-- (like the game: the active layout given here is not kept)
		SaveLayouts = function(data)
			s.layouts = {}
			for _, x in ipairs(data.layouts) do if x.layoutType == 2 then s.layouts[#s.layouts + 1] = x end end
		end,
		SetActiveLayout = function(i) s.activeBy[s.style] = i end,
	}
	-- minimap buttons: one LibDBIcon, one placed by hand
	local ldbLib = { objects = {} }
	for name, db in pairs(s.ldb) do ldbLib.objects[name] = { db = db } end
	function ldbLib:Refresh() end
	function ldbLib:Show(name) self.objects[name].db.hide = nil end
	function ldbLib:Hide(name) self.objects[name].db.hide = true end
	api.LibStub = function(name) return name == "LibDBIcon-1.0" and ldbLib or nil end
	local narci = { GetName = function() return "Narci_MinimapButton" end, GetNumPoints = function() return 1 end,
		GetPoint = function() local p = s.narci; return p[1], api.Minimap, p[3], p[4], p[5] end,
		IsShown = function() return true end, ClearAllPoints = function() s.narci = {} end,
		SetPoint = function(_, a, rel, b, x, y) s.narci = { a, rel:GetName(), b, x, y } end,
		SetShown = function() end, IsMovable = function() return true end,
		SetUserPlaced = function() s.userPlaced = true end }
	api.Narci_MinimapButton = narci
	api.Minimap = { GetName = function() return "Minimap" end, GetChildren = function() return narci end }
	api.InputUtil = { IsGamepadUIEnabled = function() return s.style == "pad" end }
	api.GetNumBindings = function() return #s.bindings end
	api.GetBinding = function(i) local b = s.bindings[i]; return b[1], "cat", select(2, unpack(b)) end
	api.GetCurrentBindingSet = function() return s.bindSet end
	api.SetBinding = function(key, command)
		for _, b in ipairs(s.bindings) do for j = #b, 2, -1 do if b[j] == key then table.remove(b, j) end end end
		if command then
			local found
			for _, b in ipairs(s.bindings) do if b[1] == command then found = b end end
			if not found then found = { command }; s.bindings[#s.bindings + 1] = found end
			found[#found + 1] = key
		end
		return true
	end
	api.SaveBindings = function(set) s.bindSet = set end
	api.LoadBindings = function() end
	api.ACCOUNT_BINDINGS, api.CHARACTER_BINDINGS = 1, 2
	api.GetMacroInfo = function(i) local m = s.macros[i - 120]; if m then return m.name, m.icon, m.body end end
	api.GetMacroIndexByName = function(n) for i, m in ipairs(s.macros) do if m.name == n then return 120 + i end end return 0 end
	api.CreateMacro = function(n, icon, body, per) s.macros[#s.macros + 1] = { name = n, icon = icon, body = body }; return 120 + #s.macros end
	api.PickupMacro = function(i) cursor = { "macro", i } end
	api.HasAction = function(slot) return s.actions[slot] ~= nil end
	api.GetActionInfo = function(slot) local a = s.actions[slot]; return a[1], a[2] end
	api.ClearCursor = function() cursor = nil end
	api.GetCursorInfo = function() return cursor and cursor[1] end
	api.PlaceAction = function(slot) s.actions[slot] = cursor end
	api.IsPlayerSpell = function(id) return id == 6603 end
	api.C_Spell = { PickupSpell = function(id) cursor = { "spell", id } end }
	api.C_Item = { PickupItem = function(id) cursor = { "item", id } end }
	api.GetChatWindowInfo = function(i)
		local c = s.chat[i]
		if c then return c[1], c[2], 0, 0, 0, 1, c[3], false, true end
		return "", 12, 0, 0, 0, 1, false, false, false
	end
	api.GetChatWindowMessages = function(i) local c = s.chat[i]; if c then return unpack(c[4]) end end
	api.GetChatWindowChannels = function(i) local c = s.chat[i]; if c then return unpack(c[5]) end end
	api.NUM_CHAT_WINDOWS = 3
	local chat1 = { RemoveAllMessageGroups = function() s.chat[1][4] = {} end,
		AddMessageGroup = function(_, g) table.insert(s.chat[1][4], g) end,
		RemoveAllChannels = function() s.chat[1][5] = {} end,
		AddChannel = function(_, c) table.insert(s.chat[1][5], c); table.insert(s.chat[1][5], 1) end }
	api.ChatFrame1 = chat1
	api.FCF_SetWindowName = function(_, n) s.chat[1][1] = n end
	api.FCF_SetChatWindowFontSize = function(_, _, size) s.chat[1][2] = size end
	api.C_Console = { GetAllCommands = function()
		return { { command = "nameplateMaxDistance", commandType = 0 }, { command = "trackedQuests", commandType = 0 },
			{ command = "accountThing", commandType = 0 } } end }
	api.C_CVar = { GetCVarInfo = function(n)
		local v = s.cvars[n] or "0"
		return v, "0", n == "accountThing", n ~= "accountThing", false, false, false end }
	api.GetCVar = function(n) return s.cvars[n] or "0" end
	api.SetCVar = function(n, v) s.cvars[n] = v; return true end
	local list = { "Heirloom", "TestAddon", "OffAddon", "LeakAddon" }
	local meta = { TestAddon = { SavedVariables = "TestAddonDB", SavedVariablesPerCharacter = "TestAddonCharDB" },
		LeakAddon = { SavedVariables = "LeakDB" },
		OffAddon = { SavedVariablesPerCharacter = "OffAddonCharDB" }, Heirloom = { SavedVariables = "HeirloomDB" } }
	api.C_AddOns = {
		GetNumAddOns = function() return #list end,
		-- (like Forever: only "Name-Last" is read as a character; any other
		-- argument gives the account-wide state, 1 = on for some characters)
		GetAddOnInfo = function(i)
			local n = type(i) == "number" and list[i] or i
			local on = n == "Heirloom" or s.addons[n]
			return n, n, "", on and true or false, (not loaded[n] and not on) and "DISABLED" or nil
		end,
		GetAddOnEnableState = function(n, char)
			if n == "Heirloom" then return 2 end
			if not broken and char == w[1] .. "-" .. w[2] then return s.addons[n] and 2 or 0 end
			local some, all = false, true
			for _, x in pairs(server) do if x.addons[n] then some = true else all = false end end
			return all and 2 or some and 1 or 0
		end,
		IsAddOnLoaded = function(n) return loaded[n] or false end,
		GetAddOnMetadata = function(n, k) return meta[n] and meta[n][k] end,
		EnableAddOn = function(n, char)
			if char == nil then for _, x in pairs(server) do x.addons[n] = true end; log.allChars = true
			elseif not broken and char == w[1] .. "-" .. w[2] then s.addons[n] = true end
		end,
		DisableAddOn = function(n, char)
			if char == nil then for _, x in pairs(server) do x.addons[n] = nil end; log.allChars = true
			elseif not broken and char == w[1] .. "-" .. w[2] then s.addons[n] = nil end
		end,
	}
	api.CreateFrame = function(_, name, parent)
		local f = Obj(parent)
		f._name = name
		frames[#frames + 1] = f
		if name then G[name] = f end
		return f
	end
	api.UIParent = Obj()
	api.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end,
		NewTicker = function(_, fn) local t = Obj(); t.fn = fn; tickers[#tickers + 1] = t; return t end }
	api.InCombatLockdown = function() return false end
	api.ReloadUI = function() log.reloaded = true end
	api.PlaySound = function() end
	api.SOUNDKIT = {}
	api.UISpecialFrames = {}
	api.SlashCmdList = {}
	api.tinsert = table.insert
	api.RAID_CLASS_COLORS = { PALADIN = { r = 0.96, g = 0.55, b = 0.73 }, PRIEST = { r = 1, g = 1, b = 1 } }
	api.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
	api.hooksecurefunc = function() end
	api.print = function(...) log.printed = (log.printed or "") .. table.concat({ ... }, " ") .. "\n" end
	api.GetTime = os.clock
	api.IsGamePadCursorControlEnabled = function() return false end
	api.C_GamePad = { IsEnabled = function() return false end }
	return api
end

local saved = { account = {}, perChar = {} }

local function Session(guid, loaded, perCharStart)
	for k in pairs(G) do G[k] = nil end
	frames, timers, tickers = {}, {}, {}
	for k, v in pairs(Game(guid, loaded)) do G[k] = v end
	G._G = G
	-- saved variables
	G.HeirloomDB = saved.account.HeirloomDB
	G.TestAddonDB = saved.account.TestAddonDB or { profileKeys = {}, chars = {} }
	G.LeakDB = saved.account.LeakDB
	local pc = saved.perChar[guid] or perCharStart or {}
	for k, v in pairs(pc) do G[k] = v end
	local ns = {}
	for _, file in ipairs({ "MimezuPad.lua", "Util.lua", "Known.lua", "Snapshot.lua", "Recipes.lua", "Catalog.lua", "Apply.lua", "UI.lua", "Core.lua" }) do
		local chunk = assert(loadfile(file))
		setfenv(chunk, G)
		local good, err = pcall(chunk, "Heirloom", ns)
		if not good then print("load " .. file .. ": " .. tostring(err)); fail = fail + 1 end
	end
	-- TestAddon's recipe: what it may give (LeakAddon has none)
	ns.R.ADDONS.TestAddon = { pc = { "TestAddonCharDB" }, ace = { "TestAddonDB" },
		keys = { "TestAddonDB/chars/*", "TestAddonDB/use/*", "TestAddonDB/books/*" } }
	Fire("ADDON_LOADED", "Heirloom")
	Fire("PLAYER_ENTERING_WORLD")
	RunTimers()
	return ns
end

local function Logout(guid)
	Fire("PLAYER_LOGOUT")
	saved.account.HeirloomDB = G.HeirloomDB
	saved.account.TestAddonDB = G.TestAddonDB
	saved.account.LeakDB = G.LeakDB
	saved.perChar[guid] = { TestAddonCharDB = G.TestAddonCharDB, OffAddonCharDB = G.OffAddonCharDB }
end

-- 1. Alberich plays, with his own settings ---------------------------------------------------
saved.account.TestAddonDB = { profileKeys = { ["Alberich - R"] = "Alberich - R", ["Alberich - "] = "Default" },
	profiles = { ["Alberich - R"] = { scale = 1.2 } }, log = { { who = "Alberich-Noir" } },
	chars = { ["Player-1-AAA"] = { x = 1 }, ["Player-1-BBB"] = { x = 0, mine = true } },
	use = { ["Alberich-R"] = { feel = "Alberich" } },
	-- (like CompanionJournal: a book keyed by the character, and its name stored elsewhere)
	books = { ["alberich-noir"] = { pages = 3, owner = "alberich-noir" } }, meta = { uniqueName = "alberich-noir" } }
-- (the 0.2 incident: an addon without a recipe keeping a character's journal
-- under a squashed key, its owner's name inside)
saved.account.LeakDB = { characters = {
	["alberich-noir"] = { uniqueName = "alberich-noir", pages = 9 },
	["alberich-r"] = { uniqueName = "alberich-noir", pages = 9 },
	["celes-aria"] = { uniqueName = "celes-aria", pages = 1 } } }
local ns = Session("Player-1-AAA", { Heirloom = true, TestAddon = true, OffAddon = true },
	{ TestAddonCharDB = { opt = "alb" }, OffAddonCharDB = { off = "alb" } })
local db = G.HeirloomDB
local alb = db.chars["Player-1-AAA"]
ok(alb and alb.name == "Alberich" and alb.last == "Noir", "snapshot who")
ok(alb.game.editMode and alb.game.editMode.layouts[1].layoutName == "Alberich Native", "snapshot edit mode")
local by = alb.game.editMode.activeBy
ok(by.pad and by.pad.name == "Alberich Gamepad" and by.pad.character and not by.kbm, "snapshot active of the mode in use")
ok(#alb.game.bindings.list == 2 and alb.game.bindings.set == 2, "snapshot bindings")
ok(alb.game.macros[1].name == "Mount", "snapshot macros")
ok(alb.game.actions.slots[2].name == "Mount" and alb.game.actions.count == 4, "snapshot actions")
ok(alb.game.chat[1].groups[2] == "GUILD" and alb.game.chat[1].channels[1] == "Trade", "snapshot chat")
ok(alb.game.options.nameplateMaxDistance == "150" and not alb.game.options.trackedQuests and not alb.game.options.accountThing, "snapshot options")
ok(alb.addons.on.TestAddon and alb.addons.on.OffAddon, "snapshot addon list")
ok(alb.saves.TestAddon.TestAddonCharDB.data.opt == "alb", "snapshot per-char save")
ok(#alb.game.minimap == 2 and alb.game.minimap[1].name == "Narci_MinimapButton" and alb.game.minimap[2].pos == 200, "snapshot minimap")
ok(not G.HeirloomFrame or not G.HeirloomFrame:IsShown(), "no window for an old character")
Logout("Player-1-AAA")

-- 2. Celes, new, without OffAddon loaded --------------------------------------------------------
log = {}
ns = Session("Player-1-BBB", { Heirloom = true, TestAddon = true }, { TestAddonCharDB = { opt = "fresh" } })
local win, confirm, rows, cards, state = ns.UI.Parts()
ok(win and win:IsShown(), "window opens on a new character")
ok(state.src == "Player-1-AAA", "source is Alberich")
ok(cards[1]:IsShown() and cards[1].guid == "Player-1-AAA", "card")
-- a history-only addon is never ticked by itself
local hist = { id = "addon:Hist", name = "Hist", label = "Hist", parts = { { id = "p:Hist:x", default = false } } }
table.insert(state.cats[state.src].addons, hist)
win.bring:GetParent() -- (no-op)
local n = ns.UI.Count()
ok(n == 10, "preselected count " .. n) -- 7 game + list + TestAddon + OffAddon
-- the row model: head, 6 game, head, list, 2 addons
ok(rows[1].model.kind == "head" and rows[2].model.ref.label == "Edit Mode", "rows")
local addonRow
for _, row in ipairs(rows) do if row.model and row.model.kind == "addon" and row.model.ref.name == "TestAddon" then addonRow = row end end
ok(addonRow ~= nil, "addon row")
-- expand and collapse
addonRow.expand:Click()
local parts = 0
for _, row in ipairs(rows) do if row.model and row.model.kind == "part" then parts = parts + 1 end end
ok(parts == 1, "parts shown " .. parts) -- the list ends at the window's 13 rows
ok(#addonRow.model.ref.parts == 6, "TestAddon parts " .. #addonRow.model.ref.parts) -- per-char, books, chars, 2 profileKeys, use (profiles: cloned)
-- untick and tick a part
local partRow
for _, row in ipairs(rows) do if row.model and row.model.kind == "part" then partRow = row; break end end
partRow:Click()
ok(ns.UI.Count() == 10, "count by addon still 10")
partRow:Click()
-- pad edge moves (down from the last game row skips the head)
if rows[7].padEdge then
	local moved = rows[7].padEdge("down")
	ok(moved, "pad edge down")
end
-- bring
win.bring:Click()
ok(confirm:IsShown(), "confirm shown")
ok(confirm.title:GetText() == "Bring 10", "confirm title " .. tostring(confirm.title:GetText()))
ok(confirm.share:IsShown() and confirm.share.text:GetText() == "Profiles: Own copy", "profiles: own copy by default")
confirm.share:Click()
ok(confirm.share.text:GetText() == "Profiles: Shared" and state.share, "profiles: shared")
confirm.share:Click()
ok(not state.share, "profiles: own copy again")
ok(not confirm.hint:IsShown(), "no legacy layout note")
local testLine
for _, line in ipairs(confirm.lines) do
	local t = line:IsShown() and line.left:GetText()
	if t and t:find("^TestAddon") then testLine = t end
end
ok(testLine and testLine:find("TestAddon · ", 1, true), "preview names what changes: " .. tostring(testLine))
local leak = false
for _, e in ipairs(state.cats[state.src].addons) do if e.name == "LeakAddon" then leak = true end end
ok(not leak, "an addon without a recipe: nothing from its account save")
confirm.go:Click()
ok(log.reloaded, "reloaded")
local cel = server["Player-1-BBB"]
ok(cel.layouts[1] and cel.layouts[1].layoutName == "Celes Native", "edit mode renamed")
ok(cel.layouts[2] and cel.layouts[2].layoutName == "Celes Gamepad", "both layouts")
ok(cel.activeBy.kbm == nil, "keyboard: none known, none set")
ok(saved.account.HeirloomDB.layoutWait["Player-1-BBB"].info.name == "Celes Gamepad", "gamepad layout waits for gamepad mode")
ok(cel.bindSet == 2, "bindings character set")
local jump
for _, b in ipairs(cel.bindings) do if b[1] == "JUMP" then jump = b end end
ok(jump and jump[2] == "SPACE" and jump[3] == "PAD1", "bindings copied")
ok(cel.macros[1] and cel.macros[1].name == "Mount", "macro made")
ok(cel.actions[2] and cel.actions[2][1] == "macro" and cel.actions[3][1] == "item" and cel.actions[4] == nil, "actions placed, unknown spell skipped")
ok(cel.chat[1][2] == 14 and cel.chat[1][4][2] == "GUILD" and cel.chat[1][5][1] == "Trade", "chat")
ok(cel.cvars.nameplateMaxDistance == "150", "options")
ok(cel.addons.OffAddon, "addon list enabled OffAddon")
ok(not log.allChars, "addon list never for every character")
ok(server["Player-1-AAA"].addons.TestAddon and server["Player-1-AAA"].addons.OffAddon, "Alberich's list untouched")
ok(cel.ldb.TestAddon.minimapPos == 200 and not cel.ldb.TestAddon.hide, "LibDBIcon button angle and shown")
ok(cel.narci[1] == "RIGHT" and cel.narci[4] == -10 and cel.userPlaced, "placed button moved and kept")
Logout("Player-1-BBB")
local acc = saved.account.TestAddonDB
ok(acc.chars["Player-1-BBB"] and acc.chars["Player-1-BBB"].x == 1, "keyed entry copied")
ok(acc.chars["Player-1-BBB"].mine == true, "the new character's own keys kept")
local lk = saved.account.LeakDB.characters
ok(lk["celes-aria"].pages == 1 and lk["celes-aria"].uniqueName == "celes-aria" and lk["alberich-noir"].pages == 9
	and lk["alberich-r"].uniqueName == "alberich-noir", "CJ incident: an addon without a recipe never copied")
local undo = saved.account.HeirloomDB.undo["Player-1-BBB"]
ok(undo and #undo.items > 0 and undo.labels.TestAddon, "undo kept")
ok(acc.profileKeys["Celes - R"] == "Celes - R", "profile key remapped")
ok(acc.profiles["Celes - R"] and acc.profiles["Celes - R"].scale == 1.2, "profile copied")
ok(acc.profileKeys["Celes - "] == "Default", "blank-realm key copied")
ok(acc.use["Celes-R"] and acc.use["Celes-R"].feel == "Alberich", "Name-Realm key with the inferred realm")
ok(acc.profiles["Alberich - R"].scale == 1.2 and acc.chars["Player-1-AAA"].x == 1, "source untouched")
ok(#acc.log == 1, "lists untouched")
ok(acc.books["celes-aria"] and acc.books["celes-aria"].owner == "celes-aria", "copied entry rewritten inside")
ok(acc.books["alberich-noir"].owner == "alberich-noir", "source entry untouched")
ok(acc.meta.uniqueName == "alberich-noir", "outside the copied entry: never rewritten")
ok(saved.perChar["Player-1-BBB"].TestAddonCharDB.opt == "alb", "per-char save written")
ok(saved.account.HeirloomDB.pending["Player-1-BBB"] and #saved.account.HeirloomDB.pending["Player-1-BBB"] == 1, "OffAddon save waits")

-- 3. Celes after the reload: OffAddon now loaded; the window offers Finish ---------------------
log = {}
cel.style = "pad"
ns = Session("Player-1-BBB", { Heirloom = true, TestAddon = true, OffAddon = true })
ok(#tickers == 1, "watching for gamepad mode")
tickers[1].fn()
ok(cel.activeBy.pad == 2 + 1 + 2, "gamepad layout selected in gamepad mode")
ok(G.HeirloomDB.layoutWait["Player-1-BBB"] == nil, "wait done")
win, confirm = ns.UI.Parts()
ok(log.printed and log.printed:find("10 brought", 1, true) and log.printed:find("/heirloom undo", 1, true),
	"told what came: " .. tostring(log.printed))
ok(win and win:IsShown() and confirm:IsShown() and confirm.go.text:GetText() == "Finish", "finish offered")
confirm.go:Click()
ok(log.reloaded, "finish reloads")
Logout("Player-1-BBB")
ok(saved.perChar["Player-1-BBB"].OffAddonCharDB and saved.perChar["Player-1-BBB"].OffAddonCharDB.off == "alb", "OffAddon save finished")
ok(saved.account.HeirloomDB.pending["Player-1-BBB"] == nil, "nothing pending")

-- 4. Alberich again: no window, Celes now listed --------------------------------------------------
ns = Session("Player-1-AAA", { Heirloom = true, TestAddon = true, OffAddon = true })
win = ns.UI.Parts()
ok(not win, "no window for Alberich")
ok(G.HeirloomDB.chars["Player-1-BBB"].name == "Celes", "Celes kept")

-- 5. Celes undoes the bring (a client without a per-character addon list) ----------------------------
broken = true
log = {}
ns = Session("Player-1-BBB", { Heirloom = true, TestAddon = true, OffAddon = true })
G.SlashCmdList.HEIRLOOM("")
win, confirm, rows, cards, state = ns.UI.Parts()
local list = state.cats[state.src].list
ok(not list.avail and list.detail == "Not supported", "addon list: not supported")
ns.UI.OpenBrought()
ok(confirm:IsShown() and confirm.title:GetText() == "Brought" and confirm.back.text:GetText() == "Undo", "brought card with Undo")
confirm.back:Click()
ok(log.reloaded, "undo reloads")
Logout("Player-1-BBB")
acc = saved.account.TestAddonDB
ok(acc.chars["Player-1-BBB"].x == 0 and acc.chars["Player-1-BBB"].mine == true, "undo: own entry back")
ok(acc.profileKeys["Celes - R"] == nil and acc.profiles["Celes - R"] == nil and acc.profileKeys["Celes - "] == nil,
	"undo: profile and keys gone")
ok(acc.books["celes-aria"] == nil and acc.use["Celes-R"] == nil, "undo: copied entries gone")
ok(saved.perChar["Player-1-BBB"].TestAddonCharDB.opt == "fresh", "undo: per-char save back")
ok(saved.perChar["Player-1-BBB"].OffAddonCharDB == nil, "undo: finished save gone too")
ok(acc.profiles["Alberich - R"].scale == 1.2 and acc.chars["Player-1-AAA"].x == 1 and acc.books["alberich-noir"].pages == 3,
	"undo: source untouched")
ok(saved.account.HeirloomDB.undo["Player-1-BBB"] == nil, "one undo, used")
log = {}
ns = Session("Player-1-BBB", { Heirloom = true, TestAddon = true, OffAddon = true })
ok(log.printed and log.printed:find("Undone", 1, true), "told: undone")
G.SlashCmdList.HEIRLOOM("undo")
ok(not log.reloaded and log.printed:find("Nothing to undo", 1, true), "nothing more to undo")
broken = false

print(("Flow: %d passed, %d failed"):format(pass, fail))
os.exit(fail == 0 and 0 or 1)
