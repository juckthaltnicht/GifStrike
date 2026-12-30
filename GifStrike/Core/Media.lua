-- Registry of every GIF and sound, plus the groups that pick between them.
local _, ns = ...

local Media = { gifs = {}, order = {}, sounds = {}, soundOrder = {} }
ns.Media = Media

local ROOT = "Interface\\AddOns\\GifStrike\\Media\\"
local LIBRARY = "Interface\\AddOns\\GifStrike_Library\\"
local ATELIER = "Interface\\AddOns\\XPAtelier_Library\\"

ns.TEX = ROOT .. "ui\\"
ns.LOGO = ROOT .. "logo.tga"

local function whole(v, lo, hi)
	return type(v) == "number" and v >= lo and v <= hi and v == math.floor(v)
end

-- The library file can be edited by hand, so every field is checked before use.
local function addGif(prefix, folder, g, own)
	if type(g) ~= "table" or type(g.id) ~= "string" or not g.id:match("^[a-z0-9_]+$") then return end
	if type(g.file) ~= "string" or not g.file:match("^[a-z0-9_]+%.%a%a%a$") then return end
	if not (whole(g.w, 1, 4096) and whole(g.h, 1, 4096) and whole(g.sw, 1, 8192) and whole(g.sh, 1, 8192)) then return end
	if not (whole(g.cols, 1, 4096) and whole(g.n, 1, 4096)) then return end
	if g.cols * g.w > g.sw or math.ceil(g.n / g.cols) * g.h > g.sh then return end

	local ends, total = {}, 0
	for i = 1, g.n do
		local d = g.d
		if type(d) == "table" then d = d[i] end
		if type(d) ~= "number" or d < 1 or d > 1000000 then return end
		total = total + d / 1000
		ends[i] = total
	end
	-- A still picture has no length of its own.
	if g.n == 1 then total = 2 ends[1] = 2 end

	local key = prefix .. g.id
	if Media.gifs[key] then return end
	Media.gifs[key] = {
		key = key, id = g.id, own = own, path = folder .. g.file,
		name = type(g.name) == "string" and g.name:gsub("|", "") or g.id,
		w = g.w, h = g.h, sw = g.sw, sh = g.sh, cols = g.cols, n = g.n,
		ends = ends, length = total,
	}
	Media.order[#Media.order + 1] = key
	return true
end

function Media:Load()
	local lib = GifStrikeLibrary
	if type(lib) == "table" then
		-- Where the converter was last opened from. Add-ons cannot find out their own full path.
		local link = lib.converter
		if type(link) == "string" and #link < 1000 and link:match("^file:///[%w%%%-%._~!$&'%(%)%*%+,;=:@/]+/GifStrike%-Converter%.html$") then
			self.converter = link
		end
		for _, g in ipairs(type(lib.gifs) == "table" and lib.gifs or {}) do
			addGif("my:", LIBRARY, g, true)
		end
		for _, s in ipairs(type(lib.sounds) == "table" and lib.sounds or {}) do
			if type(s) == "table" and type(s.id) == "string" and type(s.file) == "string" and s.file:match("^[a-z0-9_]+%.%a%w%w$") then
				self:AddSound("my:" .. s.id, type(s.name) == "string" and s.name:gsub("|", "") or s.id, LIBRARY .. s.file)
			end
		end
	end
	-- Pictures the player made for the add-on XP Atelier. It reads ours in the same way.
	local atelier = type(XPAtelierLibrary) == "table" and XPAtelierLibrary.gifs
	for _, g in ipairs(type(atelier) == "table" and atelier or {}) do
		local mine = type(g) == "table" and type(g.id) == "string" and self.gifs["my:" .. g.id]
		if mine and mine.w == g.w and mine.h == g.h and mine.n == g.n then
			self.gifs["xp:" .. g.id] = mine -- saved in both: shown once
		else
			addGif("xp:", ATELIER, g, true)
		end
	end
	for _, g in ipairs(ns.BuiltinGifs) do
		addGif("gs:", ROOT .. "gifs\\", g, false)
	end
	for _, g in ipairs(ns.BuiltinGifs) do
		local gif = self.gifs["gs:" .. g.id]
		if gif then gif.name = ns.L["GIF_" .. g.id] end
	end
	for _, s in ipairs(ns.BuiltinSounds) do
		local kit = SOUNDKIT and SOUNDKIT[s[2]]
		if kit then self:AddSound("kit:" .. s[1], ns.L["SOUND_" .. s[1]], kit) end
	end
end

-- Sounds other add-ons share through LibSharedMedia, if it happens to be loaded.
function Media:LoadShared()
	local lsm = LibStub and LibStub("LibSharedMedia-3.0", true)
	if not lsm then return end
	for _, name in ipairs(lsm:List("sound") or {}) do
		local file = lsm:Fetch("sound", name, true)
		if file and name ~= "None" then self:AddSound("lsm:" .. name, name, file) end
	end
end

ns.BuiltinSounds = {
	{ "levelup", "UI_70_ARTIFACT_FORGE_TRAIT_FIRST_TRAIT" },
	{ "readycheck", "READY_CHECK" },
	{ "raidwarning", "RAID_WARNING" },
	{ "coins", "LOOT_WINDOW_COIN_SOUND" },
	{ "quest", "IG_QUEST_LIST_COMPLETE" },
	{ "alarm", "ALARM_CLOCK_WARNING_3" },
	{ "epic", "UI_EPICLOOT_TOAST" },
	{ "auction", "AUCTION_WINDOW_OPEN" },
}

function Media:AddSound(key, name, file)
	if self.sounds[key] then return end
	self.sounds[key] = { key = key, name = name, file = file }
	self.soundOrder[#self.soundOrder + 1] = key
end

function Media:PlaySound(key)
	local s = key and self.sounds[key]
	if not s then return end
	local channel = ns.db.channel
	if type(s.file) == "number" and key:sub(1, 4) == "kit:" then
		pcall(PlaySound, s.file, channel)
	else
		pcall(PlaySoundFile, s.file, channel)
	end
end

function Media:Get(key)
	return key and self.gifs[key]
end

--------------------------------------------------------------------------------
-- Groups
--------------------------------------------------------------------------------

local Groups = { state = {} }
ns.Groups = Groups

function Groups:Find(id)
	for i, g in ipairs(ns.db.groups) do
		if g.id == id then return g, i end
	end
end

function Groups:Create(name)
	local g = { id = ns.db.nextGroup, name = name, mode = "random", items = {} }
	ns.db.nextGroup = g.id + 1
	table.insert(ns.db.groups, g)
	return g
end

function Groups:Delete(id)
	local _, i = self:Find(id)
	if i then table.remove(ns.db.groups, i) end
	self.state[id] = nil
end

function Groups:IndexOf(g, key)
	for i, k in ipairs(g.items) do
		if k == key then return i end
	end
end

function Groups:Toggle(g, key)
	local i = self:IndexOf(g, key)
	if i then table.remove(g.items, i) else table.insert(g.items, key) end
	self.state[g.id] = nil
end

-- mode: "random" (never the same twice in a row), "shuffle" (all once, then again), "order"
local function pick(state, items, mode)
	local n = #items
	if n == 0 then return end
	if n == 1 then return items[1] end
	if mode == "order" then
		state.at = (state.at or 0) % n + 1
		return items[state.at]
	elseif mode == "shuffle" then
		if not state.bag or #state.bag == 0 then
			state.bag = {}
			for i = 1, n do state.bag[i] = items[i] end
			for i = n, 2, -1 do
				local j = math.random(i)
				state.bag[i], state.bag[j] = state.bag[j], state.bag[i]
			end
			-- The next one is taken from the end; do not repeat across two rounds.
			if state.bag[n] == state.last then state.bag[n], state.bag[1] = state.bag[1], state.bag[n] end
		end
		state.last = table.remove(state.bag)
		return state.last
	end
	local choice = items[math.random(n)]
	if choice == state.last then
		local i = 1
		while items[i] ~= choice do i = i + 1 end
		choice = items[(i - 1 + math.random(n - 1)) % n + 1]
	end
	state.last = choice
	return choice
end

-- source: "gif key", "group:<id>", "all" or "mine". Returns a GIF or nil.
function Groups:Resolve(source)
	if type(source) ~= "string" then return end
	local id = tonumber(source:match("^group:(%d+)$"))
	local items, mode, key = {}, "random", source
	if id then
		local g = self:Find(id)
		if not g then return end
		for _, k in ipairs(g.items) do
			if Media.gifs[k] then items[#items + 1] = k end
		end
		mode, key = g.mode, id
	elseif source == "all" or source == "mine" then
		for _, k in ipairs(Media.order) do
			if source == "all" or Media.gifs[k].own then items[#items + 1] = k end
		end
	else
		return Media.gifs[source]
	end
	local state = self.state[key]
	if not state or state.n ~= #items then
		state = { n = #items }
		self.state[key] = state
	end
	return Media.gifs[pick(state, items, mode)]
end

function Groups:SourceName(source)
	local L = ns.L
	if source == "all" then return L.SOURCE_ALL end
	if source == "mine" then return L.SOURCE_MINE end
	local id = type(source) == "string" and tonumber(source:match("^group:(%d+)$"))
	if id then
		local g = self:Find(id)
		return g and g.name or L.MISSING
	end
	local gif = Media:Get(source)
	return gif and gif.name or L.MISSING
end
