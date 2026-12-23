-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- The window, its keys and the saved runs (account-wide, as Tetris').
--
-- Maps/Arcade.lua in Polestar opens the games it lists, puts them away before a landing and keeps one
-- open at a time. A Polestar that doesn't list "starswarm" ignores the Register below; then /starswarm
-- (once Polestar_Arcade is loaded) opens the game, and watch() here does those jobs.
local ADDON, game = ...
local ns = Polestar
local Engine, L = game.Starswarm, ns.L
local Classes, Spells, Dungeons = game.StarswarmClasses, game.StarswarmSpells, game.StarswarmDungeons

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
	drop = { "drop", 0, 11, { 1, 0.3, 0.36 } },
	flame = { "drop", 0, 15, { 1, 0.55, 0.15 } },
	shard = { "shard", 1, 18, { 0.85, 0.95, 1 } },
	strike = { "blade", 1 },
	shot = { "dot", 2 },
	blade = { "blade", 3, 34, { 0.95, 0.95, 1 } },
}
for id, mob in pairs(game.StarswarmMobs) do LOOKS[id] = { mob.look, -3, mob.size, mob.color } end
for id, boss in pairs(game.StarswarmBosses) do LOOKS[id] = { boss.look, -1, boss.size, boss.color } end
local WARNING = { 1, 0.35, 0.35 }
local GOLD, GREEN = { 1, 0.82, 0.4 }, { 0.5, 0.88, 0.54 }
local CARD, CARD_GAP = 178, 9 -- a pick's width, and the space between two

-- How the numbers of Engine.Stats read.
local WORDS = {
	damage = { L["Damage"], "%.0f" },
	tick = { L["Damage twice a second"], "%.0f" },
	every = { L["Every"], L["%.2f s"] },
	shots = { L["Shots"], "%d" },
	blades = { L["Blades"], "%d" },
	targets = { L["Enemies at once"], "%d" },
	burst = { L["Burst"], "%.0f" },
	reach = { L["Reach"], "%.0f" },
	radius = { L["Radius"], "%.0f" },
	width = { L["Width"], "%.0f" },
	finish = { L["Kills below"], L["%d%% health"] },
	freeze = { L["Freezes for"], L["%.1f s"] },
	slow = { L["Slows for"], L["%.1f s"] },
	lasts = { L["Lasts"], L["%.1f s"] },
	pull = { L["Gem reach"], "%d" },
	speed = { L["Speed"], "+%.0f%%" },
	rage = { L["In a crowd, up to"], L["+%.0f%% more"] },
	blink = { L["Safe after a hit"], L["+%d s"] },
	health = { L["Full health"], "%d" },
	leech = { L["Health a kill"], "%.2f" },
	shield = { L["Shield"], "%d" },
	back = { L["Back after"], L["%d s"] },
}

local MAGNET = { name = L["Magnet"], icon = media .. "gem", color = { 0.35, 0.85, 1 }, note = L["Gems fly to you from farther away"] }

-- What an upgrade of this class is: its name, icon and note.
local function about(classId, id)
	if id == "magnet" then return MAGNET end
	if id == "armor" or id == "swift" then return Engine.CLASSES[classId][id] end
	return Spells[id]
end

