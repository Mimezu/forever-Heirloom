-- Heirloom: what one character can give this one.
--   game items: Edit Mode, action bars, key bindings, macros, chat, options
--   addons: the addon list, then per addon its parts: its per-character save
--   (copied by Snapshot) and the character's entries in its account save
--   (found live by key, U.Scan), only where its recipe allows (Recipes.lua).
local _, ns = ...
local U, R = ns.U, ns.R
local C = {}
ns.C = C

local I = "Interface\\Icons\\"

-- Addons whose parts start unticked: history and collections, not settings.
C.DATA = {
	Auctionator = true, CompanionJournal = true, ForeverDungeonJournal = true, ForeverProfiteer = true,
	LoreForever = true, Mastercraft = true, Narcissus = true, RunLog = true, social_diary = true,
	SpokenContributions = true, Spoken_Bosses = true, Spoken_Places = true, Spoken_Readables = true,
	TenMinuteGoblin = true, WaylaidCost = true, ForeverLevelingBiS = true,
	Details_DataStorage = true, ForeverRestore = true,
}

-- Saves whose parts start ticked whatever their size (settings, not history).
C.SETTINGS = { GamepadCompanionEditModeDB = true }

local GAME = {
	{ key = "editMode", label = "Edit Mode", icon = I .. "INV_Misc_Spyglass_02" },
	{ key = "actions", label = "Action bars", icon = I .. "INV_Misc_Book_09" },
	{ key = "bindings", label = "Key bindings", icon = I .. "INV_Misc_Key_03" },
	{ key = "macros", label = "Macros", icon = I .. "INV_Misc_Note_01" },
	{ key = "chat", label = "Chat tabs", icon = I .. "INV_Letter_02" },
	{ key = "options", label = "Options", icon = I .. "INV_Gizmo_02" },
	{ key = "minimap", label = "Minimap buttons", icon = I .. "INV_Misc_Map_01" },
}
C.GAME = GAME

