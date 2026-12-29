-- What can set off a GIF, and the game events behind it.
--
-- Add-ons may no longer read the combat log, and some event values are "secret" in
-- restricted content. Only events that are open to add-ons are used here, and a value
-- is never looked at before issecretvalue() has cleared it.
local _, ns = ...

local issecretvalue = issecretvalue or function() return false end

-- The value itself, or nil if the game keeps it secret.
local function open(v)
	if issecretvalue(v) then return nil end
	return v
end

local list = {
	{ key = "kill", cat = "combat", options = { "group" }, defaults = { enabled = true, source = "gs:skull", size = 180, y = 170 } },
	{ key = "multikill", cat = "combat", options = { "kills", "window" }, defaults = { source = "gs:crown", size = 280, y = 190 } },
	{ key = "crit", cat = "combat", options = { "group" }, defaults = { enabled = true, group = false, source = "gs:impact", size = 170, x = 230, y = 60, cooldown = 0.5 } },
	{ key = "critTaken", cat = "combat", defaults = { source = "gs:alert", size = 150, x = -230, y = 0, cooldown = 1, enter = "shake" } },
	{ key = "healCrit", cat = "combat", defaults = { source = "gs:ascend", size = 160, x = -230, y = 60, cooldown = 1 } },
	{ key = "avoid", cat = "combat", defaults = { source = "gs:shield", size = 140, x = -230, y = -40, cooldown = 1 } },
	{ key = "miss", cat = "combat", defaults = { source = "gs:heartbreak", size = 130, x = 230, y = -20, cooldown = 1 } },
	{ key = "interrupt", cat = "combat", defaults = { source = "gs:bolt", size = 200 } },
	{ key = "spell", cat = "combat", options = { "spells" }, defaults = { source = "gs:bolt", size = 200, cooldown = 0.5 } },
	{ key = "control", cat = "combat", defaults = { source = "gs:alert", size = 200, enter = "shake", cooldown = 2 } },
	{ key = "combatStart", cat = "combat", defaults = { source = "gs:bolt", size = 180, cooldown = 5 } },
	{ key = "combatEnd", cat = "combat", defaults = { source = "gs:shield", size = 180, cooldown = 5 } },
	{ key = "pvpKill", cat = "pvp", defaults = { enabled = true, source = "gs:skull", size = 300, y = 190, enter = "zoom" } },
	{ key = "honorKill", cat = "pvp", defaults = { source = "gs:crown", size = 180, cooldown = 1 } },
	{ key = "duelEnd", cat = "pvp", defaults = { source = "gs:confetti", size = 340 } },
	{ key = "bossStart", cat = "group", defaults = { source = "gs:alert", size = 220 } },
	{ key = "bossKill", cat = "group", defaults = { enabled = true, source = "gs:crown", size = 340, y = 190, loops = 2 } },
	{ key = "wipe", cat = "group", defaults = { source = "gs:heartbreak", size = 340 } },
	{ key = "readyCheck", cat = "group", defaults = { source = "gs:alert", size = 220, loops = 2 } },
	{ key = "queuePop", cat = "group", defaults = { source = "gs:alert", size = 280, loops = 3 } },
	{ key = "groupJoin", cat = "group", defaults = { source = "gs:confetti", size = 280 } },
	{ key = "levelUp", cat = "character", defaults = { enabled = true, source = "gs:ascend", size = 340, y = 190, loops = 2 } },
	{ key = "questDone", cat = "character", defaults = { source = "gs:confetti", size = 300 } },
	{ key = "questAccept", cat = "character", defaults = { source = "gs:bolt", size = 140 } },
	{ key = "achievement", cat = "character", defaults = { source = "gs:crown", size = 300, loops = 2 } },
	{ key = "loot", cat = "character", options = { "quality" }, defaults = { enabled = true, source = "gs:loot", size = 220, x = -270, y = 170, loops = 2 } },
	{ key = "mount", cat = "character", defaults = { source = "gs:confetti", size = 340, loops = 2 } },
	{ key = "death", cat = "character", defaults = { enabled = true, source = "gs:heartbreak", size = 320, enter = "drop" } },
	{ key = "revive", cat = "character", defaults = { source = "gs:ascend", size = 260 } },
	{ key = "whisper", cat = "character", defaults = { source = "gs:alert", size = 120, x = -420, y = -160, cooldown = 10 } },
	{ key = "login", cat = "character", defaults = { source = "gs:bolt", size = 260 } },
}

ns.TriggerList, ns.Triggers = list, {}
ns.TriggerCategories = { "combat", "pvp", "group", "character" }
for _, def in ipairs(list) do
	def.options = def.options or {}
	ns.Triggers[def.key] = def