-- What the next rank changes, as { word, now, then }; the first rank: every stat, without a now.
local function changes(classId, id, rank)
	-- What everyone has a little of before the first pick: health and gem reach.
	local had = rank > 0 or id == "magnet" or id == "armor" and Engine.CLASSES[classId].armor.kind == "leech"
	local list, now = {}, had and Engine.Stats(classId, id, rank)
	for i, stat in ipairs(Engine.Stats(classId, id, rank + 1)) do
		local word, form = unpack(WORDS[stat[1]])
		local old, new = now and form:format(now[i][2]), form:format(stat[2])
		if old ~= new then list[#list + 1] = { word, old, new } end
	end
	return list
end

local function dungeonName(d) return d.endless and d.name or L["%s (dungeon level %d)"]:format(d.name, d.level) end

-- The tooltip of an upgrade: at a rank (0: not had yet, shown as its first), or how to learn it.
local function showStats(owner, classId, id, rank, locked)
	local W = ns.Widgets
	if locked then
		local d = Engine.DUNGEONS[Spells[id].unlock]
		W.Tip(owner, L["Unknown spell"], { L["Clear %s to learn it."]:format(dungeonName(d)), L["Boss: %s"]:format(Engine.ENEMIES[d.boss].name) })
		return
	end
	local what, most = about(classId, id), Engine.MaxRank(id)
	local lines = { what.note }
	for _, stat in ipairs(Engine.Stats(classId, id, math.max(1, rank))) do
		local word, form = unpack(WORDS[stat[1]])
		lines[#lines + 1] = { left = word, right = form:format(stat[2]) }
	end
	local mastery = what.mastery
	if mastery then
		lines[#lines + 1] = { L["Rank %d, %s: %s"]:format(most, mastery.name, mastery.note), GOLD[1], GOLD[2], GOLD[3], rank == most and 1 or 0.85 }
	end
	if rank > 0 and rank < most then
		lines[#lines + 1] = { L["Next rank:"], 0.5, 0.88, 0.54 }
		for _, c in ipairs(changes(classId, id, rank)) do lines[#lines + 1] = { ("%s %s > %s"):format(unpack(c)), 0.5, 0.88, 0.54 } end
	end
	W.Tip(owner, rank > 0 and L["%s, rank %d of %d"]:format(what.name, rank, most) or what.name, lines)
end

---------------------------------------------------------------------------
-- What is saved: each class's run, and the dungeons it has cleared
---------------------------------------------------------------------------

-- db.classes[id] = { cleared = { [dungeon id] = best seconds }, best = seconds in the endless one, new = a spell just learned }
-- db.runs[id] = the run that class is in the middle of; db.last: the class whose run was on screen
local function readSaved()
	if type(Polestar_StarswarmDB) ~= "table" then Polestar_StarswarmDB = {} end
	db = Polestar_StarswarmDB
	db.run = nil -- before there were dungeons
	if type(db.classes) ~= "table" then db.classes = {} end
	if type(db.runs) ~= "table" then db.runs = {} end
	for _, class in ipairs(Classes) do
		local c = db.classes[class.id]
		if type(c) ~= "table" then c = {}; db.classes[class.id] = c end
		if type(c.cleared) ~= "table" then c.cleared = {} end
		-- Before there were dungeons: past the third level, the giant bat was beaten.
		if (tonumber(c.level) or 0) > 3 then c.cleared.roost = c.cleared.roost or 0 end
		c.level = nil
		for id, seconds in pairs(c.cleared) do c.cleared[id] = tonumber(seconds) or 0 end
		c.best = tonumber(c.best) or 0
		local r = db.runs[class.id]
		if not Engine.Valid(r) or r.class ~= class.id or r.won then
			db.runs[class.id] = nil
		else
			r.paused, r.effects = true, {}
			if r.over then Engine.Retry(r) end
		end
	end
	run = Engine.CLASSES[db.last or ""] and db.runs[db.last] or nil
end

-- The saved variables are there once the client says this folder is loaded, after its files ran.
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
	if name ~= ADDON then return end
	self:UnregisterEvent("ADDON_LOADED")
	readSaved()
end)

-- May the class enter the i-th dungeon? The one before it is cleared (or it was played already).
local function isOpen(classId, i)
	local c = db.classes[classId]
	return i == 1 or c.cleared[Dungeons[i].id] ~= nil or c.cleared[Dungeons[i - 1].id] ~= nil or (Dungeons[i].endless and c.best > 0) or false
end

local function knows(classId, id)
	local unlock = Spells[id].unlock
	return not unlock or db.classes[classId].cleared[unlock] ~= nil
end

-- The dungeon a class plays next: the first it has not cleared, or the last.
local function upNext(classId)
	for i, d in ipairs(Dungeons) do
		if db.classes[classId].cleared[d.id] == nil and isOpen(classId, i) then return d end
	end
	return Dungeons[#Dungeons]
end

-- The run is over. A death in a dungeon is not the end of it: the run stays, and go() plays on.
local function finish()
	local c, dungeon = db.classes[run.class], Engine.DUNGEONS[run.dungeon]
	learned = nil
	if dungeon.endless then
		c.best = math.max(c.best, run.time)
	elseif run.won then
		local before = c.cleared[dungeon.id]
		if before == nil then
			for _, id in ipairs(Engine.CLASSES[run.class].spells) do
				if Spells[id].unlock == dungeon.id then learned = id end
			end
			c.new = learned
		end
		c.cleared[dungeon.id] = before and before > 0 and math.min(before, run.total) or run.total
	else
		return
	end
	db.runs[run.class] = nil
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local function clock(seconds)
	seconds = math.floor(seconds)
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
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
	if e.fire then draw("flame", e.x + 5, e.y - Engine.ENEMIES[e.kind].r - 4) end
	if e.markLeft > 0 then draw("drop", e.x, e.y - Engine.ENEMIES[e.kind].r - 6) end
end

local function drawBlade(x, y, angle) draw("blade", x, y):SetRotation(-angle) end

-- id: the spell whose colour it has; none for what a boss does.
local function drawSpell(look, x, y, size, id, alpha)
	local tex, c = draw(look, x, y), id and Spells[id].color or WARNING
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
		if fx.shape == "strike" then
			drawSpell("strike", fx.x, fx.y, fx.size, fx.spell, 1 - fx.age):SetRotation(fx.age * 1.5 - 0.75 - fx.angle)
		elseif fx.shape == "shatter" then
			for n = 1, 8 do
				local angle, far = n * math.pi / 4 + 0.3, fx.size * fx.age
				draw("shard", fx.x + math.cos(angle) * far, fx.y + math.sin(angle) * far)
			end
		elseif fx.shape == "fan" then
			drawSpell("fan", fx.x, fx.y, fx.size, fx.spell, 1 - fx.age):SetRotation(-fx.angle)
		else
			drawSpell("ring", fx.x, fx.y, fx.size * (0.4 + 0.6 * fx.age), fx.spell, 1 - fx.age)
		end
	end
	local boss = Engine.Boss(run)
	if boss and boss.mode == "aim" then
		local kind = Engine.ENEMIES[boss.kind]
		local move = kind.moves[boss.move]
		local near = 1 - boss.modeIn / move.aim
		if move.kind == "slam" then
			drawSpell("zone", boss.x, boss.y, move.size, nil, 0.45 + 0.5 * near)
			drawSpell("ring", boss.x, boss.y, move.size * near, nil, 0.5)
		elseif move.kind == "call" then
			drawSpell("ring", boss.x, boss.y, kind.r + 60 * (1 - near), nil, 0.6)
		end
	end
	for _, g in ipairs(run.gems) do draw("gem", g.x, g.y) end
	for _, e in ipairs(run.enemies) do drawEnemy(e) end
	for _, s in ipairs(run.shots) do
		local spell = Spells[s.spell]
		local c, tex = spell.color, draw("shot", s.x, s.y)
		local size = spell.extra == "pierce" and Engine.SizeOf(run, s.spell) * 2.2 or 14
		tex:SetSize(size, size)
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
	local kind = boss and Engine.ENEMIES[boss.kind]
	local aiming = boss and boss.mode == "aim" and kind.moves[boss.move].kind == "swoop"
	frame.Aim:SetShown(aiming or false)
	frame.AimEdge:SetShown(aiming or false)
	if boss then
		frame.Boss.Name:SetText(kind.name)
		bar(frame.Boss.Fill, BOSS_BAR, math.max(0, boss.hp / boss.full))
		if aiming then
			frame.Aim:SetThickness(kind.r * 2 - 6)
			for _, line in ipairs({ frame.Aim, frame.AimEdge }) do
				line:SetStartPoint("TOPLEFT", frame.Field, boss.x, -boss.y)
				line:SetEndPoint("TOPLEFT", frame.Field, boss.x + boss.dx * 700, -(boss.y + boss.dy * 700))
			end
		end
	else
		local dungeon, floor = Engine.DUNGEONS[run.dungeon], Engine.Floor(run)
		frame.Time:SetText(clock(dungeon.endless and run.time or math.max(0, math.ceil(floor.seconds - run.time))))
		frame.Count:SetText(dungeon.endless and L["%s   Kills %d"]:format(dungeon.name, run.kills)
			or L["Floor %d of %d   Kills %d"]:format(run.floor, #dungeon.floors, run.kills))
	end
	-- The floor's number for a moment as it begins.
	local banner = run.floor > 1 and not run.over and not run.cleared and not boss and run.time < 2.5
	frame.Banner:SetShown(banner)
	if banner then
		frame.Banner:SetText(L["Floor %d"]:format(run.floor))
		frame.Banner:SetAlpha(math.min(1, (2.5 - run.time) * 1.5))
	end
end

-- The upgrades the run has, along the bottom.
local function strip()
	local n = 0
	local function show(id)
		if (run.ranks[id] or 0) == 0 then return end
		n = n + 1
		local slot = frame.Strip[n]
		slot:Set(run.class, id, run.ranks[id])
		slot.Rank:SetText(run.ranks[id])
		-- Gold: mastered.
		if Spells[id] and run.ranks[id] == Engine.MaxRank(id) then
			slot.Rank:SetTextColor(unpack(GOLD))
		else
			slot.Rank:SetTextColor(1, 1, 1)
		end
		slot:Show()
	end
	for _, id in ipairs(Engine.CLASSES[run.class].spells) do show(id) end
	show("armor")
	show("swift")
	show("magnet")
	for i = n + 1, #frame.Strip do frame.Strip[i]:Hide() end
end

-- What the panel over the arena says when nothing is being picked: title, text, button.
local function message()
	local d = Engine.DUNGEONS[run.dungeon]
	local boss = d.boss and Engine.ENEMIES[d.boss].name
	if run.over and d.endless then
		return L["The swarm got you"], L["Survived %s with %d kills\nBest: %s"]:format(clock(run.time), run.kills, clock(db.classes[run.class].best)), L["Play again"]
	elseif run.won then
		local text = L["%s cleared in %s with %d kills"]:format(d.name, clock(run.total), run.kills)
		if learned then
			text = L["New spell: %s\n%s\nIt is in your first pick of the next dungeon."]:format(Spells[learned].name, Spells[learned].note)
		end
		return L["%s beaten!"]:format(boss), text, L["Play %s"]:format(upNext(run.class).name)
	elseif run.over then
		return L["The swarm got you"], L["You keep every upgrade. Floor %d begins again."]:format(run.floor), L["Fight on"]
	elseif run.cleared then
		return L["Floor %d cleared"]:format(run.floor - 1),
			(run.healed > 0 and L["You heal %d health.\n"]:format(run.healed) or "") .. L["Your progress is saved."], L["To floor %d of %d"]:format(run.floor, #d.floors)
	elseif run.total > 0 then
		return L["Paused"], L["Your run is saved. Move to go on."], L["Resume"]
	elseif d.endless then
		return d.name, L["Stay alive as long as you can."], L["Start"]
	end
	return d.name, L["Dungeon level %d\nSurvive %d floors, then beat the %s."]:format(d.level, #d.floors, boss), L["Start"]
end

-- A pick, written like the tooltip: what it is, its numbers, and in green what changes. Returns the height it needs.
local function fillCard(card, i, id)
	local W, what, rank = ns.Widgets, about(run.class, id), run.ranks[id]
	local used, y = 0, 60
	local function line(text, color, gap)
		used = used + 1
		local fs = card.Lines[used]
		if not fs then
			fs = W.Text(card, "small", "text")
			fs:SetWordWrap(true)
			fs:SetWidth(CARD - 20)
			fs:SetSpacing(3)
			card.Lines[used] = fs
		end
		fs:SetText(text)
		if color then
			W.Uncolor(fs)
			fs:SetTextColor(color[1], color[2], color[3], 1)
		else
			W.Color(fs, "text", 0.8)
		end
		y = y + (gap or 0)
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -y)
		fs:Show()
		y = y + fs:GetStringHeight() + 4
	end
	card.Pic:Set(run.class, id, rank)
	card.Key:SetText(i)
	card.Name:SetText(what.name)
	card.Rank:SetText(rank > 0 and L["Rank %d > %d"]:format(rank, rank + 1) or L["New"])
	line(what.note)
	local mastery = rank + 1 == Engine.MaxRank(id) and what.mastery
	if mastery then line(("%s: %s"):format(mastery.name, mastery.note), GOLD, 4) end
	for n, c in ipairs(changes(run.class, id, rank)) do
		line(c[2] and ("%s %s > %s"):format(unpack(c)) or ("%s %s"):format(c[1], c[3]), GREEN, n == 1 and 4 or 0)
	end
	if id == "armor" then line(L["Heals %d now"]:format(Engine.PickHeal(run.class)), GREEN) end
	for n = used + 1, #card.Lines do card.Lines[n]:Hide() end
	return y + 8
end

-- The panel: an upgrade to pick, the start, a pause or the end. None while playing.
local function panel()
	local W, p = ns.Widgets, frame.Panel
	local choosing = run.choices and not run.over and not run.paused
	p:SetShown(run.paused or run.over or choosing or false)
	local count, tallest = choosing and #run.choices or 0, 0
	for i, card in ipairs(p.Choices) do
		card:SetShown(i <= count)
		if i <= count then tallest = math.max(tallest, fillCard(card, i, run.choices[i])) end
	end
	for i = 1, count do
		local card = p.Choices[i]
		card:SetHeight(tallest)
		card:SetPoint("TOP", p, "TOP", (i - (count + 1) / 2) * (CARD + CARD_GAP), -70)
	end
	p.Go:SetShown(not choosing)
	p.Home:SetShown(not choosing)
	p.Text:SetShown(not choosing)
	p.Title:ClearAllPoints()
	p.Title:SetPoint("TOP", p, "TOP", 0, choosing and -14 or -100)
	local showSpell = run.over and learned
	p.Learned:SetShown(showSpell and true or false)
	if showSpell then p.Learned:SetTexture(Spells[learned].icon) end
	p.Slots:SetShown(choosing or false)
	if choosing then
		p.Title:SetText(L["Pick one"])
		p.Slots:SetText(L["Spells: %d of %d"]:format(Engine.Spells(run), Engine.MAX_SPELLS))
	else
		local title, text, button = message()
		p.Title:SetText(title)
		p.Text:SetText(text)
		W.SetButtonText(p.Go, button)
	end
end

-- The class screen: each class's dungeons, spells and its button.
local function home()
	local W = ns.Widgets
	for _, class in ipairs(Classes) do
		local card, c, saved = frame.Cards[class.id], db.classes[class.id], db.runs[class.id]
		for i, tile in ipairs(card.Dungeons) do tile:SetAlpha(isOpen(class.id, i) and 1 or 0.4) end
		for i, slot in ipairs(card.Spells) do slot:Set(class.id, class.spells[i], 0, not knows(class.id, class.spells[i])) end
		-- The dungeon that teaches the next "?".
		local text = L["Spells"]
		for _, d in ipairs(Dungeons) do
			local teaches
			for _, id in ipairs(class.spells) do teaches = teaches or Spells[id].unlock == d.id and not knows(class.id, id) end
			if teaches then
				text = L["Spells   (next: clear %s, level %d)"]:format(d.name, d.level)
				break
			end
		end
		card.Next:SetText(text)
		card.Best:SetText(c.best > 0 and L["Endless best: %s"]:format(clock(c.best)) or "")
		W.SetButtonText(card.Play, saved and L["Continue %s"]:format(Engine.DUNGEONS[saved.dungeon].name) or L["Play %s"]:format(upNext(class.id).name))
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

local function show(r)
	run = r
	db.last = r and r.class or nil
	refresh()
end

local function play(classId, dungeonId)
	local c = db.classes[classId]
	local r = Engine.New(classId, dungeonId, c.cleared, c.new)
	c.new = nil
	db.runs[classId] = r
	show(r)
end

-- A class's button: its run, or its next dungeon.
local function enter(classId)
	if db.runs[classId] then show(db.runs[classId]) else play(classId, upNext(classId).id) end
end

-- The panel's first button: start, resume, fight on or the next dungeon, whichever it shows.
local function go()
	if run.won then play(run.class, upNext(run.class).id); return end
	if run.over then
		if Engine.DUNGEONS[run.dungeon].endless then play(run.class, run.dungeon); return end
		Engine.Retry(run)
	end
	run.paused, run.cleared = false, nil
	refresh()
end

-- Back to the classes; a run that isn't over waits there.
local function leave()
	if run.over and not run.won and db.runs[run.class] then Engine.Retry(run) end
	show(nil)
end

local function pause()
	if run.over then return end
	run.paused, run.cleared = not run.paused, nil
	refresh()
end

local function choose(n)
	if not run then
		if Classes[n] then enter(Classes[n].id) end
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
		-- Only a pause: after the end, or a floor, the player is still pressing these.
		if run.paused and not run.cleared then go() end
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
	if run.over or run.choices or run.cleared then panel() end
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

-- An upgrade's icon with its stats under the mouse: slot:Set(class, id, rank, locked).
local function setSlot(slot, classId, id, rank, locked)
	slot.classId, slot.id, slot.rank, slot.locked = classId, id, rank, locked
	local what = about(classId, id)
	slot.Pic:SetTexture(locked and "Interface\\Icons\\INV_Misc_QuestionMark" or what.icon)
	slot.Pic:SetVertexColor(unpack(id == "magnet" and what.color or { 1, 1, 1 }))
	slot.Pic:SetAlpha(locked and 0.6 or 1)
end

local function makeSlot(parent, size)
	local slot = CreateFrame("Frame", nil, parent)
	slot:SetSize(size, size)
	slot:EnableMouse(true)
	slot.Pic = makeIcon(slot, size)
	slot.Pic:SetAllPoints(slot)
	slot.Set = setSlot
	slot:SetScript("OnEnter", function(self) showStats(self, self.classId, self.id, self.rank, self.locked) end)
	slot:SetScript("OnLeave", function(self) ns.Widgets.HideTooltip(self) end)
	return slot
end

local function showDungeon(tile, classId, i)
	local d, c, lines = Dungeons[i], db.classes[classId], {}
	local names, seen = {}, {}
	for _, floor in ipairs(d.floors) do
		for _, m in ipairs(floor.mobs) do
			if not seen[m.mob] then seen[m.mob], names[#names + 1] = true, Engine.ENEMIES[m.mob].name end
		end
	end
	if not isOpen(classId, i) then lines[1] = { L["Clear %s to open it."]:format(dungeonName(Dungeons[i - 1])), WARNING[1], 0.6, 0.55 } end
	if d.boss then
		lines[#lines + 1] = L["%d floors, then the %s"]:format(#d.floors, Engine.ENEMIES[d.boss].name)
	else
		lines[#lines + 1] = L["Stay alive as long as you can."]
	end
	lines[#lines + 1] = L["Mobs: %s"]:format(table.concat(names, ", "))
	for _, id in ipairs(Engine.CLASSES[classId].spells) do
		if Spells[id].unlock == d.id then
			lines[#lines + 1] = knows(classId, id) and L["Taught you %s"]:format(Spells[id].name) or { L["The boss teaches a new spell"], 0.5, 0.88, 0.54 }
		end
	end
	local best = d.endless and c.best or c.cleared[d.id] or 0
	if best > 0 then lines[#lines + 1] = L["Best: %s"]:format(clock(best)) end
	local saved = db.runs[classId]
	if saved and isOpen(classId, i) and saved.dungeon ~= d.id then
		lines[#lines + 1] = { L["Ends your run in %s"]:format(Engine.DUNGEONS[saved.dungeon].name), WARNING[1], 0.6, 0.55 }
	end
	ns.Widgets.Tip(tile, dungeonName(d), lines)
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
	star:SetSize(42, 42)
	star:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -12)
	local function label(role, color, y, text, left)
		local t = W.Text(card, role, color)
		t:SetPoint("TOPLEFT", card, "TOPLEFT", left or 16, -y)
		if text then t:SetText(text) end
		return t
	end
	label("title", "title", 14, class.name, 68)
	label("note", "textDim", 38, class.feel, 68)
	label("note", "textDim", 66, L["Dungeons"])
	card.Dungeons = {}
	for i, d in ipairs(Dungeons) do
		local tile = W.Button(card, d.endless and d.name or L["%d  %s"]:format(d.level, d.name), function()
			if not isOpen(class.id, i) then return end
			local saved = db.runs[class.id]
			if saved and saved.dungeon == d.id then enter(class.id) else play(class.id, d.id) end
		end, { height = 26, width = 118 })
		tile:SetPoint("TOPLEFT", card, "TOPLEFT", 16 + (i - 1) % 2 * 122, -84 - math.floor((i - 1) / 2) * 30)
		tile:SetScript("OnEnter", function(self) showDungeon(self, class.id, i) end)
		tile:SetScript("OnLeave", function(self) W.HideTooltip(self) end)
		card.Dungeons[i] = tile
	end
	card.Next = label("note", "textDim", 176)
	card.Spells = {}
	local step = math.min(41, 246 / #class.spells)
	for i = 1, #class.spells do
		local slot = makeSlot(card, math.min(34, step - 4))
		slot:SetPoint("TOPLEFT", card, "TOPLEFT", 16 + (i - 1) * step, -194)
		card.Spells[i] = slot
	end
	card.Always = {}
	for i, id in ipairs({ "armor", "swift" }) do
		local slot = makeSlot(card, 22)
		slot:SetPoint("TOPLEFT", card, "TOPLEFT", 16 + (i - 1) * 122, -238)
		slot:Set(class.id, id, 0)
		label("note", "text", 243, class[id].name, 44 + (i - 1) * 122)
		card.Always[i] = slot
	end
	card.Best = label("note", "textDim", 268)
	card.Play = W.Button(card, "", function() enter(class.id) end, { primary = true, height = 34, width = 240 })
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
	rules:SetText(L["You only move: your spells cast themselves. Hold up to %d, and take them to rank 5."]:format(Engine.MAX_SPELLS))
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
	f.Banner = W.Text(f.Field, "display", "title")
	f.Banner:SetPoint("TOP", f.Field, "TOP", 0, -36)
	f.Shield = f.Field:CreateTexture(nil, "ARTWORK", nil, 4)
	f.Shield:SetTexture(media .. "ring")
	f.Shield:SetVertexColor(0.6, 0.88, 1)
	f.Shield:SetSize(46, 46)
	f.Player = f.Field:CreateTexture(nil, "ARTWORK", nil, 5)
	f.Player:SetTexture(media .. "star")
	f.Player:SetSize(34, 34)

	f.XP = makeBar(g, Engine.WIDTH, 5, 0.35, 0.85, 1, "TOPLEFT", arena, "BOTTOMLEFT", 0, -4)
	f.Strip = {}
	local most = 0
	for _, class in ipairs(Classes) do most = math.max(most, #class.spells) end
	for i = 1, most + 3 do
		local pic = makeSlot(g, 30)
		pic:SetPoint("TOPLEFT", arena, "BOTTOMLEFT", (i - 1) * math.min(56, Engine.WIDTH / (most + 3)), -17)
		pic.Rank = W.Text(pic, "label", "text")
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
	p.Slots = W.Text(p, "note", "textDim")
	p.Slots:SetPoint("TOP", p, "TOP", 0, -46)
	p.Text = W.Text(p, "body", "text")
	p.Text:SetJustifyH("CENTER")
	p.Text:SetWordWrap(true)
	p.Text:SetWidth(Engine.WIDTH - 60)
	p.Text:SetSpacing(4)
	p.Text:SetPoint("TOP", p.Title, "BOTTOM", 0, -14)
	p.Go = W.Button(p, "", go, { primary = true, height = 32 })
	p.Go:SetPoint("TOP", p.Text, "BOTTOM", 0, -20)
	p.Home = W.Button(p, L["Classes and dungeons"], leave, { height = 26 })
	p.Home:SetPoint("TOP", p.Go, "BOTTOM", 0, -12)
	p.Choices = {}
	for i = 1, 3 do
		local b = CreateFrame("Button", nil, p)
		b:SetWidth(CARD)
		W.Color(W.Fill(b, "menuBg"), "menuBg")
		local function edge(lit)
			local cr, cg, cb = Theme.Color(lit and "accent" or "text")
			Theme.Border(b, cr, cg, cb, lit and 1 or 0.2)
		end
		edge(false)
		b:SetScript("OnEnter", function() edge(true) end)
		b:SetScript("OnLeave", function() edge(false) end)
		b:SetScript("OnHide", function() edge(false) end)
		b:SetScript("OnClick", function() ns.SafeCall(choose, i) end)
		b.Pic = makeSlot(b, 36)
		b.Pic:EnableMouse(false) -- the card says it all, and is the button
		b.Pic:SetPoint("TOPLEFT", b, "TOPLEFT", 10, -12)
		b.Name = W.Text(b, "label", "text")
		b.Name:SetPoint("TOPLEFT", b, "TOPLEFT", 54, -14)
		b.Name:SetWidth(CARD - 74)
		b.Rank = W.Text(b, "small", "textDim")
		b.Rank:SetPoint("TOPLEFT", b, "TOPLEFT", 54, -32)
		b.Key = W.Text(b, "label", "accent")
		b.Key:SetPoint("TOPRIGHT", b, "TOPRIGHT", -8, -14)
		b.Lines = {}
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
	if run and run.over then
		if db.runs[run.class] then Engine.Retry(run) else run, db.last = nil, nil end
	end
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
