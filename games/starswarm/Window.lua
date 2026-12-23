-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- The window, its keys and the saved run (account-wide, as Tetris').
--
-- Maps/Arcade.lua in Polestar opens the games it lists, puts them away before a landing and keeps one
-- open at a time. A Polestar that doesn't list "starswarm" ignores the Register below; then /starswarm
-- (once Polestar_Arcade is loaded) opens the game, and watch() here does those jobs.
local ADDON, game = ...
local ns = Polestar
local Engine, L = game.Starswarm, ns.L

local ID, COMMAND = "starswarm", "/starswarm"
local PAD, TOP = 16, 70
local WIDTH, HEIGHT = Engine.WIDTH + 2 * PAD, Engine.HEIGHT + TOP + 48
local BAR = 170
local LANDING = 10 -- seconds of flight left: the game is put away, as Polestar does
local media = "Interface\\AddOns\\" .. ADDON .. "\\games\\starswarm\\Media\\"

local Starswarm = {}
local db, run, frame
local sprites, held, keymap = {}, {}, {}
local watchIn, wasFlying, landingSeen = 0, false, false

-- Each sprite: its file, its size in pixels and its colour.
local LOOKS = {
	bat = { "bat", 30, 0.72, 0.52, 1 },
	ghoul = { "ghoul", 32, 0.45, 0.85, 0.5 },
	brute = { "brute", 48, 0.95, 0.42, 0.35 },
	gem = { "gem", 12, 0.35, 0.85, 1 },
	bolt = { "dot", 12, 1, 0.92, 0.55 },
	moon = { "moon", 22, 0.85, 0.9, 1 },
}

local TEXT = {
	bolt = { L["Star bolt"], L["Hits harder and fires faster, with more bolts at ranks 3 and 5"] },
	moons = { L["Moons"], L["One more moon circles you and strikes what it touches"] },
	nova = { L["Nova"], L["A burst around you: stronger, wider and more often"] },
	speed = { L["Swiftness"], L["You move faster"] },
	magnet = { L["Magnet"], L["Gems fly to you from farther away"] },
	health = { L["Vigor"], L["25 more health, and heals 50"] },
}

---------------------------------------------------------------------------
-- The saved run
---------------------------------------------------------------------------

local function readSaved()
	if type(Polestar_StarswarmDB) ~= "table" then Polestar_StarswarmDB = {} end
	db = Polestar_StarswarmDB
	db.bestTime = tonumber(db.bestTime) or 0
	db.bestKills = tonumber(db.bestKills) or 0
	if not Engine.Valid(db.run) or db.run.over then db.run = nil end
	run = db.run
	if run then run.paused = true end
end

-- The saved variables are there once the client says this folder is loaded, after its files ran.
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
	if name ~= ADDON then return end
	self:UnregisterEvent("ADDON_LOADED")
	readSaved()
end)

local function newRun()
	run = Engine.New()
	db.run = run
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local function clock(seconds)
	seconds = math.floor(seconds)
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

-- The textures of one look, made as they are first needed and used again each frame.
local function draw(look, x, y, flash)
	local pool = sprites[look]
	pool.used = pool.used + 1
	local tex = pool[pool.used]
	if not tex then
		local how = LOOKS[look]
		tex = frame.Field:CreateTexture(nil, "ARTWORK", nil, pool.layer)
		tex:SetTexture(media .. how[1])
		tex:SetSize(how[2], how[2])
		tex:SetVertexColor(how[3], how[4], how[5])
		pool[pool.used] = tex
	end
	-- Struck: halfway to white. All the way, a nova in a crowd would light up the whole window.
	flash = flash and true or false
	if (tex.flash or false) ~= flash then
		tex.flash = flash
		if flash then
			tex:SetVertexColor((1 + LOOKS[look][3]) / 2, (1 + LOOKS[look][4]) / 2, (1 + LOOKS[look][5]) / 2)
		else
			tex:SetVertexColor(LOOKS[look][3], LOOKS[look][4], LOOKS[look][5])
		end
	end
	tex:SetPoint("CENTER", frame.Field, "TOPLEFT", x, -y)
	tex:Show()
end

local function drawMoon(x, y) draw("moon", x, y) end

