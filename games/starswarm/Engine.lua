-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- The rules, with nothing of the client in them (tools/test_starswarm.lua plays them outside WoW).
-- One arena, positions in pixels from its top left, y downward. The player only moves; the spells of
-- Classes.lua cast themselves. A run is a table of plain numbers, strings and lists, so it saves as it is.
local _, game = ...
local Spells, Levels = game.StarswarmSpells, game.StarswarmLevels
local Engine = {}
game.Starswarm = Engine

local sqrt, min, max, floor, random = math.sqrt, math.min, math.max, math.floor, math.random
local cos, sin, pi, atan2 = math.cos, math.sin, math.pi, math.atan2

Engine.WIDTH, Engine.HEIGHT = 560, 380
Engine.PLAYER_R = 11
local W, H, PLAYER_R = Engine.WIDTH, Engine.HEIGHT, Engine.PLAYER_R
local MAX_STEP = 0.05     -- a slow frame slows the game instead of skipping through walls
local MAX_ENEMIES = 90    -- what the window draws and the client moves without a hitch
local MAX_GEMS = 80
local SPAWN_CLEAR = 150   -- no enemy appears nearer than this
local SPEED = 150
local TICK = 0.5          -- seconds between the hurts of a zone or a mark
local SHOT_R, BLADE_R = 5, 10
local HURT_REST = 0.5     -- seconds without damage after a hit
local PICK_REST = 0.8     -- and after an upgrade is picked
local BLINK = 1           -- what the Mage's swift option adds to the first
local SHIELD_BACK = 8     -- seconds without a hit until a shield is whole again
local RAGE_REACH = 110
local BOSS_EDGE = 26      -- how near a wall a swoop ends, so the boss stays in sight
local BOSS_SPAWN = 1.3    -- seconds between enemies while a boss is there

local ENEMIES = {
	bat = { r = 9, hp = 1, speed = 88, damage = 8, xp = 1 },
	ghoul = { r = 12, hp = 3, speed = 58, damage = 12, xp = 2 },
	brute = { r = 19, hp = 16, speed = 40, damage = 22, xp = 8 },
	-- Chases, stops to take aim (the window draws the line), then swoops along it to the wall.
	giantbat = { r = 38, hp = 135, speed = 46, damage = 20, xp = 0, boss = true, chase = 2.2, aim = 0.9, swoop = 470 },
}
Engine.ENEMIES = ENEMIES

local CLASSES = {}
for _, class in ipairs(game.StarswarmClasses) do CLASSES[class.id] = class end
Engine.CLASSES = CLASSES

local MAX_RANK = { armor = 4, swift = 3, magnet = 3 } -- a spell: 5
function Engine.MaxRank(id) return MAX_RANK[id] or 5 end

function Engine.XPNeeded(level) return 4 + level * 3 end

function Engine.MaxHP(run)
	local class = CLASSES[run.class]
	return class.health + (class.armor.kind == "leech" and 25 * run.ranks.armor or 0)
end

function Engine.MaxShield(run)
	if CLASSES[run.class].armor.kind ~= "shield" or run.ranks.armor == 0 then return 0 end
	return 10 + 10 * run.ranks.armor
end

-- A spell's numbers at the rank the run has it.
local function damageOf(run, id) return Spells[id].damage * (1 + 0.4 * (run.ranks[id] - 1)) end
local function everyOf(run, id) return Spells[id].every * 0.93 ^ (run.ranks[id] - 1) end
local function countOf(run, id) return floor((Spells[id].count or 1) + (Spells[id].more or 0) * (run.ranks[id] - 1)) end
function Engine.SizeOf(run, id) return Spells[id].size * (1 + 0.07 * (run.ranks[id] - 1)) end
local sizeOf = Engine.SizeOf

-- beaten: the bosses this class has beaten, by kind; their spells are among the picks.
function Engine.New(classId, level, beaten)
	local class = CLASSES[classId]
	local run = {
		class = classId, level = level, time = 0, kills = 0, rank = 1, xp = 0,
		hp = class.health, shield = 0, shieldIn = 0, x = W / 2, y = H / 2,
		ranks = { armor = 0, swift = 0, magnet = 0 }, castIn = {},
		enemies = {}, shots = {}, zones = {}, gems = {}, effects = {},
		spawnIn = 0.5, rest = 0, spin = 0, spinLeft = 0,
		paused = true, over = false, won = false, bossCame = false,
	}
	for _, id in ipairs(class.spells) do
		local boss = Spells[id].boss
		if not boss or beaten[boss] then
			run.ranks[id] = 0
			run.castIn[id] = 0.4
		end
	end
	run.ranks[class.starter] = 1
	return run