local function Detail(key, g)
	local v = g and g[key]
	if v == nil then return nil end
	if key == "editMode" then
		local by = v.activeBy or {}
		local shown = by.pad or by.kbm
		if shown and shown.name then return shown.name end
		return #v.layouts > 0 and (#v.layouts .. " layouts") or nil
	elseif key == "bindings" then
		if v.set == 1 then return "Account" end
		return #v.list > 0 and (#v.list .. " keys") or nil
	elseif key == "actions" then
		return v.count > 0 and (v.count .. " slots") or nil
	elseif key == "macros" or key == "chat" or key == "minimap" then
		if #v == 0 then return nil end
		if key == "chat" then return #v .. " tabs" end
		if key == "minimap" then return #v .. " buttons" end
		return tostring(#v)
	elseif key == "options" then
		local n = 0
		for _ in pairs(v) do n = n + 1 end
		return n > 0 and tostring(n) or nil
	end
end

-- An addon list that can be trusted: known per addon, and not the 0.3
-- snapshot that saw every addon as on (the game's account-wide state)
function C.ListSure(list)
	if type(list) ~= "table" or list.unknown or type(list.on) ~= "table" or type(list.known) ~= "table" then
		return false
	end
	local known, same = 0, true
	for name in pairs(list.known) do
		known = known + 1
		if not list.on[name] then same = false end
	end
	if list.sure == nil and same and known > 10 then return false end
	return true
end

function C.Plain(title)
	return (tostring(title or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""))
end

local function PartLabel(part)
	if part.label then return part.label end
	if part.kind == "pc" then return "Character" end
	local at = part.key:find("@", 1, true)
	if at then return part.key:sub(1, at - 1) end
	return part.path[#part.path] or part.sv
end

-- addons: { { name, title, loaded } } (the game's list; tests pass their own)
-- saves(name): the account save tables of a loaded addon, { [svName] = table }
-- apis(name, src, me): parts from the addon's own copy function (Apply.lua)
function C.Build(src, me, addons, saves, apis)
	local cat = { game = {}, addons = {}, byId = {} }
	local g = src.game
	for _, def in ipairs(GAME) do
		local detail = Detail(def.key, g)
		local item = { id = "g:" .. def.key, key = def.key, label = def.label, icon = def.icon,
			detail = detail or "", avail = detail ~= nil }
		cat.game[#cat.game + 1] = item
		cat.byId[item.id] = item
	end
	local on, sure = 0, C.ListSure(src.addons)
	if sure then for _ in pairs(src.addons.on) do on = on + 1 end end
	cat.list = { id = "a:list", label = "Addon list", icon = I .. "INV_Misc_Bag_08",
		detail = sure and (on .. " on") or (src.addons and "Unknown" or ""), avail = sure }
	cat.byId[cat.list.id] = cat.list

	local match = U.Mapper(src, me)
	for _, a in ipairs(addons) do
		-- (data addons are never offered: docs/SHARED-VS-OWN.md)
		if a.name ~= "Heirloom" and not R.Refused(a.name) then
			local parts = {}
			local snaps = src.saves and src.saves[a.name]
			if snaps then
				local names = {}
				for sv in pairs(snaps) do names[#names + 1] = sv end
				table.sort(names)
				for _, sv in ipairs(names) do
					local allowed = R.PcAllowed(a.name, sv)
					local size = allowed and not R.Dropped(a.name, { sv }, src, me)
						and R.Size(a.name, { sv }, snaps[sv].data, src, me) or 0
					-- (no recipe: a tiny save whole, or nothing)
					if allowed == "tiny" and (size > U.DEFAULT_CAP or not snaps[sv].full) then size = 0 end
					if size > 0 then
						parts[#parts + 1] = { kind = "pc", sv = sv, size = size, full = snaps[sv].full }
					end
				end
			end
			-- (account saves: only where a recipe says; never by key alone)
			if a.loaded and saves and R.Known(a.name) then
				local tables = saves(a.name)
				local names = {}
				for sv in pairs(tables) do names[#names + 1] = sv end
				table.sort(names)
				for _, sv in ipairs(names) do
					local root = tables[sv]
					local ace = R.IsAceDB(root)
					for _, found in ipairs(U.Scan(root, match)) do
						found.kind, found.sv = "key", sv
						local at = #found.path == 1 and found.path[1]
						local full = { sv }
						for _, k in ipairs(found.path) do full[#full + 1] = k end
						full[#full + 1] = found.key
						if ace and at == "profileKeys" then
							-- (cloned or shared at Bring: R.AceClone)
							if R.AceAllowed(a.name, sv) then
								found.kind, found.label, found.clone = "acedb", "Profile", true
								parts[#parts + 1] = found
							end
						elseif not (ace and at == "profiles") and R.KeyAllowed(a.name, full, me)
							and not R.Dropped(a.name, full, src, me) then
							local parent = U.Walk(root, found.path, false)
							found.size = R.Size(a.name, full, parent and parent[found.key], src, me)
							if found.size > 0 then parts[#parts + 1] = found end
						end
					end
				end
				local gpc = a.name == "GamepadCompanion" and R.GpcPart(tables, src, me)
				if gpc then parts[#parts + 1] = gpc end
				for _, part in ipairs(apis and R.API(a.name) and apis(a.name, src, me) or {}) do
					parts[#parts + 1] = part
				end
			end
			if #parts > 0 then
				local entry = { id = "addon:" .. a.name, name = a.name, label = C.Plain(a.title or a.name),
					icon = a.icon, loaded = a.loaded, parts = parts, size = 0 }
				for _, part in ipairs(parts) do
					part.id = "p:" .. a.name .. ":" .. part.kind .. ":" .. part.sv .. ":"
						.. table.concat(part.path or {}, "/") .. ":" .. (part.key or "")
					part.addon = a.name
					part.label = PartLabel(part)
					part.default = C.SETTINGS[part.sv] or part.clone
						or ((part.size or 0) <= U.DEFAULT_CAP and not C.DATA[a.name])
					entry.size = entry.size + (part.size or 0)
					cat.byId[part.id] = part
				end
				cat.addons[#cat.addons + 1] = entry
				cat.byId[entry.id] = entry
			end
		end
	end
	table.sort(cat.addons, function(x, y) return x.label:lower() < y.label:lower() end)
	return cat
end