local function render()
	for _, pool in pairs(sprites) do
		pool.before, pool.used = pool.used, 0
	end
	for _, g in ipairs(run.gems) do draw("gem", g.x, g.y) end
	for _, e in ipairs(run.enemies) do draw(e.kind, e.x, e.y, e.flash) end
	for _, b in ipairs(run.bolts) do draw("bolt", b.x, b.y) end
	Engine.EachMoon(run, drawMoon)
	for _, pool in pairs(sprites) do
		for i = pool.used + 1, pool.before do pool[i]:Hide() end
	end

	local player = frame.Player
	player:SetPoint("CENTER", frame.Field, "TOPLEFT", run.x, -run.y)
	-- Blinks while nothing can hurt it.
	player:SetAlpha(run.rest > 0 and not run.over and math.floor(run.rest * 12) % 2 == 0 and 0.35 or 1)
	frame.Ring:SetShown(run.novaShown ~= nil)
	if run.novaShown then
		local size = 2 * Engine.NovaRadius(run) * (0.4 + 0.6 * run.novaShown)
		frame.Ring:SetSize(size, size)
		frame.Ring:SetPoint("CENTER", frame.Field, "TOPLEFT", run.x, -run.y)
		frame.Ring:SetAlpha(1 - run.novaShown)
	end

	local health = run.hp / Engine.MaxHP(run)
	frame.Health:SetWidth(math.max(1, BAR * health))
	frame.Health:SetShown(health > 0)
	local xp = math.min(1, run.xp / Engine.XPNeeded(run.level))
	frame.XP:SetWidth(math.max(1, Engine.WIDTH * xp))
	frame.XP:SetShown(xp > 0)
	frame.Time:SetText(clock(math.ceil(Engine.LENGTH - run.time)))
	frame.Count:SetText(L["Level %d   Kills %d"]:format(run.level, run.kills))
end

-- The panel over the arena: an upgrade to pick, the start, a pause or the end. None while playing.
local function panel()
	local W, p = ns.Widgets, frame.Panel
	local choosing = run.choices and not run.over and not run.paused
	p:SetShown(run.paused or run.over or choosing or false)
	for i, button in ipairs(p.Choices) do
		local id = choosing and run.choices[i]
		button:SetShown(id and true or false)
		if id then
			W.SetButtonText(button, ("%d   %s"):format(i, TEXT[id][1]))
			button:SetWidth(200)
			button.Note:SetText(TEXT[id][2])
		end
	end
	p.Go:SetShown(not choosing)
	p.Text:SetShown(not choosing)
	p.Title:ClearAllPoints()
	p.Title:SetPoint("TOP", p, "TOP", 0, choosing and -40 or -110)
	if choosing then
		p.Title:SetText(L["Level %d: pick one"]:format(run.level))
	elseif run.over then
		p.Title:SetText(run.won and L["You outlasted the swarm!"] or L["The swarm got you"])
		p.Text:SetText(L["Survived %s with %d kills\nBest: %s, %d kills"]:format(clock(run.time), run.kills, clock(db.bestTime), db.bestKills))
		W.SetButtonText(p.Go, L["Play again"])
	elseif run.time == 0 then
		p.Title:SetText(L["Survive %s"]:format(clock(Engine.LENGTH)))
		p.Text:SetText(L["Move to stay alive. Your weapons fire on their own.\nPick up gems to level up."])
		W.SetButtonText(p.Go, L["Start"])
	else
		p.Title:SetText(L["Paused"])
		p.Text:SetText(L["Your run is saved. Move to go on."])
		W.SetButtonText(p.Go, L["Resume"])
	end
end

local function refresh()
	render()
	panel()
end

---------------------------------------------------------------------------
-- Keys
---------------------------------------------------------------------------

local ARROWS = { UP = "up", DOWN = "down", LEFT = "left", RIGHT = "right" }
local LETTERS = { W = "up", S = "down", A = "left", D = "right" }
local BINDINGS = { MOVEFORWARD = "up", MOVEBACKWARD = "down", STRAFELEFT = "left", TURNLEFT = "left", STRAFERIGHT = "right", TURNRIGHT = "right" }
-- The number row, and what it gives without Shift on AZERTY.
local PICKS = { ["1"] = 1, ["2"] = 2, ["3"] = 3, NUMPAD1 = 1, NUMPAD2 = 2, NUMPAD3 = 3, ["&"] = 1, ["\195\169"] = 2, ['"'] = 3 }
local COMMANDS = { P = true, ESCAPE = true, SPACE = true, ENTER = true }

-- The arrows, then the keys the character moves with in WoW, then WASD where those left it free.
local function readKeys()
	keymap = {}
	for key, way in pairs(ARROWS) do keymap[key] = way end
	for binding, way in pairs(BINDINGS) do
		for _, key in ipairs({ GetBindingKey(binding) }) do
			if not (keymap[key] or COMMANDS[key] or PICKS[key]) then keymap[key] = way end
		end
	end
	for key, way in pairs(LETTERS) do keymap[key] = keymap[key] or way end
end

local function direction()
	local x, y = 0, 0
	local up, down, left, right
	for key in pairs(held) do
		local way = keymap[key]
		up, down = up or way == "up", down or way == "down"
		left, right = left or way == "left", right or way == "right"
	end
	if left then x = x - 1 end
	if right then x = x + 1 end
	if up then y = y - 1 end
	if down then y = y + 1 end
	return x, y
