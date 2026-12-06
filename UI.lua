-- Heirloom: the window. Left, the characters to take from; right, what each
-- one can give. A pick remembers its character, so one new character can take
-- Edit Mode from one and addon settings from another. Bring shows what will
-- come, then applies it and reloads.
local _, ns = ...
local U, C, A, S = ns.U, ns.C, ns.A, ns.S
local UI = {}
ns.UI = UI

local W, H = 800, 560
local HEAD, FOOT, PAD = 72, 64, 16
local LEFT = 214
local CARD_H, CARD_GAP = 54, 6
local ROW_H = 28
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local SERIF = "Interface\\AddOns\\Heirloom\\Fonts\\Alegreya-Bold.ttf"

local GOLD = { 0.86, 0.76, 0.54 }
local TEXT = { 0.93, 0.90, 0.84 }
local DIM = { 0.60, 0.57, 0.52 }

local win, rows, cards, confirm, pad = nil, {}, {}, nil, nil
local state = { src = nil, picks = {}, expanded = {}, offset = 0, cardOffset = 0, cats = {}, others = {}, share = false }
local model = {}
local me

local function Play(kit)
	local id = SOUNDKIT and SOUNDKIT[kit]
	if id then PlaySound(id) end
end

local function DB() return HeirloomDB end

-- Little builders ---------------------------------------------------------------------------
local function Tex(parent, layer, r, g, b, a)
	local t = parent:CreateTexture(nil, layer or "ARTWORK")
	t:SetColorTexture(r, g, b, a or 1)
	return t
end

local function Text(parent, size, color, font, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	fs:SetFont(font or FONT, size, "")
	fs:SetTextColor(color[1], color[2], color[3])
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 0.85)
	fs:SetWordWrap(false)
	return fs
end

local function Border(f, r, g, b, a)
	local t = Tex(f, "BORDER", r, g, b, a); t:SetPoint("TOPLEFT"); t:SetPoint("TOPRIGHT"); t:SetHeight(1)
	t = Tex(f, "BORDER", r, g, b, a); t:SetPoint("BOTTOMLEFT"); t:SetPoint("BOTTOMRIGHT"); t:SetHeight(1)
	t = Tex(f, "BORDER", r, g, b, a); t:SetPoint("TOPLEFT"); t:SetPoint("BOTTOMLEFT"); t:SetWidth(1)
	t = Tex(f, "BORDER", r, g, b, a); t:SetPoint("TOPRIGHT"); t:SetPoint("BOTTOMRIGHT"); t:SetWidth(1)
end

local function Gradient(t, dir, r1, g1, b1, a1, r2, g2, b2, a2)
	t:SetColorTexture(1, 1, 1, 1)
	if CreateColor and t.SetGradient then
		t:SetGradient(dir, CreateColor(r1, g1, b1, a1), CreateColor(r2, g2, b2, a2))
	else
		t:SetColorTexture(r1, g1, b1, a1)
	end
end

-- A faded gold rule
local function Rule(parent, width)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(width, 1)
	local l = f:CreateTexture(nil, "ARTWORK"); l:SetPoint("LEFT"); l:SetSize(width / 2, 1)
	Gradient(l, "HORIZONTAL", GOLD[1], GOLD[2], GOLD[3], 0, GOLD[1], GOLD[2], GOLD[3], 0.45)
	local r = f:CreateTexture(nil, "ARTWORK"); r:SetPoint("RIGHT"); r:SetSize(width / 2, 1)
	Gradient(r, "HORIZONTAL", GOLD[1], GOLD[2], GOLD[3], 0.45, GOLD[1], GOLD[2], GOLD[3], 0)
	return f
end

local function ClassColor(class)
	local c = class and (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS or {})[class]
	if c then return c.r, c.g, c.b end
	return TEXT[1], TEXT[2], TEXT[3]
end

local function Hex(r, g, b) return string.format("|cff%02x%02x%02x", r * 255, g * 255, b * 255) end

local function SetClassIcon(t, class)
	local atlas = class and ("classicon-" .. class:lower())
	if atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
		t:SetAtlas(atlas)
		return
	end
	t:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
	local c = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
	if c then t:SetTexCoord(c[1], c[2], c[3], c[4]) else t:SetTexCoord(0, 1, 0, 1) end
end

local function TextButton(parent, label)
	local b = CreateFrame("Button", nil, parent)
	b.text = Text(b, 11, DIM)
	b.text:SetPoint("CENTER")
	b.text:SetText(label)
	b:SetSize(b.text:GetStringWidth() + 12, 20)
	b:SetScript("OnEnter", function(self) self.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) end)
	b:SetScript("OnLeave", function(self) self.text:SetTextColor(DIM[1], DIM[2], DIM[3]) end)
	return b
end