end

local function number(v) return type(v) == "number" and v == v and v > -1e9 and v < 1e9 end

local function numbers(t, ...)
	if type(t) ~= "table" then return false end
	for i = 1, select("#", ...) do
		if not number(t[select(i, ...)]) then return false end
	end
	return true
end

local function each(list, test)
	if type(list) ~= "table" then return false end
	for _, thing in ipairs(list) do
		if not test(thing) then return false end
	end
	return true
end

-- Is this a run this version can go on with? (A saved file may be edited, cut short or another version's.)
function Engine.Valid(run)
	if not numbers(run, "time", "kills", "rank", "xp", "hp", "shield", "shieldIn", "x", "y", "spawnIn", "rest", "spin", "spinLeft") then return false end
	local class = CLASSES[run.class]
	if not class or not Levels[run.level] or type(run.ranks) ~= "table" or type(run.castIn) ~= "table" then return false end
	local own = {}
	for _, id in ipairs(class.spells) do own[id] = true end
	for id, rank in pairs(run.ranks) do
		if not (own[id] or MAX_RANK[id]) then return false end
		if not number(rank) or rank < 0 or rank > Engine.MaxRank(id) or rank ~= floor(rank) then return false end
		if own[id] and not number(run.castIn[id]) then return false end
	end
	if not (run.ranks.armor and run.ranks.swift and run.ranks.magnet and run.ranks[class.starter]) then return false end
	local function known(id) return own[id] and run.ranks[id] ~= nil end
	return each(run.enemies, function(e)
		if not numbers(e, "x", "y", "hp", "full", "slow", "frozen", "bladeRest", "markLeft", "markIn") or not ENEMIES[e.kind] then return false end
		if e.mark ~= nil and not known(e.mark) then return false end
		return not ENEMIES[e.kind].boss or numbers(e, "modeIn", "dx", "dy") and type(e.mode) == "string"
	end) and each(run.shots, function(s) return numbers(s, "x", "y", "dx", "dy", "left") and known(s.spell) end)
		and each(run.zones, function(z) return numbers(z, "x", "y", "left", "tickIn") and known(z.spell) end)
		and each(run.gems, function(g) return numbers(g, "x", "y", "xp") end)
		and (run.choices == nil or each(run.choices, function(id) return run.ranks[id] ~= nil end) and run.choices[1] ~= nil)
end

-- The boss on the field, or nil.
function Engine.Boss(run)
	for _, e in ipairs(run.enemies) do
		if ENEMIES[e.kind].boss then return e end
	end
end

-- The order within these lists means nothing: the last one fills the gap.
local function drop(list, i)
	list[i] = list[#list]
	list[#list] = nil
end

-- Something for the window to show for a moment; the rules never read it.
local function effect(run, shape, x, y, size, spell, angle)
	run.effects[#run.effects + 1] = { shape = shape, x = x, y = y, size = size, spell = spell, angle = angle, age = 0 }
end

---------------------------------------------------------------------------
-- The swarm
---------------------------------------------------------------------------

local function add(run, kind, x, y)
	local level = Levels[run.level]
	local hp = ENEMIES[kind].hp
	if not ENEMIES[kind].boss then hp = hp * level.tough * (1 + run.time / level.ramp) end
	local e = { kind = kind, x = x, y = y, hp = hp, full = hp, slow = 0, frozen = 0, bladeRest = 0, markLeft = 0, markIn = 0 }
	if ENEMIES[kind].boss then e.mode, e.modeIn, e.dx, e.dy = "chase", ENEMIES[kind].chase, 0, 0 end
	run.enemies[#run.enemies + 1] = e
end

local function pickKind(run)
	local swarm, total = Levels[run.level].swarm, 0
	for _, s in ipairs(swarm) do
		if run.time >= s[2] then total = total + s[3] end
	end
	local roll = random() * total
	for _, s in ipairs(swarm) do
		if run.time >= s[2] then
			roll = roll - s[3]
			if roll <= 0 then return s[1] end
		end
	end
	return swarm[1][1]
end

local function near(run, x, y, reach) return (x - run.x) ^ 2 + (y - run.y) ^ 2 < reach * reach end

local function spawn(run, dt)
	local level = Levels[run.level]
	run.spawnIn = run.spawnIn - dt
	if run.spawnIn > 0 then return end
	run.spawnIn = level.from + (level.to - level.from) * min(1, run.time / level.length)
	if run.bossCame then run.spawnIn = BOSS_SPAWN end
	if #run.enemies >= MAX_ENEMIES then return end
	local x, y
	if random() < W / (W + H) then
		x, y = random() * W, random(2) == 1 and 0 or H
	else
		x, y = random(2) == 1 and 0 or W, random() * H
	end
	if near(run, x, y, SPAWN_CLEAR) then
		x, y = W - x, H - y
		-- The player stands in the middle of a side: the corner farthest off is always clear.
		if near(run, x, y, SPAWN_CLEAR) then x, y = run.x < W / 2 and W or 0, run.y < H / 2 and H or 0 end
	end
	add(run, pickKind(run), x, y)
end

local function moveBoss(run, e, dt)
	local kind = ENEMIES[e.kind]
	e.modeIn = e.modeIn - dt
	local dx, dy = run.x - e.x, run.y - e.y
	local far = max(1, sqrt(dx * dx + dy * dy))
	if e.mode == "chase" then
		-- Too big to freeze: cold only slows it, and less than the others.
		local pace = (e.frozen > 0 or e.slow > 0) and 0.75 or 1
		if far > 20 then
			e.x, e.y = e.x + dx / far * kind.speed * pace * dt, e.y + dy / far * kind.speed * pace * dt
		end
		if e.modeIn <= 0 then e.mode, e.modeIn, e.dx, e.dy = "aim", kind.aim, dx / far, dy / far end
	elseif e.mode == "aim" then
		if e.modeIn <= 0 then e.mode, e.modeIn = "swoop", 1.5 end
	else
		local x, y = e.x + e.dx * kind.swoop * dt, e.y + e.dy * kind.swoop * dt
		e.x, e.y = max(BOSS_EDGE, min(W - BOSS_EDGE, x)), max(BOSS_EDGE, min(H - BOSS_EDGE, y))
		if e.modeIn <= 0 or x ~= e.x or y ~= e.y then e.mode, e.modeIn = "chase", kind.chase end
	end
end

local function moveEnemies(run, dt)
	local list = run.enemies
	for _, e in ipairs(list) do
		if ENEMIES[e.kind].boss then
			moveBoss(run, e, dt)
		elseif e.frozen == 0 then
			local dx, dy = run.x - e.x, run.y - e.y
			local far = sqrt(dx * dx + dy * dy)
			if far > 1 then
				local step = ENEMIES[e.kind].speed * (e.slow > 0 and 0.55 or 1) * dt / far
				e.x, e.y = e.x + dx * step, e.y + dy * step
			end
		end
		e.frozen, e.slow, e.bladeRest = max(0, e.frozen - dt), max(0, e.slow - dt), max(0, e.bladeRest - dt)
		if e.flash then
			e.flash = e.flash - dt
			if e.flash <= 0 then e.flash = nil end
		end
	end
	-- Kept apart, so a swarm surrounds the player instead of stacking into one. A boss goes where it likes.
	for i = 1, #list - 1 do
		local a = list[i]
		local ar = ENEMIES[a.kind].r
		for j = i + 1, #list do
			local b = list[j]
			local reach = (ar + ENEMIES[b.kind].r) * 0.85
			local dx, dy = b.x - a.x, b.y - a.y
			if dx < reach and dx > -reach and dy < reach and dy > -reach
				and not (ENEMIES[a.kind].boss or ENEMIES[b.kind].boss) then
				local far = sqrt(dx * dx + dy * dy)
				if far < reach then
					if far < 0.01 then dx, far = 1, 1 end
					local push = (reach - far) / far * 0.25
					a.x, a.y = a.x - dx * push, a.y - dy * push
					b.x, b.y = b.x + dx * push, b.y + dy * push
				end
			end
		end
	end
end

-- The dead stay in the list until bury, at the end of the frame: a spell may still be walking it.
local function hurt(e, damage)
	e.hp = e.hp - damage
	e.flash = 0.08
end

local function hurtAround(run, x, y, size, damage, but)
	for _, e in ipairs(run.enemies) do
		local reach = size + ENEMIES[e.kind].r
		if e ~= but and (e.x - x) ^ 2 + (e.y - y) ^ 2 < reach * reach then hurt(e, damage) end
	end
end

local function bury(run)
	local class = CLASSES[run.class]
	for i = #run.enemies, 1, -1 do
		local e = run.enemies[i]
		if e.hp <= 0 then
			local kind = ENEMIES[e.kind]
			run.kills = run.kills + 1
			if class.armor.kind == "leech" then
				run.hp = min(Engine.MaxHP(run), run.hp + 0.25 * run.ranks.armor)
			end
			if kind.boss then
				run.over, run.won = true, true
			elseif #run.gems < MAX_GEMS then
				run.gems[#run.gems + 1] = { x = e.x, y = e.y, xp = kind.xp }
			else
				local g = run.gems[random(#run.gems)]
				g.xp = g.xp + kind.xp
			end
			drop(run.enemies, i)
		end
	end
end

---------------------------------------------------------------------------
-- The spells: AIM finds where, CAST does it. False: nothing to cast at, tried again next frame.
---------------------------------------------------------------------------

local function nearest(run, from, reach)
	local best, target = reach and reach * reach, nil
	for _, e in ipairs(run.enemies) do
		local far = (e.x - from.x) ^ 2 + (e.y - from.y) ^ 2
		if e.hp > 0 and (not best or far < best) then best, target = far, e end
	end
	return target
end

-- The enemy with the most others within size of it.
local function crowded(run, size)
	local most, target = 0, nil
	for _, e in ipairs(run.enemies) do
		local count = 0
		for _, o in ipairs(run.enemies) do
			if (e.x - o.x) ^ 2 + (e.y - o.y) ^ 2 < size * size then count = count + ENEMIES[o.kind].r end
		end
		if count > most then most, target = count, e end
	end
	return target
end

local function chill(e, spell)
	if spell.extra == "freeze" then
		e.frozen = max(e.frozen, spell.lasts)
	elseif spell.extra == "slow" then
		e.slow = max(e.slow, spell.lasts)
	end
end

local CAST = {}

function CAST.shot(run, id, spell)
	local target = nearest(run, run)
	if not target then return false end
	local angle = atan2(target.y - run.y, target.x - run.x)
	local count = countOf(run, id)
	for n = 1, count do
		local turn = angle + (n - (count + 1) / 2) * 0.35
		run.shots[#run.shots + 1] = { spell = id, x = run.x, y = run.y, dx = cos(turn), dy = sin(turn), left = 3 }
	end
end

function CAST.fan(run, id, spell)
	local size = sizeOf(run, id)
	local target = nearest(run, run, size + 12)
	if not target then return false end
	local angle, damage = atan2(target.y - run.y, target.x - run.x), damageOf(run, id)
	for _, e in ipairs(run.enemies) do
		local reach = size + ENEMIES[e.kind].r
		if near(run, e.x, e.y, reach) then
			local turn = (atan2(e.y - run.y, e.x - run.x) - angle + pi) % (2 * pi) - pi
			-- Touching the player counts whatever its side.
			if (turn < spell.arc and turn > -spell.arc) or near(run, e.x, e.y, ENEMIES[e.kind].r + PLAYER_R) then hurt(e, damage) end
		end
	end
	effect(run, "fan", run.x, run.y, size, id, angle)
end

function CAST.ring(run, id, spell)
	local size = sizeOf(run, id)
	if not nearest(run, run, size) then return false end
	for _, e in ipairs(run.enemies) do
		if near(run, e.x, e.y, size + ENEMIES[e.kind].r) then
			hurt(e, damageOf(run, id))
			chill(e, spell)
		end
	end
	effect(run, "ring", run.x, run.y, size, id)
end

function CAST.zone(run, id, spell)
	local target = crowded(run, sizeOf(run, id))
	if not target then return false end
	run.zones[#run.zones + 1] = { spell = id, x = target.x, y = target.y, left = spell.lasts, tickIn = 0 }
end

function CAST.orbit(run, _, spell)
	if not nearest(run, run, 130) then return false end
	run.spinLeft = spell.lasts
end

function CAST.mark(run, id, spell)
	local reach, left = sizeOf(run, id), countOf(run, id)
	local cast = false
	for _, e in ipairs(run.enemies) do
		if left > 0 and e.hp > 0 and e.markLeft <= 0 and near(run, e.x, e.y, reach + ENEMIES[e.kind].r) then
			e.mark, e.markLeft, e.markIn = id, spell.lasts, 0
			left, cast = left - 1, true
		end
	end
	return cast
end

local function castSpells(run, dt)
	for _, id in ipairs(CLASSES[run.class].spells) do
		if (run.ranks[id] or 0) > 0 then
			run.castIn[id] = run.castIn[id] - dt
			if run.castIn[id] <= 0 then
				run.castIn[id] = CAST[Spells[id].shape](run, id, Spells[id]) == false and 0 or everyOf(run, id)
			end
		end
	end
end

local function moveShots(run, dt)
	for i = #run.shots, 1, -1 do
		local s = run.shots[i]
		local spell = Spells[s.spell]
		s.left = s.left - dt
		if spell.extra == "follow" then
			local target = nearest(run, s)
			if target then
				local dx, dy = target.x - s.x, target.y - s.y
				local far = max(1, sqrt(dx * dx + dy * dy))
				local turn = min(1, 9 * dt)
				s.dx, s.dy = s.dx + (dx / far - s.dx) * turn, s.dy + (dy / far - s.dy) * turn
			end
		end
		s.x, s.y = s.x + s.dx * spell.speed * dt, s.y + s.dy * spell.speed * dt
		local gone = s.left <= 0 or s.x < 0 or s.y < 0 or s.x > W or s.y > H
		if not gone then
			for _, e in ipairs(run.enemies) do
				local reach = ENEMIES[e.kind].r + SHOT_R
				if e.hp > 0 and (e.x - s.x) ^ 2 + (e.y - s.y) ^ 2 < reach * reach then
					hurt(e, damageOf(run, s.spell))
					if spell.extra == "burst" then
						local size = sizeOf(run, s.spell)
						hurtAround(run, s.x, s.y, size, damageOf(run, s.spell) * 0.5, e)
						effect(run, "ring", s.x, s.y, size, s.spell)
					end
					gone = true
					break
				end
			end
		end
		if gone then drop(run.shots, i) end
	end
end

local function tickZones(run, dt)
	for i = #run.zones, 1, -1 do
		local z = run.zones[i]
		z.left, z.tickIn = z.left - dt, z.tickIn - dt
		if z.tickIn <= 0 then
			z.tickIn = z.tickIn + TICK
			hurtAround(run, z.x, z.y, sizeOf(run, z.spell), damageOf(run, z.spell))
		end
		if z.left <= 0 then drop(run.zones, i) end
	end
end

local function tickMarks(run, dt)
	for _, e in ipairs(run.enemies) do
		if e.markLeft > 0 then
			e.markLeft, e.markIn = e.markLeft - dt, e.markIn - dt
			if e.markIn <= 0 then
				e.markIn = e.markIn + TICK
				hurt(e, damageOf(run, e.mark))
			end
		end
	end
end

-- The blades out now, called back one by one: fn(x, y, angle, spell id).
function Engine.EachBlade(run, fn)
	if run.spinLeft <= 0 then return end
	for _, id in ipairs(CLASSES[run.class].spells) do
		if Spells[id].shape == "orbit" and (run.ranks[id] or 0) > 0 then
			local count, size = countOf(run, id), sizeOf(run, id)
			for n = 1, count do
				local angle = run.spin + n * 2 * pi / count
				fn(run.x + cos(angle) * size, run.y + sin(angle) * size, angle, id)
			end
		end
	end
end

local function spinBlades(run, dt)
	if run.spinLeft <= 0 then return end
	run.spinLeft = run.spinLeft - dt
	run.spin = (run.spin + 6.5 * dt) % (2 * pi)
	Engine.EachBlade(run, function(x, y, _, id)
		for _, e in ipairs(run.enemies) do
			local reach = ENEMIES[e.kind].r + BLADE_R
			if e.bladeRest == 0 and (e.x - x) ^ 2 + (e.y - y) ^ 2 < reach * reach then
				e.bladeRest = 0.3
				hurt(e, damageOf(run, id))
			end
		end
	end)
end

---------------------------------------------------------------------------
-- The player
---------------------------------------------------------------------------

function Engine.Speed(run)
	local rank = run.ranks.swift
	local gain = 0.1 * rank
	if rank > 0 and CLASSES[run.class].swift.kind == "rage" then
		local close = 0
		for _, e in ipairs(run.enemies) do
			if near(run, e.x, e.y, RAGE_REACH) then close = close + 1 end
		end
		gain = gain + min(0.06 * rank, 0.03 * close)
	end
	return SPEED * (1 + gain)
end

local function movePlayer(run, dt, dx, dy)
	local length = sqrt(dx * dx + dy * dy)
	if length == 0 then return end
	local step = Engine.Speed(run) * dt / length
	run.x = max(PLAYER_R, min(W - PLAYER_R, run.x + dx * step))
	run.y = max(PLAYER_R, min(H - PLAYER_R, run.y + dy * step))
end

local function touch(run, dt)
	local full = Engine.MaxShield(run)
	if run.shield < full then
		run.shieldIn = run.shieldIn - dt
		if run.shieldIn <= 0 then run.shield = full end
	end
	run.rest = max(0, run.rest - dt)
	if run.rest > 0 then return end
	local worst = 0
	for _, e in ipairs(run.enemies) do
		local kind = ENEMIES[e.kind]
		if near(run, e.x, e.y, kind.r + PLAYER_R - 3) then
			worst = max(worst, kind.damage)
			if run.shield > 0 then e.slow = max(e.slow, 2) end
		end
	end
	if worst == 0 then return end
	local kept = min(run.shield, worst)
	run.shield, run.shieldIn = run.shield - kept, SHIELD_BACK
	run.hp = run.hp - (worst - kept)
	run.rest = HURT_REST
	if run.ranks.swift > 0 and CLASSES[run.class].swift.kind == "blink" then run.rest = run.rest + BLINK end
	if run.hp <= 0 then run.hp, run.over = 0, true end
end

local function gems(run, dt)
	local pull = 45 + 35 * run.ranks.magnet
	for i = #run.gems, 1, -1 do
		local g = run.gems[i]
		local dx, dy = run.x - g.x, run.y - g.y
		local far = sqrt(dx * dx + dy * dy)
		if far < PLAYER_R + 6 then
			run.xp = run.xp + g.xp
			drop(run.gems, i)
		elseif far < pull then
			local step = min(far, 320 * dt) / far
			g.x, g.y = g.x + dx * step, g.y + dy * step
		end
	end
end

-- Up to three different upgrades that still have a rank to give; nil when all are full.
local function offer(run)
	local open = {}
	local function consider(id)
		if run.ranks[id] and run.ranks[id] < Engine.MaxRank(id) then open[#open + 1] = id end
	end
	for _, id in ipairs(CLASSES[run.class].spells) do consider(id) end
	consider("armor")
	consider("swift")
	consider("magnet")
	local choices = {}
	while #choices < 3 and #open > 0 do
		choices[#choices + 1] = table.remove(open, random(#open))
	end
	return choices[1] and choices or nil
end

local function levelUp(run)
	while not run.choices and run.xp >= Engine.XPNeeded(run.rank) do
		run.xp = run.xp - Engine.XPNeeded(run.rank)
		run.rank = run.rank + 1
		run.choices = offer(run)
	end
end

---------------------------------------------------------------------------
-- A frame
---------------------------------------------------------------------------

-- dx, dy: the way the player holds (-1, 0, 1 each). True while the run is being played.
function Engine.Tick(run, dt, dx, dy)
	if run.paused or run.over or run.choices then return false end
	dt = min(dt, MAX_STEP)
	run.time = run.time + dt
	local level = Levels[run.level]
	if run.time >= level.length and not level.endless and not run.bossCame then
		if not level.boss then
			run.time, run.over, run.won = level.length, true, true
			return true
		end
		run.bossCame = true
		add(run, level.boss, run.x < W / 2 and W or 0, H / 2)
	end
	for i = #run.effects, 1, -1 do
		local fx = run.effects[i]
		fx.age = fx.age + dt * 4
		if fx.age >= 1 then drop(run.effects, i) end
	end
	spawn(run, dt)
	movePlayer(run, dt, dx, dy)
	moveEnemies(run, dt)
	castSpells(run, dt)
	moveShots(run, dt)
	tickZones(run, dt)
	tickMarks(run, dt)
	spinBlades(run, dt)
	bury(run)
	if run.over then return true end
	touch(run, dt)
	if run.over then return true end
	gems(run, dt)
	levelUp(run)
	return true
end

-- Takes the n-th upgrade offered.
function Engine.Choose(run, n)
	local id = run.choices and run.choices[n]
	if not id then return false end
	run.choices = nil
	run.ranks[id] = run.ranks[id] + 1
	if id == "armor" then
		local leech = CLASSES[run.class].armor.kind == "leech"
		run.hp = min(Engine.MaxHP(run), run.hp + (leech and 50 or 25))
		run.shield = Engine.MaxShield(run)
	end
	run.rest = max(run.rest, PICK_REST)
	levelUp(run)
	return true
end