end

-- Start, Resume or Play again, whichever the panel shows.
local function go()
	if run.over then newRun() end
	run.paused = false
	refresh()
end

local function pause()
	if run.over then return end
	run.paused = not run.paused
	refresh()
end

local function choose(n)
	if not run.paused and not run.over and Engine.Choose(run, n) then refresh() end
end

local function onKeyDown(_, key)
	if key == "ESCAPE" then
		Starswarm.Close()
	elseif key == "P" then
		pause()
	elseif PICKS[key] then
		choose(PICKS[key])
	elseif key == "SPACE" or key == "ENTER" then
		if run.paused or run.over then go() end
	elseif keymap[key] then
		held[key] = true
		-- Only a pause: after the end a key still held must not start the next run.
		if run.paused then go() end
	end
end

local function onKeyUp(_, key) held[key] = nil end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local function finish()
	db.bestTime = math.max(db.bestTime, run.time)
	db.bestKills = math.max(db.bestKills, run.kills)
	db.run = nil
end

-- Does this Polestar list the game? (It is available once this file runs; a Polestar that doesn't know it says no.)
local function managed() return ns.Arcade.Available(ID) end

-- What Polestar does for the games it lists: away before the landing, and when another game opens.
local function watch()
	if managed() then return end
	local active = ns.Arcade.Active()
	if active and active ~= ID then
		Starswarm.Close()
		return
	end
	local flying, left = ns.Maps.GetFlight()
	flying = flying ~= nil or ns.Compat.IsOnTaxi()
	local landing = flying and left ~= nil and left <= LANDING
	if (landing and not landingSeen) or (wasFlying and not flying) then
		if Starswarm.Close() then
			ns.Print(L["Starswarm is saved and paused for the landing: type %s to continue."]:format(COMMAND))
		end
	end
	wasFlying, landingSeen = flying, landing
end

local function onUpdate(_, dt)
	watchIn = watchIn - dt
	if watchIn <= 0 then
		watchIn = 0.5
		watch()
		if not Starswarm.IsOpen() then return end
	end
	if not Engine.Tick(run, dt, direction()) then return end
	render()
	if run.over then finish() end
	if run.over or run.choices then panel() end
end

local function onCombat()
	if Starswarm.Close() then
		ns.Print(L["Starswarm is saved and paused for the fight: type %s to continue."]:format(managed() and ns.Arcade.ResumeCommand(ID) or COMMAND))
	end
end

local function build()
	local W, Theme = ns.Widgets, ns.Theme
	local f = CreateFrame("Frame", "PolestarStarswarm", ns.UIParent)
	f:SetSize(WIDTH, HEIGHT)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:EnableKeyboard(true)
	f:Hide()
	f.psBgAlpha = 1
	Theme.Skin(f, "window")

	local header = CreateFrame("Frame", nil, f)
	header:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
	header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -44, -2)
	header:SetHeight(34)
	ns.DragWindow(header, f)
	local title = W.Text(f, "title", "title")
	title:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -12)
	title:SetText(L["Starswarm"])
	local close = W.IconButton(f, "close", 24, L["Close"], function() Starswarm.Close() end)
	close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -9)

	local track = W.Tex(f, "ARTWORK", nil, "track")
	track:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -48)
	track:SetSize(BAR, 10)
	f.Health = f:CreateTexture(nil, "OVERLAY")
	f.Health:SetColorTexture(0.86, 0.27, 0.3, 1)
	f.Health:SetPoint("TOPLEFT", track, "TOPLEFT")
	f.Health:SetHeight(10)
	f.Time = W.Text(f, "heading", "text")
	f.Time:SetPoint("CENTER", f, "TOP", 0, -53)
	f.Count = W.Text(f, "body", "text")
	f.Count:SetPoint("RIGHT", f, "TOPRIGHT", -PAD, -53)

	local arena = CreateFrame("Frame", nil, f)
	arena:SetSize(Engine.WIDTH, Engine.HEIGHT)
	arena:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -TOP)
	if arena.SetClipsChildren then arena:SetClipsChildren(true) end
	local sky = arena:CreateTexture(nil, "BACKGROUND")
	sky:SetAllPoints(arena)
	sky:SetColorTexture(0.035, 0.04, 0.09, 1)
	-- A few far stars, always the same ones.
	for i = 1, 60 do
		local star = arena:CreateTexture(nil, "BORDER")
		local size = i % 7 == 0 and 2 or 1
		star:SetSize(size, size)
		star:SetColorTexture(0.7, 0.76, 1, 0.2 + (i % 5) * 0.09)
		star:SetPoint("TOPLEFT", arena, "TOPLEFT", (i * 197) % (Engine.WIDTH - 4) + 2, -((i * 113) % (Engine.HEIGHT - 4) + 2))
	end
	f.Field = CreateFrame("Frame", nil, arena)
	f.Field:SetAllPoints(arena)
	for i, look in ipairs({ "gem", "bat", "ghoul", "brute", "bolt", "moon" }) do
		sprites[look] = { used = 0, layer = i - 4 }
	end
	f.Ring = f.Field:CreateTexture(nil, "ARTWORK", nil, -4)
	f.Ring:SetTexture(media .. "ring")
	f.Ring:SetVertexColor(0.6, 0.8, 1)
	f.Ring:Hide()
	f.Player = f.Field:CreateTexture(nil, "ARTWORK", nil, 5)
	f.Player:SetTexture(media .. "star")
	f.Player:SetVertexColor(1, 0.85, 0.35)
	f.Player:SetSize(34, 34)

	local xpTrack = W.Tex(f, "ARTWORK", nil, "track")
	xpTrack:SetPoint("TOPLEFT", arena, "BOTTOMLEFT", 0, -5)
	xpTrack:SetSize(Engine.WIDTH, 5)
	f.XP = f:CreateTexture(nil, "OVERLAY")
	f.XP:SetColorTexture(0.35, 0.85, 1, 1)
	f.XP:SetPoint("TOPLEFT", xpTrack, "TOPLEFT")
	f.XP:SetHeight(5)
	local help = W.Text(f, "note", "textDim")
	help:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, 13)
	help:SetText(L["Arrows or your movement keys: move   |   1 2 3: pick   |   P: pause   |   Esc: save and close"])

	local p = CreateFrame("Frame", nil, arena)
	p:SetAllPoints(arena)
	p:SetFrameLevel(f.Field:GetFrameLevel() + 5)
	p:EnableMouse(true)
	W.Color(W.Fill(p, "panel"), "panel", 0.88)
	p.Title = W.Text(p, "display", "title")
	p.Title:SetJustifyH("CENTER")
	p.Text = W.Text(p, "body", "text")
	p.Text:SetJustifyH("CENTER")
	p.Text:SetPoint("TOP", p.Title, "BOTTOM", 0, -14)
	p.Go = W.Button(p, "", go, { primary = true, height = 32 })
	p.Go:SetPoint("TOP", p.Text, "BOTTOM", 0, -20)
	p.Choices = {}
	for i = 1, 3 do
		local b = W.Button(p, "", function() choose(i) end, { primary = true, height = 34 })
		b:SetPoint("TOP", p, "TOP", 0, -100 - (i - 1) * 84)
		b.Note = W.Text(b, "note", "text")
		b.Note:SetPoint("TOP", b, "BOTTOM", 0, -6)
		b.Note:SetJustifyH("CENTER")
		p.Choices[i] = b
	end
	f.Panel = p

	f:SetScript("OnKeyDown", onKeyDown)
	f:SetScript("OnKeyUp", onKeyUp)
	f:SetScript("OnUpdate", onUpdate)
	f:SetScript("OnShow", function()
		held = {}
		readKeys()
		refresh()
		ns.RegisterEvent("PLAYER_REGEN_DISABLED", onCombat)
	end)
	-- However it goes (Close, or the whole interface hidden): the run waits.
	f:SetScript("OnHide", function()
		held = {}
		run.paused = true
		ns.UnregisterEvent("PLAYER_REGEN_DISABLED", onCombat)
	end)
	return f
