-- Place a GIF directly on the screen: drag to move, mouse wheel to resize.
local _, ns = ...

local UI = ns.UI
local C = UI.Colors
local Mover = {}
ns.Mover = Mover

local SNAP = 10

local function build()
	local L = ns.L
	local f = CreateFrame("Frame", nil, UIParent)
	Mover.frame = f
	f:SetAllPoints()
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:EnableMouse(true)
	f:EnableMouseWheel(true)
	f:Hide()
	local dim = f:CreateTexture(nil, "BACKGROUND")
	dim:SetAllPoints()
	dim:SetColorTexture(0, 0, 0, 0.45)

	local function guide()
		local g = f:CreateTexture(nil, "BORDER")
		g:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.8)
		g:Hide()
		return g
	end
	f.gx, f.gy = guide(), guide()
	f.gx:SetWidth(1) f.gx:SetPoint("TOP") f.gx:SetPoint("BOTTOM")
	f.gy:SetHeight(1) f.gy:SetPoint("LEFT") f.gy:SetPoint("RIGHT")

	local box = CreateFrame("Button", nil, f)
	f.box = box
	box:RegisterForDrag("LeftButton")
	box.preview = UI.Preview(box, 100)
	box.preview:SetPoint("CENTER")
	box.border = UI.Border(box, C.accent)
	box:SetScript("OnDragStart", function(self)
		local s = UIParent:GetEffectiveScale()
		local mx, my = GetCursorPosition()
		self.dx, self.dy = f.x - mx / s, f.y - my / s
		self:SetScript("OnUpdate", function(b)
			local cx, cy = GetCursorPosition()
			local w, h = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
			local x, y = cx / s + b.dx, cy / s + b.dy
			if math.abs(x) < SNAP then x = 0 end
			if math.abs(y) < SNAP then y = 0 end
			f.x = math.floor(math.max(-w, math.min(w, x)) + 0.5)
			f.y = math.floor(math.max(-h, math.min(h, y)) + 0.5)
			f.gx:SetShown(f.x == 0)
			f.gy:SetShown(f.y == 0)
			Mover:Update()
		end)
	end)
	local function stop(self)
		self:SetScript("OnUpdate", nil)
		f.gx:Hide()
		f.gy:Hide()
	end
	box:SetScript("OnDragStop", stop)
	box:SetScript("OnHide", stop)
	f:SetScript("OnMouseWheel", function(_, delta)
		f.size = math.max(40, math.min(1200, f.size + delta * 10))
		Mover:Update()
	end)

	local bar = CreateFrame("Frame", nil, f)
	bar:SetFrameLevel(box:GetFrameLevel() + 10)
	f.bar = bar
	UI.Fill(bar, C.panel)
	UI.Border(bar, C.line)
	bar:EnableMouse(true)
	local hint = UI.Text(bar, 13, C.text, "CENTER")
	hint:SetPoint("TOP", 0, -14)
	hint:SetText(L.MOVER_HINT)
	f.info = UI.Text(bar, 12, C.muted, "CENTER")
	f.info:SetPoint("TOP", 0, -34)
	local ok = UI.Button(bar, { text = L.SAVE, icon = "check", style = "primary", click = function() Mover:Close(true) end })
	local center = UI.Button(bar, { text = L.CENTER, click = function() f.x, f.y = 0, 0 Mover:Update() end })
	local cancel = UI.Button(bar, { text = L.CANCEL, click = function() Mover:Close(false) end })
	local total = ok:GetWidth() + center:GetWidth() + cancel:GetWidth() + 16
	bar:SetSize(math.max(total, hint:GetStringWidth()) + 40, 100)
	cancel:SetPoint("BOTTOMLEFT", bar, "BOTTOM", -total / 2, 14)
	center:SetPoint("LEFT", cancel, "RIGHT", 8, 0)
	ok:SetPoint("LEFT", center, "RIGHT", 8, 0)
end

function Mover:Update()
	local f, p = self.frame, self.frame.box.preview
	local w, h = ns.FitSize(p.gif, f.size * ns.db.scale / 100)
	f.box:SetSize(w, h)
	p.texture:SetSize(w, h)
	f.box:ClearAllPoints()
	f.box:SetPoint("CENTER", UIParent, "CENTER", f.x, f.y)
	-- The buttons keep to the half of the screen where the GIF is not.
	f.bar:ClearAllPoints()
	if f.y > 0 then f.bar:SetPoint("BOTTOM", 0, 120) else f.bar:SetPoint("TOP", 0, -60) end
	f.info:SetText(ns.L.MOVER_INFO:format(f.x, f.y, f.size))
end

function Mover:Open(trigger)
	local gif = UI.Face(trigger.source) or ns.Media:Get("gs:impact")
	if not self.frame then build() end
	local f = self.frame
	self.trigger = trigger
	f.x, f.y, f.size = trigger.x, trigger.y, trigger.size
	f.box.preview.speed = trigger.speed / 100
	f.box.preview:SetGif(gif, trigger.mirror)
	f.box.preview.texture:SetAlpha(trigger.alpha / 100 * ns.db.opacity / 100)
	f.box.preview:Animate(true)
	self:Update()
	UI.window:Hide()
	f:Show()
end

function Mover:Close(save)
	local f, t = self.frame, self.trigger
	if save then t.x, t.y, t.size = f.x, f.y, f.size end
	f.box.preview:Animate(false)
	f.box.preview:SetGif(nil)
	f:Hide()
	UI.window:Show()
end
