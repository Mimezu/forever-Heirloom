-- lua5.1 tests\Util.lua  (from the addon folder)
local ns = {}
assert(loadfile("Util.lua"))("Heirloom", ns)
local U = ns.U
local pass, fail = 0, 0
local function ok(cond, name)
	if cond then pass = pass + 1 else fail = fail + 1; print("FAIL " .. name) end
end

local alb = { guid = "Player-1-AAA", name = "Alberich", last = "Noir", realm = "CAMWOW US2 Realm 11 RP", nrealm = "CAMWOWUS2Realm11RP" }
local cel = { guid = "Player-1-BBB", name = "Celes", last = "Aria", realm = alb.realm, nrealm = alb.nrealm }
local match, remap = U.Mapper(alb, cel)

ok(match("Player-1-AAA") == "Player-1-BBB", "guid")
ok(match("Alberich - CAMWOW US2 Realm 11 RP") == "Celes - CAMWOW US2 Realm 11 RP", "acedb")
ok(match("Alberich-CAMWOW US2 Realm 11 RP") == "Celes-CAMWOW US2 Realm 11 RP", "dash realm")
ok(match("Alberich Noir") == "Celes Aria", "last name")
ok(match("Alberich-Noir") == "Celes-Aria", "dash last")
ok(match("alberich-noir") == "celes-aria", "squashed last")
ok(match("alberich-camwowus2realm11rp") == "celes-camwowus2realm11rp", "squashed realm")
ok(match("activeProfile@Alberich Noir") == "activeProfile@Celes Aria", "prefix@")
ok(match("Alberich") == nil, "bare name never")
ok(match("Alberich 2") == nil, "profile name")
ok(match("Default") == nil, "other")
ok(remap("Default") == "Default", "remap keeps")

-- a character with no last name and the same realm forms never maps realm to itself
local plain = { guid = "Player-1-CCC", name = "Mime", realm = "R", nrealm = "R" }
local m2 = U.Mapper({ guid = "Player-1-DDD", name = "Old", realm = "R", nrealm = "R" }, plain)
ok(m2("Old - R") == "Mime - R", "no last")
ok(m2("Old Noir") == nil, "no last form")

-- scan: AceDB shape, lists skipped, nested found
local sv = {
	profileKeys = { ["Alberich - CAMWOW US2 Realm 11 RP"] = "Alberich - CAMWOW US2 Realm 11 RP", ["Other - R"] = "Default" },
	profiles = { ["Alberich - CAMWOW US2 Realm 11 RP"] = { a = 1, b = { 1, 2 } }, Default = {} },
	runs = { { party = { ["Alberich-Noir"] = true } } },
	deep = { a = { b = { c = { ["Player-1-AAA"] = 5 } } } },
}
local found = U.Scan(sv, match)
ok(#found == 3, "scan count " .. #found)
local byKey = {}
for _, f in ipairs(found) do byKey[table.concat(f.path, ".") .. "." .. f.key] = f end
ok(byKey["profileKeys.Alberich - CAMWOW US2 Realm 11 RP"], "profileKeys")
ok(byKey["profiles.Alberich - CAMWOW US2 Realm 11 RP"].size == 4, "size")
ok(byKey["deep.a.b.c.Player-1-AAA"], "deep")

-- the budget stops a huge save
local huge = {}
for i = 1, 200 do huge["k" .. i] = { ["Player-1-AAA"] = i } end
ok(#U.Scan(huge, match, nil, 50) < 50 and #U.Scan(huge, match) == 200, "scan budget")

-- copy with remap: values that are the source's key become the target's
local copy = U.Copy(sv.profileKeys, remap)
ok(copy["Celes - CAMWOW US2 Realm 11 RP"] == "Celes - CAMWOW US2 Realm 11 RP", "remap value")
ok(copy["Other - R"] == "Default", "others kept")

-- cycles
local cyc = { x = 1 }; cyc.self = cyc
local cc = U.Copy(cyc)
ok(cc.self == cc, "cycle copy")
ok(U.Count(cyc) == 2, "cycle count")

-- snap: small whole, big in parts
local small = { a = 1, b = { 1, 2, 3 } }
local s1 = U.Snap(small)
ok(s1.full and s1.data.b[3] == 3 and s1.data ~= small, "snap small")
local big = { setting = true, opts = { x = 1 }, history = {} }
for i = 1, U.FULL_CAP + 10 do big.history[i] = i end
local s2 = U.Snap(big)
ok(not s2.full and s2.data.setting and s2.data.opts.x == 1 and s2.data.history == nil and s2.dropped == 1, "snap big")
-- restore in parts keeps what is there
local now = { history = { 9 }, setting = false }
local r = U.Restore(now, s2)
ok(r.history[1] == 9 and r.setting == true and r.opts.x == 1, "restore parts")
local r2 = U.Restore(nil, s1)
ok(r2.b[1] == 1, "restore whole")

ok(U.Walk({ a = { b = {} } }, { "a", "b" }) ~= nil, "walk")
local root = {}
U.Walk(root, { "x", "y" }, true)
ok(type(root.x.y) == "table", "walk create")
ok(#U.Split("A, B,C") == 3, "split")
ok(U.Ago(100, 100) == "Today" and U.Ago(0, 86400 * 3) == "3 d", "ago")

print(("Util: %d passed, %d failed"):format(pass, fail))
os.exit(fail == 0 and 0 or 1)
