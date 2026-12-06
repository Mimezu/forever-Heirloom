-- Heirloom: pure helpers (no game API), tested in tests\Util.lua.
--
-- Characters are found inside other addons' saved data by their key: a GUID,
-- "Name - Realm" (AceDB), "Name-Realm", "Name Last" (Forever gives a last name
-- where the realm goes), "name-last"... A key of the source character becomes
-- the same form of the new one.
local _, ns = ...
ns = ns or {}
local U = {}
ns.U = U

U.FULL_CAP = 3000    -- a per-character save up to this many values is kept whole
U.PART_CAP = 600     -- else only its top-level parts up to this size
U.DEFAULT_CAP = 1500 -- parts bigger than this start unticked (data, not settings)

-- Values in a table, stopping once past limit (nil: count all).
function U.Count(v, limit)
	if type(v) ~= "table" then return 1 end
	local n, seen, stack = 0, {}, { v }
	while #stack > 0 do
		local t = stack[#stack]
		stack[#stack] = nil
		if not seen[t] then
			seen[t] = true
			for _, x in pairs(t) do
				n = n + 1
				if type(x) == "table" then stack[#stack + 1] = x end
			end
			if limit and n > limit then return n end
		end
	end
	return n
end

-- Deep copy; remap(string) rewrites keys and string values.
function U.Copy(v, remap, seen)
	local kind = type(v)
	if kind == "string" then return remap and remap(v) or v end
	if kind ~= "table" then
		if kind == "function" or kind == "userdata" or kind == "thread" then return nil end
		return v
	end
	seen = seen or {}
	if seen[v] then return seen[v] end
	local out = {}
	seen[v] = out
	for k, x in pairs(v) do
		local nk = U.Copy(k, remap, seen)
		if nk ~= nil then out[nk] = U.Copy(x, remap, seen) end
	end
	return out
end

local function Squash(s) return (s:gsub("%s", ""):lower()) end
local function Has(...)
	for i = 1, select("#", ...) do
		local s = select(i, ...)
		if type(s) ~= "string" or s == "" then return false end
	end
	return true
end

-- The ways addons write a character's key; index-aligned between two characters.
local FORMS = {
	function(c) return Has(c.guid) and c.guid end,
	function(c) return Has(c.name, c.realm) and c.name .. " - " .. c.realm end,
	function(c) return Has(c.name, c.nrealm) and c.name .. " - " .. c.nrealm end,
	function(c) return Has(c.name, c.realm) and c.name .. "-" .. c.realm end,
	function(c) return Has(c.name, c.nrealm) and c.name .. "-" .. c.nrealm end,
	function(c) return Has(c.name, c.last) and c.name .. " " .. c.last end,
	function(c) return Has(c.name, c.last) and c.name .. "-" .. c.last end,
	function(c) return Has(c.name, c.last) and Squash(c.name .. "-" .. c.last) end,
	function(c) return Has(c.name, c.nrealm) and Squash(c.name .. "-" .. c.nrealm) end,
	function(c) return Has(c.name, c.realm) and Squash(c.name .. "-" .. c.realm) end,
	-- (Forever gives addons a blank realm: "Name - " and "Name-" are real keys)
	function(c) return Has(c.name) and c.name .. " - " end,
	function(c) return Has(c.name) and c.name .. "-" end,
}

function U.Forms(c)
	local out = {}
	for i, f in ipairs(FORMS) do out[i] = f(c) or nil end
	return out
end

-- match(s): the target's key for a source key, or nil. remap(s): s rewritten
-- (unchanged when it is not a source key).
-- extra: more exact pairs (Edit Mode layouts renamed for the new character).
function U.Mapper(src, dst, extra)
	local a, b, exact = U.Forms(src), U.Forms(dst), {}
	for i = 1, #FORMS do
		if a[i] and b[i] and a[i] ~= b[i] and not exact[a[i]] then exact[a[i]] = b[i] end
	end
	for from, to in pairs(extra or {}) do
		if from ~= to and not exact[from] then exact[from] = to end
	end
	local function match(s)
		if type(s) ~= "string" then return nil end
		if exact[s] then return exact[s] end
		local at = s:find("@", 1, true)
		if at then
			local left, right = s:sub(1, at - 1), s:sub(at + 1)
			if exact[right] then return left .. "@" .. exact[right] end
			if exact[left] then return exact[left] .. "@" .. right end
		end
		return nil
	end
	local function remap(s) return match(s) or s end
	return match, remap
end

-- The realm, when the game gives a blank one: the most used "Name - Realm" (or
-- "Name-Realm", not the last name) among the keys of these saves.
local function Escape(s) return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end
function U.InferRealm(c, roots)
	if not (c and Has(c.name)) then return nil end
	local spaced, dashed = "^" .. Escape(c.name) .. " %- (.+)$", "^" .. Escape(c.name) .. "%-(.+)$"
	local votes, budget, seen = {}, 0, {}
	local function walk(t, depth)
		if depth > 4 or seen[t] or budget < 0 then return end
		seen[t] = true
		for k, v in pairs(t) do
			budget = budget - 1
			if budget < 0 then return end
			if type(k) == "string" then
				local r = k:match(spaced)
				if r then
					votes[r] = (votes[r] or 0) + 2
				else
					r = k:match(dashed)
					if r and r ~= c.last and not r:find("^%s") then votes[r] = (votes[r] or 0) + 1 end
				end
				if type(v) == "table" then walk(v, depth + 1) end
			end
		end
	end
	-- (each save looks at 8000 keys at most)
	for _, root in pairs(roots or {}) do
		if type(root) == "table" then budget = 8000; walk(root, 1) end
	end
	local best, most = nil, 0
	for r, n in pairs(votes) do
		if n > most or (n == most and best and #r > #best) then best, most = r, n end
	end
	return best
end

-- A copy of a character with the realm filled in when blank.
function U.WithRealm(c, realm)
	local out = {}
	for k, v in pairs(c or {}) do out[k] = v end
	if Has(realm) then
		if not Has(out.realm) then out.realm = realm end
		if not Has(out.nrealm) then out.nrealm = (realm:gsub("%s", "")) end
	end
	return out
end

-- The source character's entries inside one saved table: { path, key, newKey,
-- size }. Never descends through number keys (lists are history, not settings)
-- nor into a found entry; looks at most at budget keys (huge saves stay quick).
U.SCAN_BUDGET = 60000
function U.Scan(root, match, maxDepth, budget)
	local out, seen, path = {}, {}, {}
	maxDepth = maxDepth or 5
	budget = budget or U.SCAN_BUDGET
	local function walk(t, depth)
		if depth > maxDepth or seen[t] then return end
		seen[t] = true
		for k, v in pairs(t) do
			budget = budget - 1
			if budget < 0 then return end
			if type(k) == "string" then
				local nk = match(k)
				if nk then
					local p = {}
					for i = 1, #path do p[i] = path[i] end
					out[#out + 1] = { path = p, key = k, newKey = nk, size = U.Count(v, 50000) }
				elseif type(v) == "table" then
					path[#path + 1] = k
					walk(v, depth + 1)
					path[#path] = nil
				end
			end
		end
	end
	if type(root) == "table" then walk(root, 1) end
	table.sort(out, function(x, y)
		local px, py = table.concat(x.path, "/"), table.concat(y.path, "/")
		if px ~= py then return px < py end
		return x.key < y.key
	end)
	return out
end

-- A per-character save, kept whole when small, else its small top-level parts.
function U.Snap(v)
	if type(v) ~= "table" then return { full = true, data = v, size = 1 } end
	local n = U.Count(v, U.FULL_CAP + 1)
	if n <= U.FULL_CAP then return { full = true, data = U.Copy(v), size = n } end
	local data, dropped = {}, 0
	for k, x in pairs(v) do
		if type(x) ~= "table" then
			data[k] = x
		elseif U.Count(x, U.PART_CAP + 1) <= U.PART_CAP then
			data[k] = U.Copy(x)
		else
			dropped = dropped + 1
		end
	end
	return { full = false, data = data, size = U.Count(data), dropped = dropped }
end

-- Put a snapshot back: whole, or its parts over what the save holds now.
function U.Restore(current, snap, remap)
	if snap.full then return U.Copy(snap.data, remap) end
	local out = type(current) == "table" and current or {}
	for k, v in pairs(snap.data) do out[U.Copy(k, remap)] = U.Copy(v, remap) end
	return out
end

-- Deep equal (plain values and tables)
function U.Same(a, b, seen)
	if a == b then return true end
	if type(a) ~= "table" or type(b) ~= "table" then return false end
	seen = seen or {}
	if seen[a] == b then return true end
	seen[a] = b
	for k, v in pairs(a) do if not U.Same(v, b[k], seen) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end

-- The keys of other characters: every form of each, less the target's own
-- (two characters of one name share "Name-"; that key is the target's too).
-- chars: a list of characters (the source among them).
function U.Foreign(target, chars)
	local own, out = {}, {}
	for _, f in pairs(U.Forms(target)) do own[f] = true end
	for _, c in ipairs(chars) do
		if type(c) == "table" and c.guid ~= target.guid then
			for _, f in pairs(U.Forms(c)) do if not own[f] then out[f] = true end end
		end
	end
	return out
end

-- A key that names another character: one of its forms, or "x@form" / "form@x"
function U.IsForeign(foreign, key)
	if type(key) ~= "string" then return false end
	if foreign[key] then return true end
	local at = key:find("@", 1, true)
	if at then return foreign[key:sub(1, at - 1)] == true or foreign[key:sub(at + 1)] == true end
	return false
end

-- Walk to a table by path (create: make missing tables).
function U.Walk(root, path, create)
	local t = root
	for _, k in ipairs(path) do
		if type(t) ~= "table" then return nil end
		if type(t[k]) ~= "table" then
			if not create then return nil end
			t[k] = {}
		end
		t = t[k]
	end
	return type(t) == "table" and t or nil
end

function U.Split(list)
	local out = {}
	if type(list) ~= "string" then return out end
	for name in list:gmatch("[^,%s]+") do out[#out + 1] = name end
	return out
end

-- About how big, for people: "3 KB".
function U.Size(nodes)
	local kb = math.max(1, math.floor((nodes or 0) * 40 / 1024 + 0.5))
	if kb >= 1024 then return string.format("%.1f MB", kb / 1024) end
	return kb .. " KB"
end

-- "Today", "Yesterday", "5 d"
function U.Ago(t, now)
	if not t then return "" end
	local days = math.floor((now - t) / 86400)
	if days <= 0 then return "Today" end
	if days == 1 then return "Yesterday" end
	return days .. " d"
end

return U
