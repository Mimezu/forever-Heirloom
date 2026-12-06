-- Heirloom: keeps each character's things at login and logout, and opens the
-- window on a new character's first login.
local ADDON, ns = ...
local S, A, UI = ns.S, ns.A, ns.UI

local function Say(text) print("|cffdcc28aHeirloom|r " .. text) end

local db
local Watch

local function Init()
	HeirloomDB = type(HeirloomDB) == "table" and HeirloomDB or {}
	db = HeirloomDB
	db.version = 1
	db.chars = type(db.chars) == "table" and db.chars or {}
	db.pending = type(db.pending) == "table" and db.pending or {}
	db.greeted = type(db.greeted) == "table" and db.greeted or {}
	db.brought = type(db.brought) == "table" and db.brought or {}
	db.layoutWait = type(db.layoutWait) == "table" and db.layoutWait or {}
	db.undo = type(db.undo) == "table" and db.undo or {}
end

local function HasOthers(guid)
	for other, c in pairs(db.chars) do
		if other ~= guid and type(c) == "table" and c.game then return true end
	end
	return false
end

-- The other mode's layout from the last bring: selected once the UI is in that
-- mode (checked every 2 s, only while one waits).
local watcher
Watch = function(me)
	db.layoutWait = type(db.layoutWait) == "table" and db.layoutWait or {}
	if watcher or not db.layoutWait[me.guid] then return end
	watcher = C_Timer.NewTicker(2, function()
		local wait = db.layoutWait[me.guid]
		if not wait then watcher:Cancel(); watcher = nil; return end
		local editing = EditModeManagerFrame and EditModeManagerFrame.editModeActive
		if InCombatLockdown() or editing or S.Style() ~= wait.style then return end
		if A.Activate(wait.info) then
			db.layoutWait[me.guid] = nil
			Say(tostring(wait.info.name) .. " is your " .. (wait.style == "pad" and "gamepad" or "keyboard") .. " layout")
		end
	end)
end

local function AfterLogin()
	local me = S.Me()
	if not me then return end
	local fresh = db.chars[me.guid] == nil
	S.Take(db, true)

	-- (registered now, so it runs after the other addons' logout code)
	local logout = CreateFrame("Frame")
	logout:RegisterEvent("PLAYER_LOGOUT")
	logout:SetScript("OnEvent", function() pcall(S.Take, db, true, true) end)

	-- Edit Mode changes: keep the active layout of the mode in use
	local function Retake() C_Timer.After(1, function() pcall(S.Take, db, false) end) end
	if C_EditMode and hooksecurefunc then hooksecurefunc(C_EditMode, "SetActiveLayout", Retake) end
	-- (and the input mode switching: each mode keeps its own active layout)
	local modes = CreateFrame("Frame")
	for _, e in ipairs({ "GAME_PAD_ACTIVE_CHANGED", "EDIT_MODE_LAYOUTS_UPDATED" }) do pcall(modes.RegisterEvent, modes, e) end
	modes:SetScript("OnEvent", function()
		if S.Style() ~= S.lastStyle then Retake() end
	end)
	Watch(me)

	local brought = db.brought[me.guid]
	local tell = brought and not brought.told
	if tell then
		brought.told = true
		Say(brought.count .. " brought · /heirloom undo")
		if brought.said then Say(brought.said) end
	end
	if db.dropped then
		Say(db.dropped .. " addon saves skipped (addon off)")
		db.dropped = nil
	end
	if db.stopped then
		Say("Stopped: " .. db.stopped .. " is another character's · nothing written")
		db.stopped = nil
	end
	if db.tooBig then
		Say("Too big to undo, not brought: " .. table.concat(db.tooBig, ", "))
		db.tooBig = nil
	end
	if db.undone and db.undone[me.guid] then
		Say("Undone")
		db.undone = nil
	end

	if db.pending[me.guid] then
		A.Finish(db)
		if A.PendingReady(db) > 0 then UI.Open() end
	elseif tell and type(db.undo[me.guid]) == "table" and #(db.undo[me.guid].items or {}) > 0 then
		UI.OpenBrought()
	elseif fresh and (me.level or 99) <= 10 and not db.greeted[me.guid] and HasOthers(me.guid) then
		db.greeted[me.guid] = true
		UI.Open(true)
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		Init()
	elseif event == "PLAYER_ENTERING_WORLD" then
		self:UnregisterEvent("PLAYER_ENTERING_WORLD")
		-- (Edit Mode loads its layouts on this event: give it time)
		C_Timer.After(5, AfterLogin)
	end
end)

SLASH_HEIRLOOM1 = "/heirloom"
SLASH_HEIRLOOM2 = "/heir"
SlashCmdList.HEIRLOOM = function(msg)
	local command, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	command = command:lower()
	if command == "forget" and rest ~= "" then
		for guid, c in pairs(db.chars) do
			if type(c) == "table" and c.name and c.name:lower() == rest:lower() then
				db.chars[guid] = nil
				Say(c.name .. " forgotten")
				return
			end
		end
		Say("No " .. rest)
	elseif command == "undo" then
		if InCombatLockdown() then return end
		if A.Undo(db) then ReloadUI() else Say("Nothing to undo") end
	else
		UI.Toggle()
	end
end
