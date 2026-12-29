-- Start-up, slash commands, minimap button.
local ADDON, ns = ...

local getMetadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
ns.VERSION = getMetadata(ADDON, "Version") or "?"

local function say(text) print("|cffffd23fGifStrike|r: " .. text) end

function ns.SetEnabled(on)
	ns.db.enabled = on
	if not on then ns.Player:StopAll() end
	ns.Player:Preload()
	if ns.UI.window then ns.UI.window.master:Refresh() end
end

--------------------------------------------------------------------------------
-- Minimap button
--------------------------------------------------------------------------------

local button
local function place()
	local a = math.rad(ns.db.minimapAngle)
	local r = Minimap:GetWidth() / 2 + 6
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function tooltip(owner, anchor)
	GameTooltip:SetOwner(owner, anchor)
	GameTooltip:SetText("GifStrike", 1, 0.824, 0.247)
	GameTooltip:AddLine(ns.L.TIP_LEFT, 1, 1, 1)
	GameTooltip:AddLine(ns.L.TIP_RIGHT, 1, 1, 1)
	GameTooltip:Show()
end

local function click(mouse)
	if mouse == "RightButton" then
		ns.SetEnabled(not ns.db.enabled)
		say(ns.db.enabled and ns.L.IS_ON or ns.L.IS_OFF)
	else
		ns.UI.ToggleWindow()
	end
end

function ns.UpdateMinimap()
	if not button then
		if not ns.db.minimap or not Minimap then return end
		button = CreateFrame("Button", "GifStrikeMinimapButton", Minimap)
		button:SetSize(28, 28)
		button:SetFrameStrata("MEDIUM")
		button:SetFrameLevel(8)
		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		button:RegisterForDrag("LeftButton")
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetTexture(ns.LOGO)
		icon:SetAllPoints()
		button:SetScript("OnClick", function(_, mouse) click(mouse) end)
		button:SetScript("OnEnter", function(self) tooltip(self, "ANCHOR_LEFT") end)
		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
		button:SetScript("OnDragStart", function(self)
			self:SetScript("OnUpdate", function()
				local s = Minimap:GetEffectiveScale()
				local x, y = GetCursorPosition()
				local mx, my = Minimap:GetCenter()
				ns.db.minimapAngle = math.deg(math.atan2(y / s - my, x / s - mx)) % 360
				place()
			end)
		end)
		button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	end
	button:SetShown(ns.db.minimap)
	place()
end

-- The add-on list next to the minimap
function GifStrike_OnCompartmentClick(_, mouse) click(mouse) end
function GifStrike_OnCompartmentEnter(_, owner) tooltip(owner, "ANCHOR_LEFT") end
function GifStrike_OnCompartmentLeave() GameTooltip:Hide() end

--------------------------------------------------------------------------------
-- Slash commands
--------------------------------------------------------------------------------

-- /gifs play <name> works in macros: any GIF or group, or the name of a trigger.
local function play(name)
	name = name:lower()
	for _, def in ipairs(ns.TriggerList) do
		if name == def.key:lower() or name == ns.L["T_" .. def.key]:lower() then
			ns.Player:Play(ns.db.triggers[def.key])
			return
		end
	end
	local source
	for _, g in ipairs(ns.db.groups) do
		if g.name:lower() == name then source = "group:" .. g.id end
	end
	for _, key in ipairs(ns.Media.order) do
		local gif = ns.Media.gifs[key]
		if not source and (gif.name:lower() == name or gif.id == name) then source = key end
	end
	if source then ns.Player:Play(ns.db.triggers.kill, source) else say(ns.L.NOT_FOUND:format(name)) end
end

SLASH_GIFSTRIKE1, SLASH_GIFSTRIKE2 = "/gifstrike", "/gifs"
SlashCmdList.GIFSTRIKE = function(input)
	local command, rest = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
	command = command:lower()
	if command == "" then
		ns.UI.ToggleWindow()
	elseif command == "on" or command == "off" then
		ns.SetEnabled(command == "on")
		say(ns.db.enabled and ns.L.IS_ON or ns.L.IS_OFF)
	elseif command == "stop" then
		ns.Player:StopAll()
	elseif command == "play" and rest ~= "" then
		if ns.db.enabled then play((rest:gsub("|", ""))) end
	else
		say(ns.L.SLASH_HELP)
		for _, line in ipairs({ "/gifs", "/gifs play <name>", "/gifs stop", "/gifs on", "/gifs off" }) do print("  |cffffd23f" .. line .. "|r") end
	end
end

--------------------------------------------------------------------------------
-- Start
--------------------------------------------------------------------------------

-- Opens the window once after the installation, and the news once after each update. Never in combat.
local function welcome()
	if ns.db.seen == ns.VERSION then return end
	if InCombatLockdown() then
		C_Timer.After(3, welcome)
		return
	end
	ns.db.seen = ns.VERSION
	ns.UI.Open(ns.firstRun and "triggers" or "news")
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("PLAYER_ENTERING_WORLD")
boot:SetScript("OnEvent", function(self, event, arg)
	if event == "ADDON_LOADED" then
		if arg ~= ADDON then return end
		self:UnregisterEvent("ADDON_LOADED")
		ns.Database:Load()
	elseif event == "PLAYER_LOGIN" then
		ns.Media:Load()
		ns.Media:LoadShared()
		ns.Engine.dead = UnitIsDeadOrGhost("player") == true
		ns.Engine:Start()
		ns.UpdateMinimap()
		ns.Player:Preload()
	else
		self:UnregisterEvent("PLAYER_ENTERING_WORLD")
		C_Timer.After(2, welcome)
		-- arg: true after a login, false after /reload
		if arg then C_Timer.After(2, function() ns.Engine:Fire("login") end) end
	end
end)
