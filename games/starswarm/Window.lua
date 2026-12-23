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
local Classes, Spells, Levels = game.StarswarmClasses, game.StarswarmSpells, game.StarswarmLevels

local ID, COMMAND = "starswarm", "/starswarm"
local PAD, TOP, STRIP = 16, 70, 58
local WIDTH, HEIGHT = Engine.WIDTH + 2 * PAD, Engine.HEIGHT + TOP + STRIP
local BAR, BOSS_BAR = 170, 340
local LANDING = 10 -- seconds of flight left: the game is put away, as Polestar does
local media = "Interface\\AddOns\\" .. ADDON .. "\\games\\starswarm\\Media\\"

local Starswarm = {}
local db, run, frame
local learned -- the spell the run that just ended unlocked, if it did
local sprites, held, keymap = {}, {}, {}
local watchIn, wasFlying, landingSeen = 0, false, false

-- Each sprite: its file, its layer, its size in pixels and its colour (nil: given as it is drawn).
local LOOKS = {
	zone = { "ring", -7 },
	ring = { "ring", -6 },
	fan = { "fan", -6 },
	gem = { "gem", -5, 12, { 0.35, 0.85, 1 } },
	bat = { "bat", -4, 30, { 0.72, 0.52, 1 } },
	ghoul = { "ghoul", -3, 32, { 0.45, 0.85, 0.5 } },
	brute = { "brute", -2, 48, { 0.95, 0.42, 0.35 } },
	giantbat = { "giantbat", -1, 150, { 0.72, 0.52, 1 } },
	drop = { "drop", 0, 11, { 1, 0.3, 0.36 } },
	shard = { "shard", 1, 18, { 0.85, 0.95, 1 } },
	shot = { "dot", 2, 14 },
	blade = { "blade", 3, 34, { 0.95, 0.95, 1 } },
}
local BOSS_NAMES = { giantbat = L["Giant bat"] }

local MAGNET = { name = L["Magnet"], icon = media .. "gem", color = { 0.35, 0.85, 1 }, note = L["Gems fly to you from farther away"] }

-- What an upgrade of this class is: its name, icon and note.
local function about(classId, id)
	if id == "magnet" then return MAGNET end
	if id == "armor" or id == "swift" then return Engine.CLASSES[classId][id] end
	return Spells[id]
end

---------------------------------------------------------------------------
-- What is saved: the run, and each class's climb
---------------------------------------------------------------------------