-- A gold (primary) or quiet button
local function Button(parent, label, primary, width)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width or 150, 34)
	b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
	b.glow = Tex(b, "BORDER", 1, 1, 1, 0); b.glow:SetAllPoints()
	Border(b, GOLD[1], GOLD[2], GOLD[3], primary and 0.9 or 0.35)
	b.text = Text(b, 15, primary and { 0.13, 0.09, 0.05 } or TEXT, SERIF)
	b.text:SetShadowOffset(0, 0)
	b.text:SetPoint("CENTER", 0, 1)
	b.text:SetText(label)
	b.primary = primary
	function b:Paint()
		local on = self:IsEnabled()
		if self.primary and on then
			Gradient(self.bg, "VERTICAL", 0.66, 0.52, 0.30, 1, 0.92, 0.80, 0.55, 1)
			self.text:SetTextColor(0.13, 0.09, 0.05)
		else
			Gradient(self.bg, "VERTICAL", 1, 1, 1, 0.03, 1, 1, 1, 0.07)
			local c = on and TEXT or DIM
			self.text:SetTextColor(c[1], c[2], c[3])
		end
	end
	b:SetScript("OnEnter", function(self) if self:IsEnabled() then self.glow:SetColorTexture(1, 1, 1, 0.08) end end)
	b:SetScript("OnLeave", function(self) self.glow:SetColorTexture(1, 1, 1, 0) end)
	b:SetScript("OnEnable", b.Paint)
	b:SetScript("OnDisable", b.Paint)
	b:Paint()
	return b
end

