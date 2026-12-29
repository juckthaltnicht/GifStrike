-- A small flat widget kit: no templates, no libraries.
local _, ns = ...

local UI = {}
ns.UI = UI

local C = {
	bg = { 0.059, 0.067, 0.090 },
	panel = { 0.082, 0.094, 0.125 },
	card = { 0.114, 0.129, 0.169 },
	hover = { 0.157, 0.176, 0.227 },
	line = { 0.196, 0.220, 0.286 },
	text = { 0.937, 0.949, 0.973 },
	muted = { 0.580, 0.620, 0.710 },
	accent = { 1.000, 0.824, 0.247 },
	ink = { 0.075, 0.082, 0.110 },
	danger = { 0.945, 0.310, 0.365 },
}
UI.Colors = C

function UI.Text(parent, size, color, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetFontObject(GameFontNormal)
	-- The client's own font, so every language has its letters.
	fs:SetFont(fs:GetFont() or STANDARD_TEXT_FONT, size, "")
	fs:SetShadowOffset(0, 0)
	fs:SetTextColor(unpack(color or C.text))
	fs:SetJustifyH(justify or "LEFT")
	return fs
end

-- Fonts differ between languages and players: a text that is too wide gets smaller.
function UI.Fit(fs, width, size)
	local font, now = fs:GetFont()
	if size then fs:SetFont(font, size, "") else size = now end
	while size > 8 and fs:GetUnboundedStringWidth() > width do
		size = size - 1
		fs:SetFont(font, size, "")
	end
end

local function sliced(frame, file, color, layer, level, alpha)
	local t = frame:CreateTexture(nil, layer, nil, level)
	t:SetTexture(ns.TEX .. file)
	t:SetTextureSliceMargins(10, 10, 10, 10)
	t:SetVertexColor(color[1], color[2], color[3], alpha or 1)
	t:SetAllPoints()
	return t
end

function UI.Fill(frame, color, alpha) return sliced(frame, "round.tga", color, "BACKGROUND", 0, alpha) end
function UI.Border(frame, color, alpha) return sliced(frame, "border.tga", color, "BORDER", 0, alpha) end

function UI.Icon(parent, name, size, color)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetTexture(ns.TEX .. "icon-" .. name .. ".tga")
	t:SetSize(size, size)
	t:SetVertexColor(unpack(color or C.text))
	return t
end

-- Every click goes through here: a text field that is being edited is saved first.
function UI.Click()
	if UI.focus then UI.focus:ClearFocus() end
	PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
end

function UI.Tip(frame, text)
	frame:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(type(text) == "function" and text() or text, 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- o: text, icon, width, height, style ("primary", "danger" or plain), click
function UI.Button(parent, o)
	local b = CreateFrame("Button", nil, parent)
	local h = o.height or 30
	local base = o.style == "primary" and C.accent or C.card
	local ink = o.style == "primary" and C.ink or o.style == "danger" and C.danger or C.text
	local fill = UI.Fill(b, base)
	if o.style ~= "primary" then UI.Border(b, C.line) end
	local x = 0
	if o.icon then
		b.icon = UI.Icon(b, o.icon, 14, ink)
		if o.text then b.icon:SetPoint("LEFT", 12, 0) x = 32 else b.icon:SetPoint("CENTER") end
	end
	if o.text then
		b.label = UI.Text(b, 12, ink, o.icon and "LEFT" or "CENTER")
		b.label:SetWordWrap(false)
		b.label:SetPoint("LEFT", x > 0 and x or 10, 0)
		b.label:SetPoint("RIGHT", -10, 0)
		b.label:SetText(o.text)
	end
	local width = o.width
	if not width then
		width = o.text and math.ceil(b.label:GetStringWidth()) + (x > 0 and x + 14 or 28) or h
		if o.max then width = math.min(width, o.max) end
	end
	if o.text then UI.Fit(b.label, width - (x > 0 and x or 10) - 10) end
	b:SetSize(width, h)
	b:SetScript("OnEnter", function()
		if o.style == "primary" then fill:SetVertexColor(1, 0.89, 0.48) else fill:SetVertexColor(unpack(C.hover)) end
	end)
	b:SetScript("OnLeave", function() fill:SetVertexColor(unpack(base)) end)
	b:SetScript("OnClick", function(...) UI.Click() o.click(...) end)
	if o.tip then UI.Tip(b, o.tip) end
	return b
end

function UI.Toggle(parent, get, set)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(38, 20)
	local fill = UI.Fill(b, C.line)
	local knob = b:CreateTexture(nil, "ARTWORK")
	knob:SetTexture(ns.TEX .. "circle.tga")
	knob:SetSize(14, 14)
	function b:Refresh()
		local on = get()
		fill:SetVertexColor(unpack(on and C.accent or C.line))
		knob:SetVertexColor(unpack(on and C.ink or C.muted))
		knob:ClearAllPoints()
		knob:SetPoint(on and "RIGHT" or "LEFT", on and -3 or 3, 0)
	end
	b:SetScript("OnClick", function(self) UI.Click() set(not get()) self:Refresh() end)
	b:Refresh()
	return b
end

function UI.Edit(parent, width, height)
	local e = CreateFrame("EditBox", nil, parent)
	e:SetSize(width, height or 30)
	e:SetAutoFocus(false)
	e:SetFontObject(GameFontNormal)
	e:SetFont(e:GetFont() or STANDARD_TEXT_FONT, 12, "")
	e:SetTextColor(unpack(C.text))
	e:SetTextInsets(10, 10, 0, 0)
	UI.Fill(e, C.bg)
	local border = UI.Border(e, C.line)
	e:SetScript("OnEditFocusGained", function(self) UI.focus = self border:SetVertexColor(unpack(C.accent)) end)
	e:SetScript("OnEditFocusLost", function(self)
		if UI.focus == self then UI.focus = nil end
		border:SetVertexColor(unpack(C.line))
		self:HighlightText(0, 0)
		if self.commit then self.commit(self:GetText()) end
	end)
	e:SetScript("OnEnterPressed", e.ClearFocus)
	e:SetScript("OnEscapePressed", e.ClearFocus)
	return e
end

function UI.Slider(parent, width, lo, hi, step, onChange)
	local s = CreateFrame("Slider", nil, parent)
	s:SetSize(width, 18)
	s:SetOrientation("HORIZONTAL")
	s:SetMinMaxValues(lo, hi)
	s:SetValueStep(step)
	s:SetObeyStepOnDrag(true)
	s:EnableMouse(true)
	local track = s:CreateTexture(nil, "BACKGROUND")
	track:SetColorTexture(C.line[1], C.line[2], C.line[3])
	track:SetHeight(4)
	track:SetPoint("LEFT") track:SetPoint("RIGHT")
	local thumb = s:CreateTexture(nil, "OVERLAY")
	thumb:SetTexture(ns.TEX .. "circle.tga")
	thumb:SetSize(16, 16)
	s:SetThumbTexture(thumb)
	local fill = s:CreateTexture(nil, "ARTWORK")
	fill:SetColorTexture(C.accent[1], C.accent[2], C.accent[3])
	fill:SetHeight(4)
	fill:SetPoint("LEFT")
	fill:SetPoint("RIGHT", thumb, "CENTER")
	s:SetScript("OnValueChanged", function(_, v, user)
		if user then onChange(math.floor(v / step + 0.5) * step) end
	end)
	return s
end

-- A scroll area with a slim bar. area.child is where content goes; call area:SetContentHeight().
function UI.Scroll(parent, width, height)
	local area = CreateFrame("ScrollFrame", nil, parent)
	area:SetSize(width, height)
	area.child = CreateFrame("Frame", nil, area)
	area.child:SetSize(width - 10, 10)
	area:SetScrollChild(area.child)
	local bar = CreateFrame("Slider", nil, area)
	bar:SetOrientation("VERTICAL")
	bar:SetPoint("TOPRIGHT", 0, 0) bar:SetPoint("BOTTOMRIGHT", 0, 0)
	bar:SetWidth(6)
	bar:SetMinMaxValues(0, 0)
	bar:SetValue(0)
	local thumb = bar:CreateTexture(nil, "OVERLAY")
	thumb:SetColorTexture(C.line[1], C.line[2], C.line[3])
	thumb:SetSize(4, 40)
	bar:SetThumbTexture(thumb)
	bar:SetScript("OnValueChanged", function(_, v) area:SetVerticalScroll(v) end)
	area:EnableMouseWheel(true)
	area:SetScript("OnMouseWheel", function(_, delta) bar:SetValue(bar:GetValue() - delta * 48) end)
	function area:SetContentHeight(h)
		self.child:SetHeight(math.max(h, 1))
		local range = math.max(0, h - height)
		bar:SetMinMaxValues(0, range)
		if bar:GetValue() > range then bar:SetValue(range) end
		thumb:SetHeight(math.max(24, height * height / math.max(h, height)))
		bar:SetShown(range > 0)
	end
	function area:ScrollToTop() bar:SetValue(0) end
	return area
end

--------------------------------------------------------------------------------
-- Dropdown (one shared menu)
--------------------------------------------------------------------------------

local menu
local function buildMenu()
	local blocker = CreateFrame("Button", nil, UI.window)
	blocker:SetAllPoints(UIParent)
	blocker:SetFrameStrata("FULLSCREEN_DIALOG")
	blocker:RegisterForClicks("AnyUp")
	menu = CreateFrame("Frame", nil, blocker)
	menu:EnableMouse(true)
	menu:SetClampedToScreen(true)
	menu:SetFrameLevel(blocker:GetFrameLevel() + 5)
	UI.Fill(menu, C.card)
	UI.Border(menu, C.line)
	menu.blocker, menu.rows = blocker, {}
	blocker:SetScript("OnClick", function() blocker:Hide() end)
	blocker:Hide()
end

local ROW, MAX_ROWS = 26, 11
local function drawMenu(m)
	for i = 1, MAX_ROWS do
		local row, item = m.rows[i], m.items[i + m.offset]
		if not row and item then
			row = CreateFrame("Button", nil, m)
			row:SetHeight(ROW)
			row:SetPoint("TOPLEFT", 5, -5 - (i - 1) * ROW)
			row:SetPoint("TOPRIGHT", -5, -5 - (i - 1) * ROW)
			row.bg = UI.Fill(row, C.hover)
			row.bg:Hide()
			row.check = UI.Icon(row, "check", 12, C.accent)
			row.check:SetPoint("LEFT", 7, 0)
			row.label = UI.Text(row, 12)
			row.label:SetWordWrap(false)
			row.label:SetPoint("LEFT", 26, 0) row.label:SetPoint("RIGHT", -8, 0)
			row:SetScript("OnEnter", function() row.bg:Show() end)
			row:SetScript("OnLeave", function() row.bg:Hide() end)
			row:SetScript("OnClick", function() UI.Click() m.blocker:Hide() m.pick(row.value) end)
			m.rows[i] = row
		end
		if row then
			row:SetShown(item ~= nil)
			if item then
				row.value = item[1]
				row.label:SetText(item[2])
				row.check:SetShown(item[1] == m.current)
			end
		end
	end
end

function UI.OpenMenu(anchor, items, current, pick)
	if not menu then buildMenu() end
	menu.items, menu.current, menu.pick, menu.offset = items, current, pick, 0
	for i, item in ipairs(items) do
		if item[1] == current then menu.offset = math.max(0, math.min(#items - MAX_ROWS, i - 6)) end
	end
	menu:SetSize(anchor:GetWidth(), math.min(#items, MAX_ROWS) * ROW + 10)
	menu:ClearAllPoints()
	menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
	menu:EnableMouseWheel(#items > MAX_ROWS)
	menu:SetScript("OnMouseWheel", function(self, delta)
		self.offset = math.max(0, math.min(#self.items - MAX_ROWS, self.offset - delta * 2))
		drawMenu(self)
	end)
	drawMenu(menu)
	menu.blocker:Show()
end

function UI.CloseMenu()
	if menu then menu.blocker:Hide() end
end

-- items: function returning { { value, text }, ... }
function UI.Dropdown(parent, width, items, get, set)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width, 28)
	local fill = UI.Fill(b, C.bg)
	UI.Border(b, C.line)
	local label = UI.Text(b, 12)
	label:SetWordWrap(false)
	label:SetPoint("LEFT", 10, 0) label:SetPoint("RIGHT", -26, 0)
	UI.Icon(b, "chevron", 12, C.muted):SetPoint("RIGHT", -9, 0)
	function b:Refresh()
		local v = get()
		label:SetText(ns.L.MISSING)
		for _, item in ipairs(items()) do
			if item[1] == v then label:SetText(item[2]) break end
		end
	end
	b:SetScript("OnEnter", function() fill:SetVertexColor(unpack(C.hover)) end)
	b:SetScript("OnLeave", function() fill:SetVertexColor(unpack(C.bg)) end)
	b:SetScript("OnClick", function(self)
		UI.Click()
		UI.OpenMenu(self, items(), get(), function(v) set(v) self:Refresh() end)
	end)
	return b
end

--------------------------------------------------------------------------------
-- Form: labelled rows, stacked; rows can hide themselves
--------------------------------------------------------------------------------

function UI.Form(parent, width, height)
	local form = UI.Scroll(parent, width, height)
	local rows, inner = {}, width - 30
	form.rows = rows

	local function row(h, visible)
		local r = CreateFrame("Frame", nil, form.child)
		r:SetSize(inner, h)
		r.visible, r.h = visible, h
		rows[#rows + 1] = r
		return r
	end
	local function label(r, text, desc, right)
		r.label = UI.Text(r, 12)
		r.label:SetPoint("LEFT", 0, desc and 12 or 0)
		r.label:SetPoint("RIGHT", -right, desc and 12 or 0)
		r.label:SetWordWrap(false)
		r.label:SetText(text)
		if desc then
			r.desc = UI.Text(r, 10.5, C.muted)
			r.desc:SetPoint("TOPLEFT", 0, -24) r.desc:SetPoint("TOPRIGHT", -right, -24)
			r.desc:SetWordWrap(true)
			r.desc:SetMaxLines(2)
			r.desc:SetText(desc)
		end
	end

	function form:Header(text, visible)
		local r = row(38, visible)
		local t = UI.Text(r, 11, C.accent)
		t:SetPoint("BOTTOMLEFT", 0, 9)
		t:SetWordWrap(false)
		t:SetText(text)
		local line = r:CreateTexture(nil, "ARTWORK")
		line:SetColorTexture(C.line[1], C.line[2], C.line[3])
		line:SetHeight(1)
		line:SetPoint("BOTTOMLEFT", t, "BOTTOMRIGHT", 10, 6) line:SetPoint("BOTTOMRIGHT", 0, 15)
	end
	function form:Slider(text, lo, hi, step, format, get, set, visible)
		local r = row(34, visible)
		label(r, text, nil, 280)
		local value = UI.Text(r, 12, C.muted, "RIGHT")
		value:SetPoint("RIGHT") value:SetWidth(64)
		local s
		s = UI.Slider(r, 200, lo, hi, step, function(v)
			set(v)
			value:SetText(format:format(v))
		end)
		s:SetPoint("RIGHT", -72, 0)
		function r:Refresh()
			local v = get()
			s:SetValue(v)
			value:SetText(format:format(v))
		end
	end
	function form:Toggle(text, desc, get, set, visible)
		local r = row(desc and 54 or 34, visible)
		label(r, text, desc, 60)
		local t = UI.Toggle(r, get, set)
		t:SetPoint("RIGHT")
		function r:Refresh() t:Refresh() end
	end
	function form:Dropdown(text, items, get, set, visible)
		local r = row(36, visible)
		label(r, text, nil, 280)
		local d = UI.Dropdown(r, 272, items, get, set)
		d:SetPoint("RIGHT")
		function r:Refresh() d:Refresh() end
	end
	function form:Edit(text, desc, get, set, visible)
		local r = row(desc and 74 or 36, visible)
		label(r, text, nil, 280)
		local e = UI.Edit(r, 272, 28)
		e.commit = set
		if desc then
			r.label:ClearAllPoints()
			r.label:SetPoint("TOPLEFT", 0, -9) r.label:SetPoint("TOPRIGHT", -280, -9)
			e:SetPoint("TOPRIGHT", 0, -2)
			local d = UI.Text(r, 10.5, C.muted)
			d:SetPoint("TOPLEFT", 0, -38) d:SetPoint("TOPRIGHT", 0, -38)
			d:SetMaxLines(2)
			d:SetText(desc)
		else
			e:SetPoint("RIGHT")
		end
		function r:Refresh() if not e:HasFocus() then e:SetText(get()) e:SetCursorPosition(0) end end
	end
	function form:Buttons(list)
		local r, x = row(44), 0
		for _, o in ipairs(list) do
			o.max = math.floor(inner / #list) - 8
			local b = UI.Button(r, o)
			b:SetPoint("LEFT", x, 0)
			x = x + b:GetWidth() + 8
		end
	end
	function form:Refresh()
		local y = 0
		for _, r in ipairs(rows) do
			local show = not r.visible or r.visible()
			r:SetShown(show)
			if show then
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", 0, -y)
				y = y + r.h
				if r.Refresh then r:Refresh() end
			end
		end
		self:SetContentHeight(y + 12)
	end
	return form
end

--------------------------------------------------------------------------------
-- GIF tiles
--------------------------------------------------------------------------------

-- A texture that shows a GIF inside a square box and can animate.
function UI.Preview(parent, size)
	local p = CreateFrame("Frame", nil, parent)
	p:SetSize(size, size)
	p.texture = p:CreateTexture(nil, "ARTWORK")
	p.texture:SetPoint("CENTER")
	function p:SetGif(gif, mirror)
		if self.gif ~= gif or self.mirror ~= mirror then self.index = nil end
		self.gif, self.mirror = gif, mirror
		self.texture:SetShown(gif ~= nil)
		if not gif then self.texture:SetTexture(nil) return end
		ns.SetGif(self.texture, gif)
		self.texture:SetSize(ns.FitSize(gif, size))
		self:Still()
	end
	function p:Still()
		if self.gif then self.index = ns.ShowFrame(self.texture, self.gif, self.gif.length * 0.5, self.mirror, self.index) end
	end
	function p:Animate(on)
		self:SetScript("OnUpdate", on and function(f)
			if f.gif then f.index = ns.ShowFrame(f.texture, f.gif, GetTime() * (f.speed or 1), f.mirror, f.index) end
		end or nil)
		if not on then self:Still() end
	end
	return p
end

-- The GIF that stands for a source in lists.
function UI.Face(source)
	local gif = ns.Media:Get(source)
	if gif then return gif end
	local id = tonumber(source:match("^group:(%d+)$"))
	local g = id and ns.Groups:Find(id)
	if g then
		for _, k in ipairs(g.items) do if ns.Media:Get(k) then return ns.Media:Get(k) end end
		return
	end
	for _, k in ipairs(ns.Media.order) do
		if source == "all" or (source == "mine" and ns.Media.gifs[k].own) then return ns.Media.gifs[k] end
	end
end

-- Only visible tiles hold a texture, so a library with hundreds of GIFs stays cheap.
-- o: click(source), badge(source) -> text or true, selected(source) -> bool, tip
function UI.Grid(parent, width, height, o)
	local TW, TH, GAP = 122, 132, 8
	local cols, rowsShown = math.floor((width - 6) / (TW + GAP)), math.floor((height + GAP) / (TH + GAP))
	local grid = CreateFrame("Frame", nil, parent)
	grid:SetSize(width, height)
	grid.items, grid.offset, grid.tiles = {}, 0, {}
	local bar = grid:CreateTexture(nil, "ARTWORK")
	bar:SetColorTexture(C.line[1], C.line[2], C.line[3])
	bar:SetWidth(4)
	local empty = UI.Text(grid, 12, C.muted, "CENTER")
	empty:SetPoint("CENTER") empty:SetWidth(width - 80)

	local function tile(i)
		local t = CreateFrame("Button", nil, grid)
		t:SetSize(TW, TH)
		t:SetPoint("TOPLEFT", ((i - 1) % cols) * (TW + GAP), -math.floor((i - 1) / cols) * (TH + GAP))
		t.fill = UI.Fill(t, C.card)
		t.border = UI.Border(t, C.line)
		t.preview = UI.Preview(t, 86)
		t.preview:SetPoint("TOP", 0, -10)
		t.name = UI.Text(t, 11, C.text, "CENTER")
		t.name:SetWordWrap(false)
		t.name:SetPoint("BOTTOMLEFT", 8, 10) t.name:SetPoint("BOTTOMRIGHT", -8, 10)
		t.badge = CreateFrame("Frame", nil, t)
		t.badge:SetSize(22, 20)
		t.badge:SetPoint("TOPRIGHT", -6, -6)
		UI.Fill(t.badge, C.accent)
		t.badge.text = UI.Text(t.badge, 11, C.ink, "CENTER")
		t.badge.text:SetPoint("CENTER")
		t.badge.check = UI.Icon(t.badge, "check", 12, C.ink)
		t.badge.check:SetPoint("CENTER")
		t.group = UI.Icon(t, "layers", 14, C.muted)
		t.group:SetPoint("TOPLEFT", 8, -8)
		t:SetScript("OnEnter", function(self) self.fill:SetVertexColor(unpack(C.hover)) self.preview:Animate(true) end)
		t:SetScript("OnLeave", function(self) self.fill:SetVertexColor(unpack(C.card)) self.preview:Animate(false) end)
		t:SetScript("OnClick", function(self) UI.Click() o.click(self.source) end)
		UI.Tip(t, function()
			local gif = ns.Media:Get(t.source)
			local text = ns.Groups:SourceName(t.source)
			if gif then
				text = text .. "\n|cff949eb5" .. ns.L.GIF_INFO:format(gif.n, gif.length) .. "|r"
				if gif.missing then text = text .. "\n|cfff14f5d" .. ns.L.RESTART_HINT .. "|r" end
			end
			return o.tip and text .. "\n|cffffd23f" .. o.tip .. "|r" or text
		end)
		return t
	end

	function grid:Refresh()
		local rows = math.ceil(#self.items / cols)
		self.offset = math.max(0, math.min(rows - rowsShown, self.offset))
		for i = 1, cols * rowsShown do
			local source = self.items[i + self.offset * cols]
			local t = self.tiles[i]
			if source and not t then t = tile(i) self.tiles[i] = t end
			if t then
				t:SetShown(source ~= nil)
				t.source = source
				t.preview:SetGif(source and UI.Face(source))
				if source then
					t.name:SetText(ns.Groups:SourceName(source))
					UI.Fit(t.name, TW - 16, 11)
					t.group:SetShown(not ns.Media:Get(source))
					local badge = o.badge and o.badge(source)
					t.badge:SetShown(badge and true or false)
					t.badge.text:SetText(type(badge) == "number" and badge or "")
					t.badge.check:SetShown(badge == true)
					t.border:SetVertexColor(unpack(badge and C.accent or C.line))
				end
			end
		end
		empty:SetText(#self.items == 0 and (self.emptyText or ns.L.NOTHING_FOUND) or "")
		bar:SetShown(rows > rowsShown)
		if rows > rowsShown then
			local h = height * rowsShown / rows
			bar:SetHeight(h)
			bar:ClearAllPoints()
			bar:SetPoint("TOPRIGHT", 0, -(height - h) * self.offset / (rows - rowsShown))
		end
	end
	function grid:SetItems(items) self.items = items self:Refresh() end
	grid:EnableMouseWheel(true)
	grid:SetScript("OnMouseWheel", function(self, delta) self.offset = self.offset - delta self:Refresh() end)
	-- Give the textures back when the page closes.
	grid:SetScript("OnHide", function(self) for _, t in ipairs(self.tiles) do t.preview:SetGif(nil) end end)
	return grid
end