end

local Engine = { last = {}, kills = {} }
ns.Engine = Engine

local function allowedHere()
	local inside, kind = IsInInstance()
	local db = ns.db
	if not inside or kind == "none" then return db.inWorld end
	if kind == "raid" then return db.inRaid end
	if kind == "pvp" or kind == "arena" then return db.inPvp end
	return db.inParty
end

function Engine:Fire(key)
	local db, t = ns.db, ns.db.triggers[key]
	if not db.enabled or not t.enabled or not allowedHere() then return end
	local now = GetTime()
	-- 0.05 s: the same thing reported by two events counts once.
	if self.last[key] and now - self.last[key] < math.max(0.05, t.cooldown) then return end
	if t.chance < 100 and math.random(100) > t.chance then return end
	self.last[key] = now
	ns.Player:Play(t)
end

--------------------------------------------------------------------------------
-- Kills
--------------------------------------------------------------------------------

local function isMine(guid)
	return guid == open(UnitGUID("player")) or (guid ~= nil and guid == open(UnitGUID("pet")))
end

function Engine:Kill(attacker, target)
	attacker, target = open(attacker), open(target)
	if attacker then
		if not isMine(attacker) then return end
	elseif IsInGroup() and not ns.db.triggers.kill.group then
		-- The game hides who it was, and it could have been somebody else.
		return
	end

	local now, kills = GetTime(), self.kills
	kills[#kills + 1] = now
	local multi = ns.db.triggers.multikill
	while kills[1] and now - kills[1] > multi.window do table.remove(kills, 1) end
	if multi.enabled and #kills >= multi.kills then
		self.kills = {}
		self:Fire("multikill")
	end

	if target and target:sub(1, 7) == "Player-" and ns.db.triggers.pvpKill.enabled then
		self:Fire("pvpKill")
	else
		self:Fire("kill")
	end
end

--------------------------------------------------------------------------------
-- Hits
--------------------------------------------------------------------------------

local AVOID = { DODGE = true, PARRY = true, BLOCK = true }
local MISS = { DODGE = true, PARRY = true, MISS = true, RESIST = true, IMMUNE = true, EVADE = true }

function Engine:UnitCombat(unit, action, flag)
	unit, action, flag = open(unit), open(action), open(flag)
	if not unit or not action then return end
	local critical = flag == "CRITICAL"
	if unit == "player" then
		if critical and action == "WOUND" then self:Fire("critTaken")
		elseif critical and action == "HEAL" then self:Fire("healCrit")
		elseif AVOID[action] then self:Fire("avoid") end
	elseif unit == "target" then
		if open(UnitCanAttack("player", "target")) == false then return end
		-- The game does not say who landed a hit. Alone it was you; in a group, a hit
		-- right after one of your own spells is taken as yours unless everything counts.
		if not ns.db.triggers.crit.group and IsInGroup() and GetTime() - (self.lastCast or -10) > 1.5 then return end
		if critical and action == "WOUND" then self:Fire("crit")
		elseif MISS[action] then self:Fire("miss") end
	end
end

--------------------------------------------------------------------------------
-- Spells
--------------------------------------------------------------------------------

function Engine:ParseSpells()
	self.spells = { any = false }
	for part in ns.db.triggers.spell.spells:gmatch("[^,;\n]+") do
		part = part:match("^%s*(.-)%s*$")
		if part ~= "" then
			self.spells.any = true
			self.spells[tonumber(part) or part:lower()] = true
		end
	end
end

local function spellName(id)
	if C_Spell and C_Spell.GetSpellName then return open(C_Spell.GetSpellName(id)) end
	return GetSpellInfo and (GetSpellInfo(id))
end

function Engine:SpellCast(spellID)
	self.lastCast = GetTime()
	if not ns.db.triggers.spell.enabled then return end
	if not self.spells then self:ParseSpells() end
	spellID = open(spellID)
	if not self.spells.any or not spellID then return end
	if self.spells[spellID] then return self:Fire("spell") end
	local name = spellName(spellID)
	if name and (self.spells[name:lower()] or self.spells[name]) then self:Fire("spell") end
end

--------------------------------------------------------------------------------
-- Loot
--------------------------------------------------------------------------------

local lootPatterns
local function buildLootPatterns()
	lootPatterns = {}
	for _, name in ipairs({ "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF" }) do
		local text = _G[name]
		if type(text) == "string" then
			text = text:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0")
			-- "%s" and "%d", also in their numbered form "%1$s"
			text = text:gsub("%%%d*%%?%$?s", "(.+)"):gsub("%%%d*%%?%$?d", "%%d+")
			lootPatterns[#lootPatterns + 1] = "^" .. text
		end
	end
end

local function qualityOf(link)
	if C_Item and C_Item.GetItemQualityByID then
		local q = open(C_Item.GetItemQualityByID(link))
		if q then return q end
	end
	local info = C_Item and C_Item.GetItemInfo or GetItemInfo
	if info then return open((select(3, info(link)))) end
end

function Engine:Loot(text)
	text = open(text)
	if not text or not ns.db.triggers.loot.enabled then return end
	if not lootPatterns then buildLootPatterns() end
	for _, pattern in ipairs(lootPatterns) do
		local link = text:match(pattern)
		if link then
			local quality = qualityOf(link)
			if quality and quality >= ns.db.triggers.loot.quality then self:Fire("loot") end
			return
		end
	end
end

--------------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------------

local handlers = {
	PARTY_KILL = function(attacker, target) Engine:Kill(attacker, target) end,
	PLAYER_REGEN_DISABLED = function() Engine:Fire("combatStart") end,
	PLAYER_REGEN_ENABLED = function() Engine:Fire("combatEnd") end,
	DUEL_FINISHED = function() Engine:Fire("duelEnd") end,
	ENCOUNTER_START = function() Engine:Fire("bossStart") end,
	ENCOUNTER_END = function(_, _, _, _, success)
		success = open(success)
		if success == 1 then Engine:Fire("bossKill") elseif success == 0 then Engine:Fire("wipe") end
	end,
	READY_CHECK = function() Engine:Fire("readyCheck") end,
	LFG_PROPOSAL_SHOW = function() Engine:Fire("queuePop") end,
	GROUP_JOINED = function() Engine:Fire("groupJoin") end,
	PLAYER_LEVEL_UP = function() Engine:Fire("levelUp") end,
	QUEST_TURNED_IN = function() Engine:Fire("questDone") end,
	QUEST_ACCEPTED = function() Engine:Fire("questAccept") end,
	ACHIEVEMENT_EARNED = function(_, already) if not open(already) then Engine:Fire("achievement") end end,
	CHAT_MSG_LOOT = function(text) Engine:Loot(text) end,
	NEW_MOUNT_ADDED = function() Engine:Fire("mount") end,
	PLAYER_DEAD = function() Engine.dead = true Engine.kills = {} Engine:Fire("death") end,
	CHAT_MSG_WHISPER = function() Engine:Fire("whisper") end,
	CHAT_MSG_BN_WHISPER = function() Engine:Fire("whisper") end,
}
local function revived()
	-- PLAYER_ALIVE also fires when a ghost leaves its body.
	if Engine.dead and open(UnitIsDeadOrGhost("player")) == false then
		Engine.dead = false
		Engine:Fire("revive")
	end
end
handlers.PLAYER_ALIVE = revived
handlers.PLAYER_UNGHOST = revived

local function interrupted(_, _, _, by)
	by = open(by)
	if by and isMine(by) then Engine:Fire("interrupt") end
end

local unitHandlers = {
	UNIT_COMBAT = { function(...) Engine:UnitCombat(...) end, "player", "target" },
	UNIT_SPELLCAST_SUCCEEDED = { function(_, _, spellID) Engine:SpellCast(spellID) end, "player" },
	UNIT_SPELLCAST_INTERRUPTED = { interrupted, "target", "focus" },
	UNIT_SPELLCAST_CHANNEL_STOP = { interrupted, "target", "focus" },
	PLAYER_PVP_KILLS_CHANGED = { function() Engine:Fire("honorKill") end, "player" },
	LOSS_OF_CONTROL_ADDED = { function() Engine:Fire("control") end, "player" },
}
Engine.handlers, Engine.unitHandlers = handlers, unitHandlers

function Engine:Start()
	local frame = CreateFrame("Frame")
	self.frame = frame
	frame:SetScript("OnEvent", function(_, event, ...)
		local h = handlers[event]
		if h then h(...) else unitHandlers[event][1](...) end
	end)
	-- An event a game version does not have is simply left out.
	local function valid(event)
		return not (C_EventUtils and C_EventUtils.IsEventValid) or C_EventUtils.IsEventValid(event)
	end
	for event in pairs(handlers) do
		if valid(event) then pcall(frame.RegisterEvent, frame, event) end
	end
	for event, h in pairs(unitHandlers) do
		if valid(event) then pcall(frame.RegisterUnitEvent, frame, event, unpack(h, 2)) end
	end
end