-- State -----------------------------------------------------------------------------------
-- The realm to fill in for a character (Forever gives addons a blank one): the
-- last one the game gave, else the one its keys in the account saves name.
local function RealmOf(guid)
	if DB().realm then return DB().realm end
	state.realms = state.realms or {}
	if state.realms[guid] == nil then
		local roots = {}
		for i = 1, S.AddonCount() do
			local name = S.AddonName(i)
			if name and C_AddOns.IsAddOnLoaded(name) then
				for _, sv in ipairs(S.SaveNames(name, false)) do
					local v = rawget(_G, sv)
					if type(v) == "table" then roots[#roots + 1] = v end
				end
			end
		end
		state.realms[guid] = U.InferRealm(DB().chars[guid], roots) or false
	end
	return state.realms[guid] or nil
end

local function Cat(guid)
	if not guid then return nil end
	if not state.cats[guid] then
		local addons = {}
		for i = 1, S.AddonCount() do
			local name, title = S.AddonName(i)
			if name then
				addons[#addons + 1] = { name = name, title = title,
					loaded = C_AddOns.IsAddOnLoaded(name),
					icon = C_AddOns.GetAddOnMetadata(name, "IconTexture") }
			end
		end
		local function saves(name)
			local out = {}
			for _, sv in ipairs(S.SaveNames(name, false)) do
				local v = rawget(_G, sv)
				if type(v) == "table" then out[sv] = v end
			end
			return out
		end
		local realm = RealmOf(guid)
		local cat = C.Build(U.WithRealm(DB().chars[guid], realm), U.WithRealm(me, realm), addons, saves, A.APIParts)
		-- (the addon list only where this client lets it be set for one character)
		if cat.list.avail and not S.EnableArg() then
			cat.list.avail, cat.list.detail = false, "Not supported"
		end
		state.cats[guid] = cat
	end
	return state.cats[guid]
end

local function Name(guid)
	local c = guid and DB().chars[guid]
	if not c then return "?" end
	return Hex(ClassColor(c.class)) .. c.name .. "|r"
end

local function StateOf(m)
	local src = state.src
	if m.kind == "addon" then
		local on, other, from = 0, 0, nil
		for _, part in ipairs(m.ref.parts) do
			local p = state.picks[part.id]
			if p == src then on = on + 1 elseif p then other = other + 1; from = p end
		end
		if on > 0 and on == #m.ref.parts then return "on" end
		if on > 0 then return "some" end
		if other > 0 then return "other", from end
		return "off"
	end
	local p = state.picks[m.ref.id]
	if p == src then return "on" end
	if p then return "other", p end
	return "off"
end

-- on: tick its settings parts; an addon with none (history only) gets all of
-- them only on a click of its own (auto: never)
local function PickAddon(entry, on, auto)
	if on then
		local any = false
		for _, part in ipairs(entry.parts) do if part.default then any = true end end
		for _, part in ipairs(entry.parts) do
			if part.default or (not any and not auto) then state.picks[part.id] = state.src end
		end
	else
		for _, part in ipairs(entry.parts) do
			if state.picks[part.id] == state.src then state.picks[part.id] = nil end
		end
	end
end

local function Preselect()
	local cat = Cat(state.src)
	if not cat then return end
	for _, item in ipairs(cat.game) do if item.avail then state.picks[item.id] = state.src end end
	if cat.list.avail then state.picks[cat.list.id] = state.src end
	for _, entry in ipairs(cat.addons) do PickAddon(entry, true, true) end
end

-- Catalogs for every character a pick comes from
local function EnsureCats()
	for _, guid in pairs(state.picks) do Cat(guid) end
end

-- What Bring will do, in order: { label, guid }
local function Chosen()
	EnsureCats()
	local out, addons = {}, {}
	local function Label(id, guid)
		local cat = state.cats[guid]
		local ref = cat and cat.byId[id]
		return ref and ref.label
	end
	for _, def in ipairs(C.GAME) do
		local id = "g:" .. def.key
		if state.picks[id] then out[#out + 1] = { def.label, state.picks[id] } end
	end
	if state.picks["a:list"] then out[#out + 1] = { "Addon list", state.picks["a:list"] } end
	for id, guid in pairs(state.picks) do
		local addon = id:match("^p:([^:]+):")
		if addon then
			local key = addon .. "\0" .. guid
			if not addons[key] then
				addons[key] = true
				local label = Label("addon:" .. addon, guid) or addon
				out[#out + 1] = { label, guid, addon = true }
			end
		end
	end
	table.sort(out, function(x, y)
		if (x.addon or false) ~= (y.addon or false) then return not x.addon end
		if x.addon then return x[1]:lower() < y[1]:lower() end
		return false
	end)
	return out
end

function UI.Count() return #Chosen() end

-- The list ---------------------------------------------------------------------------------
local function BuildModel()
	model = {}
	local cat = Cat(state.src)
	if not cat then return end
	model[#model + 1] = { kind = "head", text = "Game" }
	for _, item in ipairs(cat.game) do model[#model + 1] = { kind = "item", ref = item } end
	model[#model + 1] = { kind = "head", text = "Addons" }
	model[#model + 1] = { kind = "item", ref = cat.list }
	for _, entry in ipairs(cat.addons) do
		model[#model + 1] = { kind = "addon", ref = entry }
		if state.expanded[entry.name] then
			for _, part in ipairs(entry.parts) do
				model[#model + 1] = { kind = "part", ref = part, entry = entry }
			end
		end
	end
end

local function Visible() return #rows end
local function MaxOffset() return math.max(0, #model - Visible()) end

local Draw

local function Toggle(m)
	if not m or m.kind == "head" then return end
	local st = StateOf(m)
	if m.kind == "addon" then
		PickAddon(m.ref, not (st == "on" or st == "some"))
	else
		if m.ref.avail == false then return end
		state.picks[m.ref.id] = (st ~= "on") and state.src or nil
	end
	Play(StateOf(m) == "off" and "IG_MAINMENU_OPTION_CHECKBOX_OFF" or "IG_MAINMENU_OPTION_CHECKBOX_ON")
	Draw()
end

local function Expand(m)
	if not m or m.kind ~= "addon" then return end
	state.expanded[m.ref.name] = not state.expanded[m.ref.name]
	Play("IG_MAINMENU_OPTION_CHECKBOX_ON")
	BuildModel()
	state.offset = math.min(state.offset, MaxOffset())
	Draw()
end

local function PaintToggle(t, st, from)
	t.fill:Hide(); t.dot:Hide(); t.check:Hide()
	if st == "on" then
		t.fill:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.95); t.fill:Show(); t.check:Show()
	elseif st == "some" then
		t.fill:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.45); t.fill:Show()
	elseif st == "other" then
		local c = from and DB().chars[from]
		t.dot:SetColorTexture(ClassColor(c and c.class)); t.dot:Show()
	end
end

local function DrawRow(row, m)
	row.model = m
	row:SetShown(m ~= nil)
	if not m then return end
	local head = m.kind == "head"
	row.padSkip = head or nil
	row.padX = (m.kind == "addon") and function() Expand(row.model) end or nil
	row.head:SetShown(head)
	row.headRule:SetShown(head)
	row.toggle:SetShown(not head)
	row.icon:SetShown(not head and m.kind ~= "part")
	row.label:SetShown(not head)
	row.detail:SetShown(not head)
	row.expand:SetShown(m.kind == "addon")
	row:EnableMouse(not head)
	if head then
		row.head:SetText(m.text)
		row:SetAlpha(1)
		return
	end
	local indent = m.kind == "part" and 26 or 0
	row.toggle:SetPoint("LEFT", 8 + indent, 0)
	row.label:SetPoint("LEFT", (m.kind == "part" and 34 or 58) + indent, 0)
	row.label:SetFont(FONT, m.kind == "part" and 11 or 12, "")
	local ref = m.ref
	row.label:SetText(ref.label)
	if m.kind ~= "part" then
		row.icon:SetTexture(ref.icon or "Interface\\Icons\\INV_Misc_Gear_01")
	end
	local st, from = StateOf(m)
	PaintToggle(row.toggle, st, from)
	local detail
	if st == "other" then
		detail = Name(from)
	elseif m.kind == "addon" then
		detail = #ref.parts == 1 and U.Size(ref.size) or (#ref.parts .. " parts")
		if not ref.loaded then detail = "Off here" end
	elseif m.kind == "part" then
		detail = U.Size(ref.size) .. (ref.full == false and " · part" or "")
	else
		detail = ref.detail
	end
	row.detail:SetText(detail or "")
	row.detail:SetPoint("RIGHT", m.kind == "addon" and -30 or -10, 0)
	row.expand.text:SetText(state.expanded[ref.name] and "–" or "+")
	local usable = ref.avail ~= false
	row:SetAlpha(usable and 1 or 0.38)
end

local function DrawCards()
	local others = state.others
	for i, card in ipairs(cards) do
		local guid = others[state.cardOffset + i]
		local c = guid and DB().chars[guid]
		card.guid = guid
		card:SetShown(c ~= nil)
		if c then
			SetClassIcon(card.icon, c.class)
			card.name:SetText(c.name)
			card.name:SetTextColor(ClassColor(c.class))
			card.line:SetText((c.level or "?") .. " · " .. (c.race or ""))
			card.seen:SetText(U.Ago(c.seen, time()))
			local on = guid == state.src
			card.bar:SetShown(on)
			card.sel:SetShown(on)
		end
	end
	win.empty:SetShown(#others == 0)
	win.emptyHint:SetShown(#others == 0)
end

Draw = function()
	if not win then return end
	BuildModel()
	state.offset = math.max(0, math.min(state.offset, MaxOffset()))
	for i, row in ipairs(rows) do DrawRow(row, model[state.offset + i]) end
	-- scroll thumb
	local max = MaxOffset()
	win.track:SetShown(max > 0)
	win.thumb:SetShown(max > 0)
	if max > 0 then
		local h = win.track:GetHeight()
		local th = math.max(24, h * Visible() / #model)
		win.thumb:SetHeight(th)
		win.thumb:SetPoint("TOP", win.track, "TOP", 0, -(h - th) * state.offset / max)
	end
	DrawCards()
	local n = UI.Count()
	win.bring.text:SetText(n > 0 and ("Bring " .. n) or "Bring")
	win.bring:SetEnabled(n > 0 and not InCombatLockdown())
	win.bring:Paint()
	if pad then pad:Refresh() end
end
UI.Draw = Draw

-- Source -----------------------------------------------------------------------------------
local function Select(guid, quiet)
	if not guid or guid == state.src then return end
	state.src = guid
	state.offset = 0
	if not quiet then Play("IG_CHARACTER_INFO_TAB") end
	Draw()
end

local function Others()
	local list = {}
	for guid, c in pairs(DB().chars) do
		if guid ~= me.guid and type(c) == "table" and c.name then list[#list + 1] = guid end
	end
	table.sort(list, function(x, y)
		local a, b = DB().chars[x], DB().chars[y]
		return (a.seen or 0) > (b.seen or 0)
	end)
	return list
end

-- Confirm ------------------------------------------------------------------------------------
local LINES = 12

-- A picked part that is a named profile (copied or shared)
local function PicksProfiles()
	for id, guid in pairs(state.picks) do
		local cat = state.cats[guid]
		local part = cat and cat.byId[id]
		if part and part.clone then return true end
	end
	return false
end

-- The Edit Mode source whose active layout has no mode yet (kept by 0.1): its name
local function LegacyLayout()
	local guid = state.picks["g:editMode"]
	local c = guid and DB().chars[guid]
	local v = c and c.game and c.game.editMode
	if type(v) == "table" and v.active and (type(v.activeBy) ~= "table" or next(v.activeBy) == nil) then
		return c.name
	end
end

local function PaintShare()
	confirm.share.text:SetText(state.share and "Profiles: Shared" or "Profiles: Own copy")
	confirm.share:SetSize(confirm.share.text:GetStringWidth() + 12, 20)
end

local function ShowConfirm(finish, brought)
	local list = (finish or brought) and {} or Chosen()
	confirm.finish, confirm.brought = finish, brought
	if finish then
		confirm.title:SetText("Almost there")
		confirm.lines[1].left:SetText(finish .. " addon saves left")
		confirm.lines[1].right:SetText("")
		for i = 2, LINES do confirm.lines[i]:Hide() end
		confirm.lines[1]:Show()
		confirm.note:SetText("Reloads")
		confirm.go.text:SetText("Finish")
		confirm.back.text:SetText("Later")
	elseif brought then
		-- after a bring: what changed, and Undo
		confirm.title:SetText("Brought")
		local labels = {}
		for label in pairs(brought.labels or {}) do labels[#labels + 1] = label end
		table.sort(labels, function(x, y) return x:lower() < y:lower() end)
		for i = 1, LINES do
			local line, label = confirm.lines[i], labels[i]
			line:SetShown(label ~= nil)
			if label then line.left:SetText(label); line.right:SetText("") end
		end
		if #labels > LINES then
			confirm.lines[LINES].left:SetText("+" .. (#labels - LINES + 1) .. " more")
		end
		list = labels
		confirm.note:SetText("Undo: addon settings · Reloads")
		confirm.go.text:SetText("Keep")
		confirm.back.text:SetText("Undo")
	else
		confirm.title:SetText("Bring " .. #list)
		-- (what each addon changes, in a few words; too big to undo: left out)
		local preview = A.Preview(DB(), state.picks, state.cats, RealmOf, state.share)
		local what = {}
		for _, c in ipairs(preview.changes) do
			local parts = c[2]
			local text = parts[1] or ""
			if #parts > 1 then text = text .. " +" .. (#parts - 1) end
			what[c[1]] = text
		end
		local big = {}
		for _, label in ipairs(preview.big) do big[label] = true end
		state.stop = preview.stop
		for i = 1, LINES do
			local line, entry = confirm.lines[i], list[i]
			line:SetShown(entry ~= nil)
			if entry then
				local left = entry[1]
				if entry.addon and big[left] then
					left = left .. " · Too big to undo"
				elseif entry.addon and what[left] then
					left = left .. " · " .. what[left]
				elseif entry.addon then
					left = left .. " · Nothing"
				end
				line.left:SetText(left)
				line.right:SetText(Name(entry[2]))
			end
		end
		if #list > LINES then
			confirm.lines[LINES].left:SetText("+" .. (#list - LINES + 1) .. " more")
			confirm.lines[LINES].right:SetText("")
		end
		confirm.note:SetText(state.stop and ("Stopped: " .. tostring(state.stop)) or "Replaces this character's own · Reloads")
		confirm.go.text:SetText("Bring")
		confirm.back.text:SetText("Back")
	end
	confirm.go:SetEnabled(not (state.stop and not finish and not brought))
	local profiles = not finish and not brought and PicksProfiles()
	local legacy = not finish and not brought and LegacyLayout()
	confirm.share:SetShown(profiles and true or false)
	if profiles then PaintShare() end
	confirm.hint:SetShown(legacy and true or false)
	if legacy then confirm.hint:SetText("Layout per mode: log in on " .. legacy .. " once") end
	local shown = finish and 1 or math.max(1, math.min(#list, LINES))
	confirm.card:SetHeight(150 + shown * 20 + (profiles and 30 or 0) + (legacy and 18 or 0))
	confirm:Show()
	Play("IG_MAINMENU_OPEN")
	if pad then pad:Rescope(confirm.go) end
end

local function Go()
	if InCombatLockdown() then return end
	if confirm.finish then
		ReloadUI()
		return
	end
	if confirm.brought then
		confirm:Hide()
		win:Hide()
		return
	end
	if state.stop then return end
	local ok, why = A.Bring(DB(), state.picks, state.cats, RealmOf, state.share)
	if ok then
		Play("IG_BACKPACK_OPEN")
		ReloadUI()
	elseif why then
		confirm.note:SetText(why)
		confirm.go:SetEnabled(false)
	end
end

-- Build ---------------------------------------------------------------------------------------
local function MakeRow(parent, i, width)
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(width, ROW_H)
	row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
	row.slot = i
	row.hover = Tex(row, "BACKGROUND", 1, 1, 1, 0); row.hover:SetAllPoints()
	row:SetScript("OnEnter", function(self) self.hover:SetColorTexture(1, 1, 1, 0.045) end)
	row:SetScript("OnLeave", function(self) self.hover:SetColorTexture(1, 1, 1, 0) end)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:SetScript("OnClick", function(self, button)
		if button == "RightButton" then Expand(self.model) else Toggle(self.model) end
	end)

	row.head = Text(row, 11, GOLD, SERIF)
	row.head:SetPoint("LEFT", 8, -2)
	row.headRule = Tex(row, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.18)
	row.headRule:SetHeight(1)
	row.headRule:SetPoint("LEFT", row.head, "RIGHT", 10, 0)
	row.headRule:SetPoint("RIGHT", -8, -2)

	local t = CreateFrame("Frame", nil, row)
	t:SetSize(16, 16)
	t:SetPoint("LEFT", 8, 0)
	t.bg = Tex(t, "BACKGROUND", 0, 0, 0, 0.35); t.bg:SetAllPoints()
	Border(t, GOLD[1], GOLD[2], GOLD[3], 0.55)
	t.fill = Tex(t, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 1)
	t.fill:SetPoint("TOPLEFT", 2, -2); t.fill:SetPoint("BOTTOMRIGHT", -2, 2)
	t.check = t:CreateTexture(nil, "OVERLAY")
	t.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
	t.check:SetVertexColor(0.12, 0.08, 0.04)
	t.check:SetPoint("CENTER", 0, 0); t.check:SetSize(18, 18)
	t.dot = Tex(t, "OVERLAY", 1, 1, 1, 1)
	t.dot:SetSize(6, 6); t.dot:SetPoint("CENTER")
	row.toggle = t

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(20, 20)
	row.icon:SetPoint("LEFT", 32, 0)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	row.label = Text(row, 12, TEXT)
	row.label:SetPoint("LEFT", 58, 0)
	row.label:SetPoint("RIGHT", -120, 0)
	row.label:SetJustifyH("LEFT")
	row.detail = Text(row, 11, DIM)
	row.detail:SetPoint("RIGHT", -10, 0)
	row.detail:SetJustifyH("RIGHT")

	local e = CreateFrame("Button", nil, row)
	e:SetSize(24, ROW_H)
	e:SetPoint("RIGHT", -2, 0)
	e.text = Text(e, 14, DIM)
	e.text:SetPoint("CENTER")
	e:SetScript("OnClick", function() Expand(row.model) end)
	e:SetScript("OnEnter", function(self) self.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) end)
	e:SetScript("OnLeave", function(self) self.text:SetTextColor(DIM[1], DIM[2], DIM[3]) end)
	e.padSkip = true
	row.expand = e
	return row
end

local function MakeCard(parent, i, width)
	local card = CreateFrame("Button", nil, parent)
	card:SetSize(width, CARD_H)
	card:SetPoint("TOPLEFT", 0, -(i - 1) * (CARD_H + CARD_GAP))
	card.bg = Tex(card, "BACKGROUND", 1, 1, 1, 0.035); card.bg:SetAllPoints()
	card.sel = Tex(card, "BORDER", GOLD[1], GOLD[2], GOLD[3], 0.10); card.sel:SetAllPoints()
	card.bar = Tex(card, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.95)
	card.bar:SetPoint("TOPLEFT"); card.bar:SetPoint("BOTTOMLEFT"); card.bar:SetWidth(3)
	card.hover = Tex(card, "HIGHLIGHT", 1, 1, 1, 0.05); card.hover:SetAllPoints()
	card.icon = card:CreateTexture(nil, "ARTWORK")
	card.icon:SetSize(34, 34)
	card.icon:SetPoint("LEFT", 12, 0)
	card.name = Text(card, 13, TEXT)
	card.name:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 10, -2)
	card.line = Text(card, 11, DIM)
	card.line:SetPoint("BOTTOMLEFT", card.icon, "BOTTOMRIGHT", 10, 2)
	card.seen = Text(card, 10, DIM)
	card.seen:SetPoint("TOPRIGHT", -10, -11)
	card:SetScript("OnClick", function(self) Select(self.guid) end)
	return card
end

local function Build()
	win = CreateFrame("Frame", "HeirloomFrame", UIParent)
	win:SetSize(W, H)
	win:SetPoint("CENTER", 0, 20)
	win:SetFrameStrata("DIALOG")
	win:SetToplevel(true)
	win:EnableMouse(true)
	win:SetMovable(true)
	win:SetClampedToScreen(true)
	win:Hide()
	tinsert(UISpecialFrames, "HeirloomFrame")

	local bg = win:CreateTexture(nil, "BACKGROUND", nil, -8)
	bg:SetAllPoints()
	Gradient(bg, "VERTICAL", 0.035, 0.03, 0.026, 0.97, 0.085, 0.072, 0.058, 0.97)
	local shade = win:CreateTexture(nil, "BACKGROUND", nil, -7)
	shade:SetPoint("TOPLEFT"); shade:SetPoint("TOPRIGHT"); shade:SetHeight(HEAD)
	Gradient(shade, "VERTICAL", 1, 0.85, 0.55, 0, 1, 0.85, 0.55, 0.05)
	Border(win, GOLD[1], GOLD[2], GOLD[3], 0.45)
	local inner = CreateFrame("Frame", nil, win)
	inner:SetPoint("TOPLEFT", 3, -3); inner:SetPoint("BOTTOMRIGHT", -3, 3)
	Border(inner, GOLD[1], GOLD[2], GOLD[3], 0.10)

	-- header
	local drag = CreateFrame("Frame", nil, win)
	drag:SetPoint("TOPLEFT"); drag:SetPoint("TOPRIGHT", -40, 0); drag:SetHeight(HEAD)
	drag:EnableMouse(true)
	drag:RegisterForDrag("LeftButton")
	drag:SetScript("OnDragStart", function() win:StartMoving() end)
	drag:SetScript("OnDragStop", function() win:StopMovingOrSizing() end)

	local frame = win:CreateTexture(nil, "ARTWORK")
	frame:SetSize(44, 44); frame:SetPoint("TOPLEFT", PAD + 2, -14)
	frame:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.6)
	local icon = win:CreateTexture(nil, "OVERLAY")
	icon:SetPoint("TOPLEFT", frame, 1, -1); icon:SetPoint("BOTTOMRIGHT", frame, -1, 1)
	icon:SetTexture("Interface\\Icons\\INV_Box_02")
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	local title = Text(win, 26, GOLD, SERIF)
	title:SetPoint("TOPLEFT", frame, "TOPRIGHT", 14, 2)
	title:SetText("Heirloom")
	win.sub = Text(win, 12, DIM)
	win.sub:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 14, 2)

	local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -6, -6)
	close.padSkip = true

	local rule = Rule(win, W - 2 * PAD)
	rule:SetPoint("TOP", 0, -HEAD)

	-- left: the characters
	local left = CreateFrame("Frame", nil, win)
	left:SetPoint("TOPLEFT", PAD, -(HEAD + 12))
	left:SetPoint("BOTTOMLEFT", PAD, FOOT + 8)
	left:SetWidth(LEFT)
	local from = Text(left, 11, GOLD, SERIF)
	from:SetPoint("TOPLEFT", 4, 0)
	from:SetText("From")
	local list = CreateFrame("Frame", nil, left)
	list:SetPoint("TOPLEFT", 0, -22); list:SetPoint("BOTTOMRIGHT")
	local leftH = H - HEAD - 12 - FOOT - 8 - 22
	for i = 1, math.floor((leftH + CARD_GAP) / (CARD_H + CARD_GAP)) do cards[i] = MakeCard(list, i, LEFT) end
	list:EnableMouseWheel(true)
	list:SetScript("OnMouseWheel", function(_, delta)
		state.cardOffset = math.max(0, math.min(state.cardOffset - delta, #state.others - #cards))
		DrawCards()
	end)
	win.empty = Text(list, 13, TEXT)
	win.empty:SetPoint("TOP", 0, -40)
	win.empty:SetText("No others yet")
	win.emptyHint = Text(list, 11, DIM)
	win.emptyHint:SetPoint("TOP", win.empty, "BOTTOM", 0, -6)
	win.emptyHint:SetText("Log in each once")

	-- right: what to bring
	local right = CreateFrame("Frame", nil, win)
	right:SetPoint("TOPLEFT", left, "TOPRIGHT", PAD + 4, 0)
	right:SetPoint("BOTTOMRIGHT", -PAD, FOOT + 8)
	local rightW = W - PAD * 3 - 4 - LEFT
	local what = Text(right, 11, GOLD, SERIF)
	what:SetPoint("TOPLEFT", 8, 0)
	what:SetText("Heirlooms")
	local none = TextButton(right, "None")
	none:SetPoint("TOPRIGHT", 0, 4)
	local all = TextButton(right, "All")
	all:SetPoint("RIGHT", none, "LEFT", -2, 0)
	all:SetScript("OnClick", function() Preselect(); Play("IG_MAINMENU_OPTION_CHECKBOX_ON"); Draw() end)
	none:SetScript("OnClick", function()
		for id, guid in pairs(state.picks) do if guid == state.src then state.picks[id] = nil end end
		Play("IG_MAINMENU_OPTION_CHECKBOX_OFF")
		Draw()
	end)
	local listFrame = CreateFrame("Frame", nil, right)
	listFrame:SetPoint("TOPLEFT", 0, -22); listFrame:SetPoint("BOTTOMRIGHT", -8, 0)
	local rightH = H - HEAD - 12 - FOOT - 8 - 22
	for i = 1, math.floor(rightH / ROW_H) do rows[i] = MakeRow(listFrame, i, rightW - 8) end
	listFrame:EnableMouseWheel(true)
	listFrame:SetScript("OnMouseWheel", function(_, delta)
		state.offset = math.max(0, math.min(state.offset - delta * 3, MaxOffset()))
		Draw()
	end)
	win.track = Tex(right, "BACKGROUND", 1, 1, 1, 0.05)
	win.track:SetPoint("TOPRIGHT", 0, -22); win.track:SetPoint("BOTTOMRIGHT")
	win.track:SetWidth(2)
	win.thumb = Tex(right, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.5)
	win.thumb:SetWidth(2)
	win.thumb:SetPoint("RIGHT", win.track)

	-- footer
	local foot = Rule(win, W - 2 * PAD)
	foot:SetPoint("BOTTOM", 0, FOOT)
	win.bring = Button(win, "Bring", true, 160)
	win.bring:SetPoint("BOTTOMRIGHT", -PAD, 15)
	win.bring:SetScript("OnClick", function() if UI.Count() > 0 then ShowConfirm() end end)
	local cost = Text(win, 11, DIM)
	cost:SetPoint("RIGHT", win.bring, "LEFT", -14, 0)
	cost:SetText("Reloads")

	-- confirm card
	confirm = CreateFrame("Frame", nil, win)
	confirm:SetAllPoints()
	confirm:SetFrameLevel(win:GetFrameLevel() + 30)
	confirm:EnableMouse(true)
	confirm:Hide()
	local dim = Tex(confirm, "BACKGROUND", 0, 0, 0, 0.72); dim:SetAllPoints()
	local card = CreateFrame("Frame", nil, confirm)
	card:SetSize(420, 200)
	card:SetPoint("CENTER")
	local cbg = card:CreateTexture(nil, "BACKGROUND"); cbg:SetAllPoints()
	Gradient(cbg, "VERTICAL", 0.05, 0.043, 0.036, 1, 0.11, 0.092, 0.07, 1)
	Border(card, GOLD[1], GOLD[2], GOLD[3], 0.6)
	confirm.card = card
	confirm.title = Text(card, 22, GOLD, SERIF)
	confirm.title:SetPoint("TOP", 0, -18)
	local crule = Rule(card, 340)
	crule:SetPoint("TOP", 0, -52)
	confirm.lines = {}
	for i = 1, LINES do
		local line = CreateFrame("Frame", nil, card)
		line:SetSize(340, 20)
		line:SetPoint("TOP", 0, -60 - (i - 1) * 20)
		line.left = Text(line, 12, TEXT); line.left:SetPoint("LEFT")
		line.right = Text(line, 12, TEXT); line.right:SetPoint("RIGHT")
		confirm.lines[i] = line
	end
	confirm.note = Text(card, 11, DIM)
	confirm.note:SetPoint("BOTTOM", 0, 60)
	confirm.hint = Text(card, 11, DIM)
	confirm.hint:SetPoint("BOTTOM", confirm.note, "TOP", 0, 6)
	-- Own copy (default) or Shared: named profiles (GPC, AceDB)
	confirm.share = TextButton(card, "Profiles: Own copy")
	confirm.share:SetPoint("BOTTOM", 0, 94)
	confirm.share:SetScript("OnClick", function()
		state.share = not state.share
		PaintShare()
		Play(state.share and "IG_MAINMENU_OPTION_CHECKBOX_OFF" or "IG_MAINMENU_OPTION_CHECKBOX_ON")
	end)
	confirm.go = Button(card, "Bring", true, 150)
	confirm.go:SetPoint("BOTTOMRIGHT", card, "BOTTOM", -6, 16)
	confirm.go:SetScript("OnClick", Go)
	confirm.back = Button(card, "Back", false, 150)
	confirm.back:SetPoint("BOTTOMLEFT", card, "BOTTOM", 6, 16)
	confirm.back:SetScript("OnClick", function()
		if confirm.brought then
			if not InCombatLockdown() and A.Undo(DB()) then ReloadUI() end
			return
		end
		confirm:Hide(); Play("IG_MAINMENU_CLOSE"); if pad then pad:Rescope(win.bring) end
	end)

	win:SetScript("OnHide", function() Play("IG_CHARACTER_INFO_CLOSE") end)
	win:RegisterEvent("PLAYER_REGEN_DISABLED")
	win:RegisterEvent("PLAYER_REGEN_ENABLED")
	win:SetScript("OnEvent", function() Draw() end)

	UI.AttachPad()
end

-- Pad (MimezuPad, PAD-NAV.md) ---------------------------------------------------------------------
local STEP = { up = -1, down = 1 }

local function Edge(row)
	return function(dir)
		local step = STEP[dir]
		if not (step and row.model) then return false end
		local t = state.offset + row.slot + step
		while model[t] and model[t].kind == "head" do t = t + step end
		if not model[t] then return false end
		local top = (model[t - 1] and model[t - 1].kind == "head") and t - 1 or t
		if t <= state.offset then state.offset = math.max(0, top - 1)
		elseif t > state.offset + Visible() then state.offset = math.min(MaxOffset(), t - Visible()) end
		Draw()
		local target = rows[t - state.offset]
		if not target then return false end
		pad:Set(target)
		return true
	end
end

function UI.AttachPad()
	if type(MimezuPad) ~= "table" or type(MimezuPad.Attach) ~= "function" then return end
	for _, row in ipairs(rows) do row.padEdge = Edge(row) end
	pad = MimezuPad.Attach(win, {
		tabs = function(dir)
			local list, at = state.others, 1
			if #list < 2 then return end
			for i, guid in ipairs(list) do if guid == state.src then at = i end end
			local i = (at - 1 + dir) % #list + 1
			Select(list[i])
			if i <= state.cardOffset or i > state.cardOffset + #cards then
				state.cardOffset = math.max(0, math.min(i - 1, #list - #cards))
				DrawCards()
			end
		end,
		hasGroups = function(popup) return not popup and #model > 0 end,
		groups = function(dir, popup)
			if popup then return false end
			local from = state.offset + 1
			for i, row in ipairs(rows) do if pad.focus == row then from = state.offset + i end end
			local t = from + dir
			while model[t] and model[t].kind ~= "head" do t = t + dir end
			if not model[t] then return false end
			state.offset = math.max(0, math.min(t - 1, MaxOffset()))
			Draw()
			local target = rows[t + 1 - state.offset]
			if target then pad:Set(target) end
			return true
		end,
		popup = function() return confirm:IsShown() and confirm or nil end,
		back = function()
			if confirm:IsShown() then confirm:Hide(); return true end
			return false
		end,
		first = function()
			for _, row in ipairs(rows) do if row:IsShown() and not rawget(row, "padSkip") then return row end end
			return win.bring
		end,
		footer = { win, "BOTTOMLEFT", PAD + 2, 22 },
		words = { PAD3 = "Open" },
	})
end

-- Open ---------------------------------------------------------------------------------------------
function UI.Open(auto)
	me = S.Me()
	if not me then return end
	if not win then Build() end
	-- (fresh: the account saves may have changed since the last look)
	state.cats, state.realms = {}, {}
	state.others = Others()
	if not state.src or not DB().chars[state.src] or state.src == me.guid then
		state.src = state.others[1]
	end
	local r, g, b = ClassColor(me.class)
	win.sub:SetText("for " .. Hex(r, g, b) .. me.name .. "|r  ·  " .. (me.level or "") .. " " .. (me.race or ""))
	if auto and next(state.picks) == nil then Preselect() end
	confirm:Hide()
	Draw()
	win:Show()
	Play("IG_CHARACTER_INFO_OPEN")
	local pending = A.PendingReady(DB())
	if pending > 0 then ShowConfirm(pending) end
end

-- After a bring: the card with what changed, and Undo
function UI.OpenBrought()
	UI.Open()
	local undo = me and type(DB().undo) == "table" and DB().undo[me.guid]
	if win and type(undo) == "table" and not confirm:IsShown() then ShowConfirm(nil, undo) end
end

-- (tests)
function UI.Parts() return win, confirm, rows, cards, state end

function UI.Toggle()
	if win and win:IsShown() then win:Hide() else UI.Open() end
end
