-- Shows GIFs: one pooled frame per playing animation, driven by the clock.
local _, ns = ...

local Player = { active = {}, pool = {} }
ns.Player = Player

local ENTER, EXIT = 0.22, 0.3

-- Sets the texture to the frame that belongs to `t` seconds. Returns that frame.
function ns.ShowFrame(texture, gif, t, mirror, last)
	t = t % gif.length
	local ends, i = gif.ends, last or 1
	if i > gif.n or (i > 1 and t < ends[i - 1]) then i = 1 end
	while i < gif.n and t >= ends[i] do i = i + 1 end
	if i ~= last then
		local col, row = (i - 1) % gif.cols, math.floor((i - 1) / gif.cols)
		-- Half a pixel inwards, so neighbouring frames never shine through.
		local l, r = (col * gif.w + 0.5) / gif.sw, ((col + 1) * gif.w - 0.5) / gif.sw
		if mirror then l, r = r, l end
		texture:SetTexCoord(l, r, (row * gif.h + 0.5) / gif.sh, ((row + 1) * gif.h - 0.5) / gif.sh)
	end
	return i
end

-- Width and height for a GIF whose longer side is `size`.
function ns.FitSize(gif, size)
	if gif.w >= gif.h then return size, size * gif.h / gif.w end
	return size * gif.w / gif.h, size
end

function ns.SetGif(texture, gif)
	-- false means the game does not know the file yet (it was added while the game was running).
	if texture:SetTexture(gif.path) == false then gif.missing = true end
end

local function release(f)
	f:Hide()
	for i, other in ipairs(Player.active) do
		if other == f then table.remove(Player.active, i) break end
	end
	Player.pool[#Player.pool + 1] = f
end

local function update(f)
	local o, age = f.opt, GetTime() - f.start
	if age < 0 then return end
	if age >= f.length then return release(f) end
	f.index = ns.ShowFrame(f.texture, f.gif, age * o.speed, o.mirror, f.index)

	local alpha, scale, dx, dy = 1, 1, 0, 0
	if age < ENTER and o.enter ~= "none" then
		local p = age / ENTER
		local e = 1 - (1 - p) ^ 3
		alpha = math.min(1, p * 2)
		if o.enter == "pop" then
			local q = p - 1
			scale = math.max(0.05, 1 + 2.7 * q ^ 3 + 1.7 * q ^ 2)
		elseif o.enter == "zoom" then scale = 2 - e
		elseif o.enter == "rise" then dy = -60 * (1 - e)
		elseif o.enter == "drop" then dy = 90 * (1 - e)
		elseif o.enter == "shake" then alpha = 1 dx = math.sin(p * 28) * 14 * (1 - p) dy = math.cos(p * 23) * 8 * (1 - p)
		else alpha = p end
	end
	local left = f.length - age
	if left < f.exitTime then
		local p = left / f.exitTime
		alpha = alpha * p
		if o.exit == "shrink" then scale = scale * math.max(0.05, p)
		elseif o.exit == "rise" then dy = dy + 50 * (1 - p) end
	end
	f:SetAlpha(alpha * o.alpha)
	f:SetSize(f.w * scale, f.h * scale)
	f:SetPoint("CENTER", UIParent, "CENTER", f.x + dx, f.y + dy)
end

local function acquire()
	local f = table.remove(Player.pool)
	if f then return f end
	f = CreateFrame("Frame", nil, UIParent)
	f:Hide()
	f:EnableMouse(false)
	f.texture = f:CreateTexture(nil, "ARTWORK")
	f.texture:SetAllPoints()
	f:SetScript("OnUpdate", update)
	return f
end

-- opt: the settings of a trigger. Returns the frame, or nil if nothing was shown.
function Player:Show(gif, opt, dx, dy, delay)
	local db = ns.db
	-- Several copies at once count as one, so they never push each other out.
	if #self.active >= math.max(db.maxActive, opt.copies) then
		if db.full == "skip" then return end
		release(self.active[1])
	end
	local f = acquire()
	local o = f.opt or {}
	f.opt = o
	o.enter, o.exit, o.mirror = opt.enter, opt.exit, opt.mirror
	o.speed = opt.speed / 100
	o.alpha = opt.alpha / 100 * db.opacity / 100
	f.gif, f.index = gif, nil
	f.w, f.h = ns.FitSize(gif, opt.size * db.scale / 100)
	f.x, f.y = opt.x + (dx or 0), opt.y + (dy or 0)
	f.start = GetTime() + (delay or 0)
	f.length = opt.mode == "time" and opt.time or opt.loops * gif.length / o.speed
	f.length = math.max(0.1, f.length)
	f.exitTime = opt.exit == "none" and 0 or math.min(EXIT, f.length / 3)
	f:SetFrameStrata(opt.layer == "FULLSCREEN" and "FULLSCREEN_DIALOG" or opt.layer)
	ns.SetGif(f.texture, gif)
	f.texture:SetBlendMode(opt.glow and "ADD" or "BLEND")
	self.active[#self.active + 1] = f
	f:SetAlpha(0)
	f:Show()
	update(f)
	return f
end

-- Plays what a trigger (or a test click) asks for.
function Player:Play(opt, source)
	local shown
	for i = 1, opt.copies do
		local gif = ns.Groups:Resolve(source or opt.source)
		if not gif then break end
		local dx, dy = 0, 0
		if opt.copies > 1 then
			dx, dy = math.random(-opt.spread, opt.spread), math.random(-opt.spread, opt.spread)
		end
		shown = self:Show(gif, opt, dx, dy, (i - 1) * 0.07) or shown
	end
	if ns.db.sounds and opt.sound ~= "none" then ns.Media:PlaySound(opt.sound) end
	return shown
end

function Player:StopAll()
	while self.active[1] do release(self.active[1]) end
end

-- Keeps the sheets of all enabled triggers in memory, so the first play has no delay.
function Player:Preload()
	local want, n = {}, 0
	if ns.db.preload and ns.db.enabled then
		local function add(key)
			local gif = ns.Media:Get(key)
			if gif and not want[gif.path] and n < 24 then want[gif.path] = true n = n + 1 end
		end
		for _, t in pairs(ns.db.triggers) do
			if t.enabled then
				local g = ns.Groups:Find(tonumber(t.source:match("^group:(%d+)$")))
				if g then
					for _, key in ipairs(g.items) do add(key) end
				else
					add(t.source)
				end
			end
		end
	end
	if not self.holder then
		self.holder = CreateFrame("Frame", nil, UIParent)
		self.holder:SetSize(1, 1)
		self.holder:SetPoint("BOTTOMLEFT")
		self.holder:SetAlpha(0)
		self.held = {}
	end
	local i = 0
	for path in pairs(want) do
		i = i + 1
		local t = self.held[i]
		if not t then
			t = self.holder:CreateTexture(nil, "BACKGROUND")
			t:SetAllPoints()
			self.held[i] = t
		end
		if t.path ~= path then t:SetTexture(path) t.path = path end
	end
	for k = i + 1, #self.held do self.held[k]:SetTexture(nil) self.held[k].path = nil end
end
