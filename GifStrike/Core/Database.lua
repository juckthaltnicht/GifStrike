-- Saved settings: defaults, and a strict check of whatever was loaded.
local _, ns = ...

local Database = {}
ns.Database = Database

-- Looks and timing shared by every trigger. { default, min, max } or { default, set }
local FIELDS = {
	source = { "gs:impact" },
	chance = { 100, 1, 100 },
	cooldown = { 0, 0, 120 },
	x = { 0, -4000, 4000 },
	y = { 140, -3000, 3000 },
	size = { 220, 40, 1200 },
	alpha = { 100, 5, 100 },
	mode = { "loops", { loops = true, time = true } },
	loops = { 1, 1, 20 },
	time = { 3, 0.5, 30 },
	speed = { 100, 25, 300 },
	enter = { "pop", { none = true, fade = true, pop = true, zoom = true, rise = true, drop = true, shake = true } },
	exit = { "fade", { none = true, fade = true, shrink = true, rise = true } },
	layer = { "HIGH", { LOW = true, HIGH = true, FULLSCREEN = true } },
	glow = { false },
	mirror = { false },
	copies = { 1, 1, 12 },
	spread = { 160, 0, 1000 },
	sound = { "none" },
	-- only used by some triggers
	quality = { 4, 2, 5 },
	kills = { 3, 2, 20 },
	window = { 10, 2, 60 },
	spells = { "" },
	group = { true },
	enabled = { false },
}
Database.FIELDS = FIELDS

-- Fields that "copy look to all triggers" transfers.
Database.LOOK = { "x", "y", "size", "alpha", "mode", "loops", "time", "speed", "enter", "exit", "layer", "glow", "mirror", "copies", "spread" }

local function check(field, value, default)
	local rule = FIELDS[field]
	if default == nil then default = rule[1] end
	if type(value) ~= type(rule[1]) then return default end
	if type(rule[2]) == "table" then return rule[2][value] and value or default end
	if type(value) == "number" then
		if value ~= value then return default end
		return math.max(rule[2], math.min(rule[3], value))
	end
	return value
end
Database.Check = check

local function flag(t, key, default)
	if type(t[key]) ~= "boolean" then t[key] = default end
end

local function number(t, key, default, lo, hi)
	local v = t[key]
	if type(v) ~= "number" or v ~= v then v = default end
	t[key] = math.max(lo, math.min(hi, v))
end

function Database:Load()
	ns.firstRun = type(GifStrikeDB) ~= "table"
	if ns.firstRun then GifStrikeDB = {} end
	local db = GifStrikeDB
	ns.db = db
	db.version = 1

	flag(db, "enabled", true)
	flag(db, "sounds", true)
	flag(db, "minimap", true)
	flag(db, "preload", true)
	flag(db, "inWorld", true)
	flag(db, "inParty", true)
	flag(db, "inRaid", true)
	flag(db, "inPvp", true)
	number(db, "opacity", 100, 5, 100)
	number(db, "scale", 100, 25, 300)
	number(db, "maxActive", 6, 1, 20)
	number(db, "minimapAngle", 205, 0, 360)
	if db.full ~= "skip" then db.full = "replace" end
	if db.channel ~= "SFX" and db.channel ~= "Dialog" then db.channel = "Master" end

	-- Groups
	if type(db.groups) ~= "table" then db.groups = {} end
	local groups, top, used = {}, 0, {}
	for _, g in ipairs(db.groups) do
		if type(g) == "table" and type(g.id) == "number" and not used[g.id] then
			used[g.id] = true
			top = math.max(top, g.id)
			if type(g.name) ~= "string" or g.name == "" then g.name = "?" end
			if g.mode ~= "order" and g.mode ~= "shuffle" then g.mode = "random" end
			local items = {}
			for _, k in ipairs(type(g.items) == "table" and g.items or {}) do
				if type(k) == "string" then items[#items + 1] = k end
			end
			g.items = items
			groups[#groups + 1] = g
		end
	end
	db.groups = groups
	number(db, "nextGroup", top + 1, top + 1, 1e9)

	-- Triggers
	if type(db.triggers) ~= "table" then db.triggers = {} end
	for _, def in ipairs(ns.TriggerList) do
		local t = db.triggers[def.key]
		if type(t) ~= "table" then t = {} db.triggers[def.key] = t end
		for field in pairs(FIELDS) do
			t[field] = check(field, t[field], def.defaults[field])
		end
	end
end

function Database:ResetTrigger(key)
	local def, t = ns.Triggers[key], ns.db.triggers[key]
	for field, rule in pairs(FIELDS) do
		local v = def.defaults[field]
		if v == nil then v = rule[1] end
		t[field] = v
	end
end

function Database:CopyLook(key)
	local from = ns.db.triggers[key]
	for other, t in pairs(ns.db.triggers) do
		if other ~= key then
			for _, field in ipairs(self.LOOK) do t[field] = from[field] end
		end
	end
end
