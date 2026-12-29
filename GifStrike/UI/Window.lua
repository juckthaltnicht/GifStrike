-- The settings window: triggers, library, groups, settings, add GIFs, news.
local _, ns = ...

local UI = ns.UI
local C = UI.Colors
local W, H, NAV, TOP = 1020, 640, 176, 50
local PW, PH = W - NAV, H - TOP -- page size
local PAD = 18

local pages = {}
local builders = {}

local function refresh()
	if UI.window and UI.window:IsShown() and UI.page then pages[UI.page]:Refresh() end
end
UI.Refresh = refresh

-- After a change that decides which sheets are needed.
local function changed()
	ns.Player:Preload()
	refresh()
end

local function sources(filter)
	local items = {}
	filter = filter and filter:lower() or ""
	local function add(key)
		if filter == "" or ns.Groups:SourceName(key):lower():find(filter, 1, true) then items[#items + 1] = key end
	end
	return items, add
end

local function searchBox(parent, width, onChange)
	local e = UI.Edit(parent, width)
	e:SetTextInsets(32, 10, 0, 0)
	UI.Icon(e, "search", 14, C.muted):SetPoint("LEFT", 11, 0)
	local hint = UI.Text(e, 12, C.muted)
	hint:SetPoint("LEFT", 32, 0) hint:SetPoint("RIGHT", -10, 0)
	hint:SetWordWrap(false)
	hint:SetText(ns.L.SEARCH)
	e:SetScript("OnTextChanged", function(self)
		hint:SetShown(self:GetText() == "")
		onChange(self:GetText())
	end)
	return e
end

--------------------------------------------------------------------------------
-- Pop-ups inside the window
--------------------------------------------------------------------------------

local function overlay()
	local o = CreateFrame("Button", nil, UI.window)
	o:SetAllPoints()
	o:SetFrameLevel(UI.window:GetFrameLevel() + 100)
	UI.Fill(o, C.ink, 0.82)
	o:SetScript("OnClick", function(self) self:Hide() end)
	o:EnableMouseWheel(true)
	o:SetScript("OnMouseWheel", function() end)
	o.card = CreateFrame("Frame", nil, o)
	o.card:EnableMouse(true)
	o.card:SetPoint("CENTER")
	UI.Fill(o.card, C.panel)
	UI.Border(o.card, C.line)
	o:Hide()
	return o
end

local picker
local function openPicker(current, onPick)
	if not picker then
		picker = overlay()
		picker.card:SetSize(706, 560)
		local title = UI.Text(picker.card, 16)
		title:SetPoint("TOPLEFT", 22, -22)
		title:SetText(ns.L.CHOOSE_GIF)
		picker.search = searchBox(picker.card, 240, function() picker:Fill() end)
		picker.search:SetPoint("TOPRIGHT", -62, -14)
		UI.Button(picker.card, { icon = "close", click = function() picker:Hide() end }):SetPoint("TOPRIGHT", -20, -14)
		picker.grid = UI.Grid(picker.card, 662, 480, {
			click = function(source) picker:Hide() picker.pick(source) end,
			badge = function(source) return source == picker.current end,
		})
		picker.grid:SetPoint("TOPLEFT", 22, -60)
		function picker:Fill()
			local items, add = sources(self.search:GetText())
			add("all")
			if UI.Face("mine") then add("mine") end
			for _, g in ipairs(ns.db.groups) do add("group:" .. g.id) end
			for _, key in ipairs(ns.Media.order) do add(key) end
			self.grid:SetItems(items)
		end
	end
	picker.current, picker.pick = current, onPick
	picker.search:SetText("")
	picker.grid.offset = 0
	picker:Show()
	picker:Fill()
end

local confirm
local function ask(text, action, onYes)
	if not confirm then
		confirm = overlay()
		confirm.card:SetSize(420, 160)
		confirm.text = UI.Text(confirm.card, 13, C.text, "CENTER")
		confirm.text:SetPoint("TOPLEFT", 24, -28) confirm.text:SetPoint("TOPRIGHT", -24, -28)
		UI.Button(confirm.card, { text = ns.L.CANCEL, width = 180, height = 32, click = function() confirm:Hide() end }):SetPoint("BOTTOMLEFT", 24, 22)
		confirm.yes = UI.Button(confirm.card, { text = " ", width = 180, height = 32, style = "primary", click = function() confirm:Hide() confirm.go() end })
		confirm.yes:SetPoint("BOTTOMRIGHT", -24, 22)
	end
	confirm.text:SetText(text)
	confirm.yes.label:SetText(action)
	confirm.go = onYes
	confirm:Show()
end

--------------------------------------------------------------------------------
-- Triggers
--------------------------------------------------------------------------------

local function choices(prefix, values)
	local items = {}
	for _, v in ipairs(values) do items[#items + 1] = { v, ns.L[prefix .. v] } end
	return function() return items end
end

function builders.triggers(page)
	local L = ns.L
	local LISTW = 272
	local current = ns.TriggerList[1].key
	local function T() return ns.db.triggers[current] end
	local function has(option)
		return function()
			for _, o in ipairs(ns.Triggers[current].options) do if o == option then return true end end
			return false
		end
	end

	-- Left: every trigger
	local list = UI.Scroll(page, LISTW - 14, PH - PAD)
	list:SetPoint("TOPLEFT", PAD, -4)
	local rows, y = {}, 0
	for _, cat in ipairs(ns.TriggerCategories) do
		local head = UI.Text(list.child, 11, C.accent)
		head:SetPoint("TOPLEFT", 8, -y - 14)
		head:SetText(L["CAT_" .. cat])
		y = y + 34
		for _, def in ipairs(ns.TriggerList) do
			if def.cat == cat then
				local r = CreateFrame("Button", nil, list.child)
				r:SetSize(LISTW - 28, 34)
				r:SetPoint("TOPLEFT", 0, -y)
				r.fill = UI.Fill(r, C.hover)
				local name = UI.Text(r, 12)
				name:SetWordWrap(false)
				name:SetPoint("LEFT", 10, 0) name:SetPoint("RIGHT", -54, 0)
				name:SetText(L["T_" .. def.key])
				UI.Fit(name, LISTW - 28 - 64)
				r.name = name
				r.toggle = UI.Toggle(r, function() return ns.db.triggers[def.key].enabled end, function(v)
					ns.db.triggers[def.key].enabled = v
					changed()
				end)
				r.toggle:SetPoint("RIGHT", -8, 0)
				r:SetScript("OnEnter", function() r.fill:Show() end)
				r:SetScript("OnLeave", function() r.fill:SetShown(current == def.key) end)
				r:SetScript("OnClick", function()
					UI.Click()
					current = def.key
					page.form:ScrollToTop()
					page:Refresh()
				end)
				rows[def.key] = r
				y = y + 36
			end
		end
	end
	list:SetContentHeight(y + 10)

	-- Right: header card
	local x, width = PAD + LISTW, PW - LISTW - PAD * 2
	local head = CreateFrame("Frame", nil, page)
	head:SetSize(width, 140)
	head:SetPoint("TOPLEFT", x, -4)
	UI.Fill(head, C.panel)
	UI.Border(head, C.line)
	local pick = CreateFrame("Button", nil, head)
	pick:SetSize(116, 116)
	pick:SetPoint("LEFT", 12, 0)
	local pickFill = UI.Fill(pick, C.bg)
	UI.Border(pick, C.line)
	local preview = UI.Preview(pick, 100)
	preview:SetPoint("CENTER")
	local function choose()
		openPicker(T().source, function(source)
			T().source = source
			changed()
		end)
	end
	pick:SetScript("OnEnter", function() pickFill:SetVertexColor(unpack(C.hover)) end)
	pick:SetScript("OnLeave", function() pickFill:SetVertexColor(unpack(C.bg)) end)
	pick:SetScript("OnClick", function() UI.Click() choose() end)
	UI.Tip(pick, L.CHOOSE_GIF)
	local title = UI.Text(head, 17)
	title:SetPoint("TOPLEFT", 144, -16) title:SetPoint("TOPRIGHT", -66, -16)
	title:SetWordWrap(false)
	local toggle = UI.Toggle(head, function() return T().enabled end, function(v) T().enabled = v changed() end)
	toggle:SetPoint("TOPRIGHT", -16, -16)
	local desc = UI.Text(head, 11, C.muted)
	desc:SetPoint("TOPLEFT", 144, -42) desc:SetPoint("TOPRIGHT", -16, -42)
	desc:SetMaxLines(3)
	local test = UI.Button(head, { text = L.TEST, icon = "play", style = "primary", max = 124, click = function() ns.Player:Play(T()) end })
	test:SetPoint("BOTTOMLEFT", 144, 12)
	local move = UI.Button(head, { text = L.POSITION, max = 130, click = function() ns.Mover:Open(T()) end })
	move:SetPoint("LEFT", test, "RIGHT", 8, 0)
	local gifButton = UI.Button(head, { text = L.CHOOSE_GIF, click = choose })
	gifButton:SetPoint("LEFT", move, "RIGHT", 8, 0)
	gifButton:SetPoint("RIGHT", head, "BOTTOMRIGHT", -12, 27)

	-- Right: every option
	local form = UI.Form(page, width, PH - 140 - PAD - 10)
	page.form = form
	form:SetPoint("TOPLEFT", x, -154)
	local function field(f) return function() return T()[f] end, function(v) T()[f] = v end end
	local function redraw(f) return function() return T()[f] end, function(v) T()[f] = v page:Refresh() end end
	local function slider(text, f, step, format, visible)
		local rule = ns.Database.FIELDS[f]
		local get, set = field(f)
		form:Slider(text, rule[2], rule[3], step, format, get, set, visible)
	end
	local function dropdown(text, items, get, set, visible) form:Dropdown(text, items, get, set, visible) end

	-- Specific to this trigger
	slider(L.O_KILLS, "kills", 1, "%d", has("kills"))
	slider(L.O_WINDOW, "window", 1, L.SECONDS, has("window"))
	do
		local get, set = field("quality")
		dropdown(L.O_QUALITY, function()
			local items = {}
			for q = 2, 5 do
				local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
				local name = _G["ITEM_QUALITY" .. q .. "_DESC"] or tostring(q)
				items[#items + 1] = { q, (color and color.hex or "") .. name .. (color and "|r" or "") }
			end
			return items
		end, get, set, has("quality"))
		form:Edit(L.O_SPELLS, L.O_SPELLS_DESC, function() return T().spells end, function(v)
			-- The field may lose focus while another trigger is open.
			ns.db.triggers.spell.spells = v:gsub("|", "")
			ns.Engine:ParseSpells()
		end, has("spells"))
		local getGroup, setGroup = field("group")
		form:Toggle(L.O_GROUP_KILL, L.O_GROUP_KILL_DESC, getGroup, setGroup, function() return current == "kill" end)
		form:Toggle(L.O_GROUP_CRIT, L.O_GROUP_CRIT_DESC, getGroup, setGroup, function() return current == "crit" end)
	end

	form:Header(L.H_LOOK)
	slider(L.O_SIZE, "size", 10, "%d px")
	slider(L.O_ALPHA, "alpha", 1, "%d %%")
	do
		local get, set = field("enter")
		dropdown(L.O_ENTER, choices("ENTER_", { "none", "fade", "pop", "zoom", "rise", "drop", "shake" }), get, set)
		get, set = field("exit")
		dropdown(L.O_EXIT, choices("EXIT_", { "none", "fade", "shrink", "rise" }), get, set)
		get, set = field("layer")
		dropdown(L.O_LAYER, choices("LAYER_", { "LOW", "HIGH", "FULLSCREEN" }), get, set)
		get, set = field("glow")
		form:Toggle(L.O_GLOW, L.O_GLOW_DESC, get, set)
		get, set = redraw("mirror")
		form:Toggle(L.O_MIRROR, nil, get, set)
		local rule = ns.Database.FIELDS.copies
		form:Slider(L.O_COPIES, rule[2], rule[3], 1, "%d", function() return T().copies end, function(v)
			local before = T().copies > 1
			T().copies = v
			if before ~= (v > 1) then form:Refresh() end
		end)
	end
	slider(L.O_SPREAD, "spread", 10, "%d px", function() return T().copies > 1 end)

	form:Header(L.H_TIMING)
	do
		local get, set = redraw("mode")
		dropdown(L.O_LENGTH, choices("MODE_", { "loops", "time" }), get, set)
	end
	slider(L.O_LOOPS, "loops", 1, "%d x", function() return T().mode == "loops" end)
	slider(L.O_TIME, "time", 0.5, L.SECONDS_DEC, function() return T().mode == "time" end)
	do
		local get = field("speed")
		form:Slider(L.O_SPEED, 25, 300, 5, "%d %%", get, function(v) T().speed = v preview.speed = v / 100 end)
	end
	slider(L.O_CHANCE, "chance", 1, "%d %%")
	slider(L.O_COOLDOWN, "cooldown", 0.5, L.SECONDS_DEC)

	form:Header(L.H_SOUND)
	do
		local get, set = field("sound")
		dropdown(L.O_SOUND, function()
			local items = { { "none", L.NONE } }
			for _, key in ipairs(ns.Media.soundOrder) do items[#items + 1] = { key, ns.Media.sounds[key].name } end
			return items
		end, get, function(v) set(v) ns.Media:PlaySound(v) end)
	end

	form:Buttons({
		{ text = L.COPY_LOOK, click = function()
			ask(L.COPY_LOOK_ASK, L.APPLY, function() ns.Database:CopyLook(current) refresh() end)
		end },
		{ text = L.RESET, style = "danger", click = function()
			ask(L.RESET_ASK:format(L["T_" .. current]), L.RESET, function()
				ns.Database:ResetTrigger(current)
				ns.Engine:ParseSpells()
				changed()
			end)
		end },
	})

	function page:Refresh()
		for key, r in pairs(rows) do
			r.fill:SetShown(key == current)
			r.toggle:Refresh()
			r.name:SetTextColor(unpack(ns.db.triggers[key].enabled and C.text or C.muted))
		end
		title:SetText(L["T_" .. current])
		desc:SetText(rawget(L, "D_" .. current) or "")
		toggle:Refresh()
		preview.speed = T().speed / 100
		preview:SetGif(UI.Face(T().source), T().mirror)
		preview:Animate(true)
		gifButton.label:SetText(ns.Groups:SourceName(T().source))
		form:Refresh()
	end
	page:SetScript("OnHide", function() preview:Animate(false) preview:SetGif(nil) end)
end

--------------------------------------------------------------------------------
-- Library
--------------------------------------------------------------------------------

function builders.library(page)
	local L = ns.L
	local grid
	local show = "all"
	local search = searchBox(page, 260, function() page:Refresh() end)
	search:SetPoint("TOPLEFT", PAD, -4)
	local filter = UI.Dropdown(page, 180, function()
		return { { "all", L.FILTER_ALL }, { "mine", L.FILTER_MINE }, { "builtin", L.BUILTIN } }
	end, function() return show end, function(v) show = v page:Refresh() end)
	filter:SetPoint("LEFT", search, "RIGHT", 10, 0)
	UI.Button(page, { text = L.NAV_add, icon = "plus", style = "primary", max = 240, click = function() UI.Open("add") end }):SetPoint("TOPRIGHT", -PAD, -4)
	local test = { chance = 100, x = 0, y = 140, size = 320, alpha = 100, mode = "loops", loops = 1, time = 3, speed = 100, enter = "pop", exit = "fade", layer = "FULLSCREEN", glow = false, mirror = false, copies = 1, spread = 0, sound = "none" }
	grid = UI.Grid(page, PW - PAD * 2, PH - 62, { tip = L.CLICK_TEST, click = function(source) ns.Player:Play(test, source) end })
	grid:SetPoint("TOPLEFT", PAD, -48)
	function page:Refresh()
		if not grid then return end
		filter:Refresh()
		local items, add = sources(search:GetText())
		for _, key in ipairs(ns.Media.order) do
			local own = ns.Media.gifs[key].own
			if show == "all" or (show == "mine") == own then add(key) end
		end
		grid.emptyText = show == "mine" and search:GetText() == "" and L.NO_OWN_GIFS or nil
		grid:SetItems(items)
	end
end

--------------------------------------------------------------------------------
-- Groups
--------------------------------------------------------------------------------

function builders.groups(page)
	local L = ns.L
	local LISTW = 236
	local current
	local rows = {}
	local function G() return current and ns.Groups:Find(current) end

	UI.Button(page, { text = L.NEW_GROUP, icon = "plus", style = "primary", width = LISTW - 20, click = function()
		current = ns.Groups:Create(L.GROUP_NAME:format(#ns.db.groups + 1)).id
		page:Refresh()
	end }):SetPoint("TOPLEFT", PAD, -4)
	local list = UI.Scroll(page, LISTW - 14, PH - 64)
	list:SetPoint("TOPLEFT", PAD, -44)

	local x, width = PAD + LISTW, PW - LISTW - PAD * 2
	local body = CreateFrame("Frame", nil, page)
	body:SetPoint("TOPLEFT", x, 0)
	body:SetSize(width, PH)
	local name = UI.Edit(body, 200)
	name:SetPoint("TOPLEFT", 0, -4)
	name:SetMaxLetters(40)
	name.commit = function(text)
		local g = G()
		text = text:gsub("|", ""):match("^%s*(.-)%s*$")
		if g and text ~= "" then g.name = text end
		page:Refresh()
	end
	local mode = UI.Dropdown(body, 190, choices("PICK_", { "random", "shuffle", "order" }), function() return G() and G().mode end, function(v)
		G().mode = v
		ns.Groups.state[current] = nil
		page:Refresh()
	end)
	mode:SetPoint("LEFT", name, "RIGHT", 8, 0)
	UI.Button(body, { icon = "trash", style = "danger", tip = L.DELETE, click = function()
		ask(L.DELETE_ASK:format(G().name), L.DELETE, function()
			ns.Groups:Delete(current)
			current = nil
			changed()
		end)
	end }):SetPoint("TOPRIGHT", 0, -4)
	local help = UI.Text(body, 11, C.muted)
	help:SetPoint("TOPLEFT", 0, -44) help:SetPoint("TOPRIGHT", 0, -44)
	help:SetMaxLines(2)
	local grid = UI.Grid(body, width, PH - 92, {
		tip = L.CLICK_SELECT,
		click = function(source) ns.Groups:Toggle(G(), source) changed() end,
		badge = function(source)
			local i = G() and ns.Groups:IndexOf(G(), source)
			return i and (G().mode == "order" and i or true)
		end,
	})
	grid:SetPoint("TOPLEFT", 0, -78)
	local empty = UI.Text(page, 13, C.muted, "CENTER")
	empty:SetPoint("CENTER", LISTW / 2, 0) empty:SetWidth(380)
	empty:SetText(L.NO_GROUPS)

	function page:Refresh()
		local groups = ns.db.groups
		if not G() then current = groups[1] and groups[1].id end
		for i, g in ipairs(groups) do
			local r = rows[i]
			if not r then
				r = CreateFrame("Button", nil, list.child)
				r:SetSize(LISTW - 28, 34)
				r:SetPoint("TOPLEFT", 0, -(i - 1) * 36)
				r.fill = UI.Fill(r, C.hover)
				r.count = UI.Text(r, 11, C.muted, "RIGHT")
				r.count:SetPoint("RIGHT", -10, 0)
				r.name = UI.Text(r, 12)
				r.name:SetWordWrap(false)
				r.name:SetPoint("LEFT", 10, 0) r.name:SetPoint("RIGHT", -44, 0)
				r:SetScript("OnEnter", function(self) self.fill:Show() end)
				r:SetScript("OnLeave", function(self) self.fill:SetShown(self.id == current) end)
				r:SetScript("OnClick", function(self)
					local id = self.id
					UI.Click()
					current = id
					grid.offset = 0
					page:Refresh()
				end)
				rows[i] = r
			end
			r.id = g.id
			r.name:SetText(g.name)
			r.count:SetText(#g.items)
			r.fill:SetShown(g.id == current)
			r:Show()
		end
		for i = #groups + 1, #rows do rows[i]:Hide() end
		list:SetContentHeight(#groups * 36)
		local g = G()
		body:SetShown(g ~= nil)
		empty:SetShown(g == nil)
		if g then
			if not name:HasFocus() then name:SetText(g.name) end
			mode:Refresh()
			help:SetText(L["PICKHELP_" .. g.mode])
			grid:SetItems(ns.Media.order)
		end
	end
end

--------------------------------------------------------------------------------
-- Settings
--------------------------------------------------------------------------------

function builders.settings(page)
	local L = ns.L
	local form = UI.Form(page, PW - PAD * 2, PH - PAD)
	form:SetPoint("TOPLEFT", PAD, -4)
	local function field(f, after)
		return function() return ns.db[f] end, function(v) ns.db[f] = v if after then after() end end
	end
	local get, set

	form:Header(L.H_GENERAL)
	get, set = field("opacity")
	form:Slider(L.S_OPACITY, 5, 100, 1, "%d %%", get, set)
	get, set = field("scale")
	form:Slider(L.S_SCALE, 25, 300, 5, "%d %%", get, set)
	get, set = field("maxActive")
	form:Slider(L.S_MAX, 1, 20, 1, "%d", get, set)
	get, set = field("full")
	form:Dropdown(L.S_FULL, choices("FULL_", { "replace", "skip" }), get, set)
	get, set = field("sounds")
	form:Toggle(L.S_SOUNDS, nil, get, set)
	get, set = field("channel")
	form:Dropdown(L.S_CHANNEL, choices("CHANNEL_", { "Master", "SFX", "Dialog" }), get, set)
	get, set = field("preload", function() ns.Player:Preload() end)
	form:Toggle(L.S_PRELOAD, L.S_PRELOAD_DESC, get, set)
	get, set = field("minimap", function() ns.UpdateMinimap() end)
	form:Toggle(L.S_MINIMAP, nil, get, set)

	form:Header(L.H_WHERE)
	for _, f in ipairs({ "inWorld", "inParty", "inRaid", "inPvp" }) do
		get, set = field(f)
		form:Toggle(L["S_" .. f], nil, get, set)
	end
	function page:Refresh() form:Refresh() end
end

--------------------------------------------------------------------------------
-- Add GIFs
--------------------------------------------------------------------------------

function builders.add(page)
	local L = ns.L
	local link = ns.Media.converter
	local path = link or "Interface\\AddOns\\GifStrike\\Converter\\GifStrike-Converter.html"
	local width = PW - PAD * 2
	local hint
	local intro = UI.Text(page, 13, C.muted)
	intro:SetPoint("TOPLEFT", PAD, -8) intro:SetWidth(width)
	intro:SetText(L.ADD_INTRO)
	for i = 1, 3 do
		local card = CreateFrame("Frame", nil, page)
		card:SetSize(width, i == 1 and 112 or 78)
		card:SetPoint("TOPLEFT", PAD, i == 1 and -66 or -188 - (i - 2) * 88)
		UI.Fill(card, C.panel)
		UI.Border(card, C.line)
		local dot = CreateFrame("Frame", nil, card)
		dot:SetSize(34, 34)
		dot:SetPoint("TOPLEFT", 18, -18)
		UI.Fill(dot, C.accent)
		local n = UI.Text(dot, 15, C.ink, "CENTER")
		n:SetPoint("CENTER")
		n:SetText(i)
		local title = UI.Text(card, 14)
		title:SetPoint("TOPLEFT", 68, -18)
		title:SetText(L["ADD_" .. i])
		local text = UI.Text(card, 12, C.muted)
		text:SetPoint("TOPLEFT", 68, -40) text:SetPoint("TOPRIGHT", -18, -40)
		text:SetText(L["ADD_" .. i .. "_DESC"])
		if i == 1 then
			-- The game lets no add-on open a page or fill the clipboard. This button selects the link for Ctrl+C.
			local e, copy
			if link then
				copy = UI.Button(card, { text = L.ADD_LINK, style = "primary", height = 28, max = 200, click = function()
					e:SetFocus()
					e:HighlightText()
					text:SetText(L.ADD_LINK_HINT)
					text:SetTextColor(unpack(C.accent))
				end })
				copy:SetPoint("BOTTOMRIGHT", -18, 10)
			end
			hint = text
			e = UI.Edit(card, width - 88 - (copy and copy:GetWidth() + 8 or 0), 28)
			e:SetPoint("BOTTOMLEFT", 68, 10)
			e:SetText(path)
			e:SetCursorPosition(0)
			-- Read-only, but selectable for Ctrl+C.
			e:SetScript("OnTextChanged", function(self, user) if user then self:SetText(path) self:HighlightText() end end)
			e:HookScript("OnEditFocusGained", function(self) self:HighlightText() end)
		end
	end
	local note = UI.Text(page, 12, C.muted)
	note:SetPoint("TOPLEFT", PAD, -372) note:SetWidth(width)
	note:SetText(L.ADD_NOTE)
	function page:Refresh()
		hint:SetText(L.ADD_1_DESC)
		hint:SetTextColor(unpack(C.muted))
	end
end

--------------------------------------------------------------------------------
-- What's new
--------------------------------------------------------------------------------

function builders.news(page)
	local area = UI.Scroll(page, PW - PAD * 2, PH - PAD)
	area:SetPoint("TOPLEFT", PAD, -4)
	local width, y = PW - PAD * 2 - 24, 8
	for i, entry in ipairs(ns.News) do
		local title = UI.Text(area.child, i == 1 and 20 or 15, i == 1 and C.accent or C.text)
		title:SetPoint("TOPLEFT", 0, -y)
		title:SetText("GifStrike " .. entry.version)
		y = y + (i == 1 and 38 or 30)
		for _, line in ipairs(ns.NewsLines(entry)) do
			local dot = area.child:CreateTexture(nil, "ARTWORK")
			dot:SetTexture(ns.TEX .. "circle.tga")
			dot:SetVertexColor(unpack(C.accent))
			dot:SetSize(6, 6)
			dot:SetPoint("TOPLEFT", 2, -y - 5)
			local text = UI.Text(area.child, 13)
			text:SetPoint("TOPLEFT", 20, -y)
			text:SetWidth(width - 20)
			text:SetText(line)
			y = y + math.ceil(text:GetStringHeight()) + 10
		end
		y = y + 18
	end
	area:SetContentHeight(y)
	function page:Refresh() end
end

--------------------------------------------------------------------------------
-- Window
--------------------------------------------------------------------------------

local NAVS = { { "triggers", "bolt" }, { "library", "grid" }, { "groups", "layers" }, { "settings", "gear" }, { "add", "plus" }, { "news", "star" } }

local function build()
	local L = ns.L
	local f = CreateFrame("Frame", "GifStrikeWindow", UIParent)
	UI.window = f
	f:Hide()
	f:SetSize(W, H)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	local shadow = f:CreateTexture(nil, "BACKGROUND", nil, -8)
	shadow:SetTexture(ns.TEX .. "shadow.tga")
	shadow:SetTextureSliceMargins(30, 30, 30, 30)
	shadow:SetPoint("TOPLEFT", -26, 26) shadow:SetPoint("BOTTOMRIGHT", 26, -26)
	shadow:SetVertexColor(0, 0, 0, 1)
	UI.Fill(f, C.bg, 0.985)
	UI.Border(f, C.line)
	table.insert(UISpecialFrames, "GifStrikeWindow") -- closes with Escape

	local bar = CreateFrame("Frame", nil, f)
	bar:SetPoint("TOPLEFT") bar:SetPoint("TOPRIGHT")
	bar:SetHeight(TOP)
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", function() f:StartMoving() end)
	bar:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
	local logo = bar:CreateTexture(nil, "ARTWORK")
	logo:SetTexture(ns.LOGO)
	logo:SetSize(28, 28)
	logo:SetPoint("LEFT", 16, 0)
	local name = UI.Text(bar, 17)
	name:SetPoint("LEFT", 52, 0)
	name:SetText("Gif|cffffd23fStrike|r")
	local close = UI.Button(bar, { icon = "close", width = 28, height = 28, click = function() f:Hide() end })
	close:SetPoint("RIGHT", -14, 0)
	local master = UI.Toggle(bar, function() return ns.db.enabled end, function(v) ns.SetEnabled(v) end)
	master:SetPoint("RIGHT", close, "LEFT", -16, 0)
	f.master = master
	local masterText = UI.Text(bar, 12, C.muted, "RIGHT")
	masterText:SetPoint("RIGHT", master, "LEFT", -10, 0)
	masterText:SetText(L.MASTER)

	f.nav = {}
	for i, n in ipairs(NAVS) do
		local key = n[1]
		local b = CreateFrame("Button", nil, f)
		b:SetSize(NAV - 24, 38)
		b:SetPoint("TOPLEFT", 14, -TOP - 4 - (i - 1) * 42)
		b.fill = UI.Fill(b, C.card)
		b.icon = UI.Icon(b, n[2], 16, C.muted)
		b.icon:SetPoint("LEFT", 12, 0)
		b.label = UI.Text(b, 13, C.muted)
		b.label:SetWordWrap(false)
		b.label:SetPoint("LEFT", 38, 0) b.label:SetPoint("RIGHT", -8, 0)
		b.label:SetText(L["NAV_" .. key])
		UI.Fit(b.label, NAV - 24 - 38 - 8)
		b:SetScript("OnEnter", function() b.fill:Show() end)
		b:SetScript("OnLeave", function() b.fill:SetShown(UI.page == key) end)
		b:SetScript("OnClick", function() UI.Click() UI.Open(key) end)
		f.nav[key] = b
	end
	local version = UI.Text(f, 11, C.muted)
	version:SetPoint("BOTTOMLEFT", 26, 18)
	version:SetText("v" .. ns.VERSION)

	f:SetScript("OnShow", function() master:Refresh() refresh() end)
	f:SetScript("OnHide", function()
		if UI.focus then UI.focus:ClearFocus() end
		UI.CloseMenu()
		if picker then picker:Hide() end
		if confirm then confirm:Hide() end
	end)
end

function UI.Open(key)
	if not UI.window then build() end
	if not pages[key] then
		local page = CreateFrame("Frame", nil, UI.window)
		page:SetPoint("TOPLEFT", NAV, -TOP)
		page:SetSize(PW, PH)
		page:Hide()
		builders[key](page)
		pages[key] = page
	end
	UI.page = key
	for k, page in pairs(pages) do page:SetShown(k == key) end
	for k, b in pairs(UI.window.nav) do
		local on = k == key
		b.fill:SetShown(on)
		b.icon:SetVertexColor(unpack(on and C.accent or C.muted))
		b.label:SetTextColor(unpack(on and C.text or C.muted))
	end
	if UI.window:IsShown() then refresh() else UI.window:Show() end
end

function UI.ToggleWindow()
	if UI.window and UI.window:IsShown() then UI.window:Hide() else UI.Open(UI.page ~= "news" and UI.page or "triggers") end
end