-- db.classes[id] = { level = the level it has reached (one past the last: endless), best = seconds in endless }
local function readSaved()
	if type(Polestar_StarswarmDB) ~= "table" then Polestar_StarswarmDB = {} end
	db = Polestar_StarswarmDB
	if type(db.classes) ~= "table" then db.classes = {} end
	for _, class in ipairs(Classes) do
		local c = db.classes[class.id]
		if type(c) ~= "table" then c = {}; db.classes[class.id] = c end
		c.level = math.max(1, math.min(#Levels + 1, math.floor(tonumber(c.level) or 1)))
		c.best = tonumber(c.best) or 0
	end
	if not Engine.Valid(db.run) or db.run.over then db.run = nil end
	run = db.run
	if run then run.paused, run.effects = true, {} end
end

-- The saved variables are there once the client says this folder is loaded, after its files ran.
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
	if name ~= ADDON then return end
	self:UnregisterEvent("ADDON_LOADED")
	readSaved()
end)

local function beaten(classId)
	local bosses = {}
	for level = 1, db.classes[classId].level - 1 do
		if Levels[level].boss then bosses[Levels[level].boss] = true end
	end
	return bosses
end

-- The level a class plays next: the one it has reached, or endless.
local function reached(classId)
	local level = db.classes[classId].level
	return Levels[level] and level or "endless"
end

-- The run is over: the climb it moves on, the spell it unlocked, the best it set.
local function finish()
	local c = db.classes[run.class]
	learned = nil
	if run.level == "endless" then
		c.best = math.max(c.best, run.time)
	elseif run.won and run.level == c.level then
		c.level = c.level + 1
		for _, id in ipairs(Engine.CLASSES[run.class].spells) do
			if Spells[id].boss and Spells[id].boss == Levels[run.level].boss then learned = id end
		end
	end
	db.run = nil
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local function clock(seconds)
	seconds = math.floor(seconds)
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

local function levelName(level)
	return level == "endless" and L["Endless"] or L["Level %d"]:format(level)
end

-- The next texture of a look, made as it is first needed and used again each frame.
local function draw(look, x, y)
	local pool = sprites[look]
	pool.used = pool.used + 1
	local tex = pool[pool.used]
	if not tex then
		local how = LOOKS[look]
		tex = frame.Field:CreateTexture(nil, "ARTWORK", nil, how[2])
		tex:SetTexture(media .. how[1])
		if how[3] then tex:SetSize(how[3], how[3]) end
		if how[4] then tex:SetVertexColor(unpack(how[4])) end
		pool[pool.used] = tex
	end
	tex:SetPoint("CENTER", frame.Field, "TOPLEFT", x, -y)
	tex:Show()
	return tex
end

-- Struck: halfway to white (all the way, a nova in a crowd would light up the whole window). Cold: bluish.
local MIX = { struck = { 1, 1, 1, 0.5 }, frozen = { 0.75, 0.93, 1, 0.75 }, slow = { 0.4, 0.65, 1, 0.45 } }

local function drawEnemy(e)
	local tex = draw(e.kind, e.x, e.y)
	local state = e.flash and "struck" or e.frozen > 0 and "frozen" or e.slow > 0 and "slow" or nil
	if tex.state ~= state then
		tex.state = state
		local c, m = LOOKS[e.kind][4], MIX[state]
		if m then
			tex:SetVertexColor(c[1] + (m[1] - c[1]) * m[4], c[2] + (m[2] - c[2]) * m[4], c[3] + (m[3] - c[3]) * m[4])
		else
			tex:SetVertexColor(c[1], c[2], c[3])
		end
	end
	if e.markLeft > 0 then draw("drop", e.x, e.y - Engine.ENEMIES[e.kind].r - 6) end
end

local function drawBlade(x, y, angle) draw("blade", x, y):SetRotation(-angle) end

local function drawSpell(look, x, y, size, id, alpha)
	local tex, c = draw(look, x, y), Spells[id].color
	tex:SetSize(size * 2, size * 2)
	tex:SetVertexColor(c[1], c[2], c[3], alpha)
	return tex
end

local function drawArena()
	for _, z in ipairs(run.zones) do
		local size = Engine.SizeOf(run, z.spell)
		drawSpell("zone", z.x, z.y, size, z.spell, math.min(1, z.left * 2) * 0.7)
		-- Shards that fall anywhere in it, elsewhere five times a second.
		local beat = math.floor(z.left * 5)
		for n = 1, 9 do
			local angle, far = (beat * 7 + n * 11) % 63 / 10, ((beat * 13 + n * 29) % 90 + 5) / 100
			local fall = z.left * 5 - beat
			draw("shard", z.x + math.cos(angle) * size * far, z.y + math.sin(angle) * size * far - fall * 14)
		end
	end
	for _, fx in ipairs(run.effects) do
		if fx.shape == "fan" then
			drawSpell("fan", fx.x, fx.y, fx.size, fx.spell, 1 - fx.age):SetRotation(-fx.angle)
		else
			drawSpell("ring", fx.x, fx.y, fx.size * (0.4 + 0.6 * fx.age), fx.spell, 1 - fx.age)
		end
	end
	for _, g in ipairs(run.gems) do draw("gem", g.x, g.y) end
	for _, e in ipairs(run.enemies) do drawEnemy(e) end
	for _, s in ipairs(run.shots) do
		local c = Spells[s.spell].color
		local tex = draw("shot", s.x, s.y)
		tex:SetVertexColor(c[1], c[2], c[3])
	end
	Engine.EachBlade(run, drawBlade)
end

local function render()
	for _, pool in pairs(sprites) do
		pool.before, pool.used = pool.used, 0
	end
	drawArena()
	for _, pool in pairs(sprites) do
		for i = pool.used + 1, pool.before do pool[i]:Hide() end
	end

	local player = frame.Player
	player:SetPoint("CENTER", frame.Field, "TOPLEFT", run.x, -run.y)
	-- Blinks while nothing can hurt it.
	player:SetAlpha(run.rest > 0 and not run.over and math.floor(run.rest * 12) % 2 == 0 and 0.35 or 1)
	frame.Shield:SetShown(run.shield > 0)
	if run.shield > 0 then
		frame.Shield:SetPoint("CENTER", frame.Field, "TOPLEFT", run.x, -run.y)
		frame.Shield:SetAlpha(0.35 + 0.65 * run.shield / Engine.MaxShield(run))
	end

	local function bar(tex, width, share)
		tex:SetWidth(math.max(1, width * share))
		tex:SetShown(share > 0)
	end
	bar(frame.Health, BAR, run.hp / Engine.MaxHP(run))
	bar(frame.ShieldBar, BAR, run.shield > 0 and run.shield / Engine.MaxShield(run) or 0)
	bar(frame.XP, Engine.WIDTH, math.min(1, run.xp / Engine.XPNeeded(run.rank)))
	local boss = Engine.Boss(run)
	frame.Boss:SetShown(boss ~= nil)
	frame.Time:SetShown(not boss)
	frame.Count:SetShown(not boss)
	local aiming = boss and boss.mode == "aim"
	frame.Aim:SetShown(aiming or false)
	frame.AimEdge:SetShown(aiming or false)
	if boss then
		frame.Boss.Name:SetText(BOSS_NAMES[boss.kind])
		bar(frame.Boss.Fill, BOSS_BAR, math.max(0, boss.hp / boss.full))
		if aiming then
			for _, line in ipairs({ frame.Aim, frame.AimEdge }) do
				line:SetStartPoint("TOPLEFT", frame.Field, boss.x, -boss.y)
				line:SetEndPoint("TOPLEFT", frame.Field, boss.x + boss.dx * 700, -(boss.y + boss.dy * 700))
			end
		end
	else
		local left = Levels[run.level].length - run.time
		frame.Time:SetText(clock(run.level == "endless" and run.time or math.max(0, math.ceil(left))))
		frame.Count:SetText(L["%s   Kills %d"]:format(levelName(run.level), run.kills))
	end
end

-- The upgrades the run has, along the bottom.
local function strip()
	local n = 0
	local function show(id)
		if (run.ranks[id] or 0) == 0 then return end
		n = n + 1
		local slot, what = frame.Strip[n], about(run.class, id)
		slot:SetTexture(what.icon)
		slot:SetVertexColor(unpack(what.color and id == "magnet" and what.color or { 1, 1, 1 }))
		slot.Rank:SetText(run.ranks[id])
		slot:Show()
		slot.Rank:Show()
	end
	for _, id in ipairs(Engine.CLASSES[run.class].spells) do show(id) end
	show("armor")
	show("swift")
	show("magnet")
	for i = n + 1, #frame.Strip do
		frame.Strip[i]:Hide()
		frame.Strip[i].Rank:Hide()
	end
end

-- What the panel over the arena says when nothing is being picked: title, text, button.
local function message()
	local level = Levels[run.level]
	if run.over and run.level == "endless" then
		return L["The swarm got you"], L["Survived %s with %d kills\nBest: %s"]:format(clock(run.time), run.kills, clock(db.classes[run.class].best)), L["Play again"]
	elseif run.won then
		local title = level.boss and L["%s beaten!"]:format(BOSS_NAMES[level.boss]) or L["%s beaten!"]:format(levelName(run.level))
		local onward = Levels[run.level + 1] and run.level + 1 or "endless"
		local text = L["%d kills"]:format(run.kills)
		if learned then
			text = L["New spell: %s\n%s\nIt can turn up in your picks from now on."]:format(Spells[learned].name, Spells[learned].note)
		end
		return title, text, L["Play %s"]:format(levelName(onward))
	elseif run.over then
		return L["The swarm got you"], L["You keep your levels and spells."], L["Try again"]
	elseif run.time > 0 then
		return L["Paused"], L["Your run is saved. Move to go on."], L["Resume"]
	elseif run.level == "endless" then
		return L["Endless"], L["Stay alive as long as you can."], L["Start"]
	end
	return levelName(run.level), (level.boss and L["Survive %s, then beat the %s."] or L["Survive %s."]):format(clock(level.length), level.boss and BOSS_NAMES[level.boss]:lower()), L["Start"]
end

-- The panel: an upgrade to pick, the start, a pause or the end. None while playing.
local function panel()
	local W, p = ns.Widgets, frame.Panel
	local choosing = run.choices and not run.over and not run.paused
	p:SetShown(run.paused or run.over or choosing or false)
	for i, button in ipairs(p.Choices) do
		local id = choosing and run.choices[i]
		button:SetShown(id and true or false)
		if id then
			local what, rank = about(run.class, id), run.ranks[id]
			W.SetButtonText(button, rank > 0 and L["%d   %s, rank %d"]:format(i, what.name, rank + 1) or ("%d   %s"):format(i, what.name))
			button.Pic:SetTexture(what.icon)
			button.Pic:SetVertexColor(unpack(id == "magnet" and what.color or { 1, 1, 1 }))
			button.Note:SetText(rank > 0 and Spells[id] and L["Stronger, wider and more often"] or what.note)
		end
	end
	p.Go:SetShown(not choosing)
	p.Home:SetShown(not choosing)
	p.Text:SetShown(not choosing)
	p.Title:ClearAllPoints()
	p.Title:SetPoint("TOP", p, "TOP", 0, choosing and -36 or -100)
	local showSpell = run.over and learned
	p.Learned:SetShown(showSpell and true or false)
	if showSpell then p.Learned:SetTexture(Spells[learned].icon) end
	if choosing then
		p.Title:SetText(L["Pick one"])
	else
		local title, text, button = message()
		p.Title:SetText(title)
		p.Text:SetText(text)
		W.SetButtonText(p.Go, button)
	end
end

-- The class screen: each class's levels, spells and its button.
local function home()
	local W = ns.Widgets
	for _, class in ipairs(Classes) do
		local card, c, bosses = frame.Cards[class.id], db.classes[class.id], beaten(class.id)
		for i, dot in ipairs(card.Dots) do
			local open = i <= c.level
			dot.psOpen = open
			dot:SetAlpha(open and 1 or 0.35)
		end
		for i, pic in ipairs(card.Spells) do
			local boss = Spells[class.spells[i]].boss
			local known = not boss or bosses[boss]
			pic:SetTexture(known and Spells[class.spells[i]].icon or "Interface\\Icons\\INV_Misc_QuestionMark")
			pic:SetAlpha(known and 1 or 0.4)
		end
		card.Best:SetText(c.best > 0 and L["Endless best: %s"]:format(clock(c.best)) or "")
		W.SetButtonText(card.Play, L["Play %s"]:format(levelName(reached(class.id))))
	end
end

local function refresh()
	frame.Game:SetShown(run ~= nil)
	frame.Home:SetShown(run == nil)
	if not run then home(); return end
	frame.Player:SetVertexColor(unpack(Engine.CLASSES[run.class].color))
	render()
	strip()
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

local function play(classId, level)
	run = Engine.New(classId, level, beaten(classId))
	db.run = run
	refresh()
end

-- The panel's first button: start, resume, try again or the next level, whichever it shows.
local function go()
	if run.over then
		local level = run.level
		if run.won then level = Levels[level + 1] and level + 1 or "endless" end
		play(run.class, level)
		return
	end
	run.paused = false
	refresh()
end

-- Back to the classes; the run ends here.
local function leave()
	run, db.run = nil, nil
	refresh()
end

local function pause()
	if run.over then return end
	run.paused = not run.paused
	refresh()
end

local function choose(n)
	if not run then
		if Classes[n] then play(Classes[n].id, reached(Classes[n].id)) end
	elseif not run.paused and not run.over and Engine.Choose(run, n) then
		refresh()
	end
end

local function onKeyDown(_, key)
	if key == "ESCAPE" then
		Starswarm.Close()
	elseif PICKS[key] then
		choose(PICKS[key])
	elseif not run then
		return
	elseif key == "P" then
		pause()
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
	if not run or not Engine.Tick(run, dt, direction()) then return end
	render()
	if run.over then finish() end
	if run.over or run.choices then panel() end
end

local function onCombat()
	if Starswarm.Close() then
		ns.Print(L["Starswarm is saved and paused for the fight: type %s to continue."]:format(managed() and ns.Arcade.ResumeCommand(ID) or COMMAND))
	end
end

-- A bar: its track, and the fill to give a width.
local function makeBar(parent, width, height, r, g, b, ...)
	local track = ns.Widgets.Tex(parent, "ARTWORK", nil, "track")
	track:SetPoint(...)
	track:SetSize(width, height)
	local fill = parent:CreateTexture(nil, "OVERLAY")
	fill:SetColorTexture(r, g, b, 1)
	fill:SetPoint("TOPLEFT", track, "TOPLEFT")
	fill:SetHeight(height)
	return fill, track
end

-- The client's icons carry a border of their own: cut off.
local function makeIcon(parent, size)
	local pic = parent:CreateTexture(nil, "ARTWORK")
	pic:SetSize(size, size)
	pic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	return pic
end

local function buildCard(parent, class, x)
	local W = ns.Widgets
	local r, g, b = unpack(class.color)
	local card = CreateFrame("Frame", nil, parent)
	card:SetSize(272, 340)
	card:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -92)
	W.Color(W.Fill(card, "panelAlt"), "panelAlt", 0.9)
	local star = card:CreateTexture(nil, "ARTWORK")
	star:SetTexture(media .. "star")
	star:SetVertexColor(r, g, b)
	star:SetSize(48, 48)
	star:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -16)
	local function label(role, color, y, text, left)
		local t = W.Text(card, role, color)
		t:SetPoint("TOPLEFT", card, "TOPLEFT", left or 16, -y)
		if text then t:SetText(text) end
		return t
	end
	label("title", "title", 20, class.name, 76)
	label("note", "textDim", 44, class.feel, 76)
	label("note", "textDim", 86, L["Levels"])
	card.Dots = {}
	for i = 1, #Levels + 1 do
		local level = Levels[i] and i or "endless"
		local text = i > #Levels and L["Endless"] or Levels[i].boss and L["%d Boss"]:format(i) or tostring(i)
		local dot = W.Button(card, text, function(self)
			if self.psOpen then play(class.id, level) end
		end, { height = 26, width = i > #Levels and 76 or Levels[i].boss and 66 or 42 })
		if i == 1 then
			dot:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -104)
		else
			dot:SetPoint("LEFT", card.Dots[i - 1], "RIGHT", 4, 0)
		end
		card.Dots[i] = dot
	end
	label("note", "textDim", 148, L["Spells"])
	card.Spells = {}
	for i = 1, #class.spells do
		local pic = makeIcon(card, 36)
		pic:SetPoint("TOPLEFT", card, "TOPLEFT", 16 + (i - 1) * 42, -166)
		card.Spells[i] = pic
	end
	label("note", "text", 218, L["%d health, %s, %s"]:format(class.health, class.armor.name, class.swift.name))
	card.Best = label("note", "textDim", 240)
	card.Play = W.Button(card, "", function() play(class.id, reached(class.id)) end, { primary = true, height = 34, width = 240 })
	card.Play:SetPoint("BOTTOM", card, "BOTTOM", 0, 16)
	return card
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

	-- The class screen.
	f.Home = CreateFrame("Frame", nil, f)
	f.Home:SetAllPoints(f)
	local heading = W.Text(f.Home, "display", "title")
	heading:SetPoint("TOP", f.Home, "TOP", 0, -50)
	heading:SetText(L["Choose your class"])
	f.Cards = {}
	for i, class in ipairs(Classes) do
		f.Cards[class.id] = buildCard(f.Home, class, PAD + (i - 1) * 288)
	end
	local rules = W.Text(f.Home, "note", "text")
	rules:SetPoint("BOTTOM", f.Home, "BOTTOM", 0, 40)
	rules:SetText(L["You only move: your spells cast themselves. Pick up gems to grow stronger."])
	local help = W.Text(f.Home, "note", "textDim")
	help:SetPoint("BOTTOM", f.Home, "BOTTOM", 0, 18)
	help:SetText(L["Arrows or your movement keys: move   |   1 2 3: pick   |   P: pause   |   Esc: save and close"])

	-- The game.
	local g = CreateFrame("Frame", nil, f)
	g:SetAllPoints(f)
	f.Game = g
	f.Health = makeBar(g, BAR, 10, 0.86, 0.27, 0.3, "TOPLEFT", g, "TOPLEFT", PAD, -46)
	f.ShieldBar = g:CreateTexture(nil, "OVERLAY")
	f.ShieldBar:SetColorTexture(0.5, 0.82, 1, 1)
	f.ShieldBar:SetPoint("TOPLEFT", g, "TOPLEFT", PAD, -58)
	f.ShieldBar:SetHeight(4)
	f.Time = W.Text(g, "heading", "text")
	f.Time:SetPoint("CENTER", g, "TOP", 0, -53)
	f.Count = W.Text(g, "body", "text")
	f.Count:SetPoint("RIGHT", g, "TOPRIGHT", -PAD, -53)
	f.Boss = CreateFrame("Frame", nil, g)
	f.Boss:SetSize(BOSS_BAR, 26)
	f.Boss:SetPoint("TOPRIGHT", g, "TOPRIGHT", -PAD, -38)
	f.Boss.Fill = makeBar(f.Boss, BOSS_BAR, 8, 0.72, 0.52, 1, "BOTTOMLEFT", f.Boss, "BOTTOMLEFT", 0, 0)
	f.Boss.Name = W.Text(f.Boss, "note", "text")
	f.Boss.Name:SetPoint("BOTTOM", f.Boss, "BOTTOM", 0, 11)

	local arena = CreateFrame("Frame", nil, g)
	arena:SetSize(Engine.WIDTH, Engine.HEIGHT)
	arena:SetPoint("TOPLEFT", g, "TOPLEFT", PAD, -TOP)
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
	for look in pairs(LOOKS) do sprites[look] = { used = 0 } end
	-- Where a boss is about to swoop.
	f.Aim = f.Field:CreateLine(nil, "BACKGROUND")
	f.Aim:SetThickness(70)
	f.Aim:SetColorTexture(1, 0.3, 0.3, 0.2)
	f.AimEdge = f.Field:CreateLine(nil, "BORDER")
	f.AimEdge:SetThickness(2)
	f.AimEdge:SetColorTexture(1, 0.42, 0.42, 0.85)
	f.Shield = f.Field:CreateTexture(nil, "ARTWORK", nil, 4)
	f.Shield:SetTexture(media .. "ring")
	f.Shield:SetVertexColor(0.6, 0.88, 1)
	f.Shield:SetSize(46, 46)
	f.Player = f.Field:CreateTexture(nil, "ARTWORK", nil, 5)
	f.Player:SetTexture(media .. "star")
	f.Player:SetSize(34, 34)

	f.XP = makeBar(g, Engine.WIDTH, 5, 0.35, 0.85, 1, "TOPLEFT", arena, "BOTTOMLEFT", 0, -4)
	f.Strip = {}
	for i = 1, #Classes[1].spells + 3 do
		local pic = makeIcon(g, 30)
		pic:SetPoint("TOPLEFT", arena, "BOTTOMLEFT", (i - 1) * 56, -17)
		pic.Rank = W.Text(g, "label", "text")
		pic.Rank:SetPoint("LEFT", pic, "RIGHT", 5, 0)
		f.Strip[i] = pic
	end

	local p = CreateFrame("Frame", nil, arena)
	p:SetAllPoints(arena)
	p:SetFrameLevel(f.Field:GetFrameLevel() + 5)
	p:EnableMouse(true)
	W.Color(W.Fill(p, "panel"), "panel", 0.88)
	p.Learned = makeIcon(p, 44)
	p.Learned:SetPoint("TOP", p, "TOP", 0, -44)
	p.Title = W.Text(p, "display", "title")
	p.Title:SetJustifyH("CENTER")
	p.Text = W.Text(p, "body", "text")
	p.Text:SetJustifyH("CENTER")
	p.Text:SetPoint("TOP", p.Title, "BOTTOM", 0, -14)
	p.Go = W.Button(p, "", go, { primary = true, height = 32 })
	p.Go:SetPoint("TOP", p.Text, "BOTTOM", 0, -20)
	p.Home = W.Button(p, L["Classes and levels"], leave, { height = 26 })
	p.Home:SetPoint("TOP", p.Go, "BOTTOM", 0, -12)
	p.Choices = {}
	for i = 1, 3 do
		local b = W.Button(p, "", function() choose(i) end, { primary = true, height = 34, width = 250 })
		b:SetPoint("TOP", p, "TOP", 0, -92 - (i - 1) * 86)
		b.Pic = makeIcon(b, 34)
		b.Pic:SetPoint("RIGHT", b, "LEFT", -8, 0)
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
		if run then run.paused = true end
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
	if run and run.over then run = nil end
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
	return run ~= nil and not run.over
end

ns.Arcade.Register(ID, Starswarm)

SLASH_POLESTARSTARSWARM1 = COMMAND
SlashCmdList.POLESTARSTARSWARM = function()
	-- Through Polestar where it lists the game: it closes another game and guards the landing.
	if managed() then ns.Arcade.Open(ID); return end
	if not Starswarm.Open() then ns.Print(L["Starswarm opens after the fight."]) end
end