end

---------------------------------------------------------------------------
-- What Polestar calls
---------------------------------------------------------------------------

function Starswarm.IsOpen() return frame and frame:IsShown() or false end

function Starswarm.Open()
	if ns.Compat.InCombat() then return false end
	if Starswarm.IsOpen() then return true end
	if not db then readSaved() end
	if not managed() and ns.Arcade.Active() then ns.Arcade.PutAway() end
	if not run or run.over then newRun() end
	if not frame then frame = build() end
	local flying, left = ns.Maps.GetFlight()
	wasFlying = flying ~= nil or ns.Compat.IsOnTaxi()
	landingSeen = wasFlying and left ~= nil and left <= LANDING
	watchIn = 0.5
	frame:Show()
	return Starswarm.IsOpen()
end

-- saveAndPause: the run is the saved one, so closing is all there is to it. True when there is one to go on with.
function Starswarm.Close()
	if not Starswarm.IsOpen() then return false end
	frame:Hide()
	return not run.over
end

ns.Arcade.Register(ID, Starswarm)

SLASH_POLESTARSTARSWARM1 = COMMAND
SlashCmdList.POLESTARSTARSWARM = function()
	-- Through Polestar where it lists the game: it closes another game and guards the landing.
	if managed() then ns.Arcade.Open(ID); return end
	if not Starswarm.Open() then ns.Print(L["Starswarm opens after the fight."]) end
end
