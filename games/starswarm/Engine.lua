-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- The rules, with nothing of the client in them (tools/test_starswarm.lua plays them outside WoW).
-- One arena, positions in pixels from its top left, y downward. The player only moves; the spells of
-- classes/ cast themselves, and those of dungeons/ fill the arena. A run is a table of plain numbers, strings and lists, so it saves as it is.
local _, game = ...
local Spells = game.StarswarmSpells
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
local SPIN, BLADE_REST = 6.5, 0.3 -- radians a second; seconds until a blade can cut the same enemy again
local HURT_REST = 0.5     -- seconds without damage after a hit
local PICK_REST = 0.8     -- and after an upgrade is picked
local BLINK = 1           -- what the swift option of kind blink adds to the first
local SHIELD_BACK = 8     -- seconds without a hit until a shield is whole again
local SHIELD_HEAL, LEECH_HEAL = 25, 50 -- health back as a health option is picked
local FLOOR_HEAL = 0.15  -- of full health, as the next floor begins
local RAGE_REACH = 110
local BOSS_EDGE = 26      -- how near a wall a swoop ends, so the boss stays in sight
local BOSS_SPAWN = 1.3    -- seconds between enemies while a boss is there
local FINISH = 0.3        -- the share of health under which a finisher kills (not a boss)

-- States and reactions. A share is of the spell's own damage.
local SOAK = { wet = 4 }  -- seconds a zone's or a blade's state stays after the last touch, if not 1
local BROUGHT = { frozen = 1.2, slowed = 2, bleeding = 3, burning = 3, wet = 4 } -- seconds, for one a mastery brings
local EXPLODE_SIZE, EXPLODE = 60, 0.6
local SPREAD = 80
local FIRE_JUMP, FIRE = 45, 0.08
local BLEED = 0.25        -- a tick, for a spell that isn't a mark
local DRINK = 0.1         -- health a hit
local ECHO_AFTER = 0.7
local JUMP = 95           -- how far lightning jumps

-- The totem that heals: how long it stands, until the next one, how near is near.
local STREAM_LASTS, STREAM_EVERY, STREAM_SIZE = 9, 11, 85
Engine.STREAM_SIZE = STREAM_SIZE
local RUPTURE_SIZE, RUPTURE = 55, 2
local COLD = 0.55         -- how much of a slow a boss feels

local function byId(list)
	local map = {}
	for _, entry in ipairs(list) do map[entry.id] = entry end
	return map
end
local CLASSES, DUNGEONS = byId(game.StarswarmClasses), byId(game.StarswarmDungeons)
Engine.CLASSES, Engine.DUNGEONS = CLASSES, DUNGEONS

-- Mobs and bosses by id; only a boss has `moves`.
local ENEMIES = {}
for id, mob in pairs(game.StarswarmMobs) do ENEMIES[id] = mob end
for id, boss in pairs(game.StarswarmBosses) do ENEMIES[id] = boss end
Engine.ENEMIES = ENEMIES

local MAX_RANK = { armor = 4, swift = 3, magnet = 3 } -- a spell: TOP
local TOP = 5             -- a spell's last rank, where its mastery begins
function Engine.MaxRank(id) return MAX_RANK[id] or TOP end
Engine.MAX_SPELLS = 4     -- how many a run can hold

-- The gems for the next upgrade: more for each one already had.
function Engine.XPNeeded(rank) return floor(5 + 3 * rank + 0.45 * rank * rank) end

local function healthAt(class, rank) return class.health + (class.armor.kind == "leech" and 25 * rank or 0) end
local function shieldAt(class, rank) return class.armor.kind == "shield" and rank > 0 and 10 + 10 * rank or 0 end
local function leechAt(rank) return 0.25 * rank end
local function speedAt(rank) return 0.1 * rank end
local function rageAt(rank) return 0.06 * rank end
local function wolfAt(rank) return 0.08 * rank end
local function streamAt(rank) return 1 + rank end
local function pullAt(rank) return 45 + 35 * rank end
local GROW = { damage = 0.4, every = 0.07, size = 0.07 }
local function growth(id, what)
	local own = Spells[id].grow
	return own and own[what] or GROW[what]
end
local function damageAt(id, rank) return Spells[id].damage * (1 + growth(id, "damage") * (rank - 1)) end
local function everyAt(id, rank) return Spells[id].every * (1 - growth(id, "every")) ^ (rank - 1) end
local function masteryAt(id, rank) return rank >= TOP and Spells[id].mastery or nil end
local function countAt(id, rank)
	local mastery = masteryAt(id, rank)
	return floor((Spells[id].count or 1) + (Spells[id].more or 0) * (rank - 1)) + (mastery and mastery.count or 0)
end
local function sizeAt(id, rank)
	local mastery = masteryAt(id, rank)
	return Spells[id].size and Spells[id].size * (1 + growth(id, "size") * (rank - 1)) * (mastery and mastery.size or 1)
end
local function lastsAt(id, rank)
	local mastery = masteryAt(id, rank)
	return Spells[id].lasts and Spells[id].lasts * (mastery and mastery.lasts or 1)
end

function Engine.PickHeal(classId) return CLASSES[classId].armor.kind == "leech" and LEECH_HEAL or SHIELD_HEAL end
function Engine.MaxHP(run) return healthAt(CLASSES[run.class], run.ranks.armor) end
function Engine.MaxShield(run) return shieldAt(CLASSES[run.class], run.ranks.armor) end
function Engine.Floor(run) return DUNGEONS[run.dungeon].floors[run.floor] end

-- What an upgrade does at a rank, for the window to show: { key, value } in the order to show them.
-- The keys and how they read are WORDS in Window.lua.
local SIZE_WORD = { shot = "burst", fan = "reach", ring = "radius", zone = "radius", mark = "reach", strike = "reach", totem = "reach" }
local COUNT_WORD = { shot = "shots", orbit = "blades", mark = "targets", strike = "targets" }
function Engine.Stats(classId, id, rank)
	local class, spell, list = CLASSES[classId], Spells[id], {}
	local function add(key, value)
		if key and value then list[#list + 1] = { key, value } end
	end
	if id == "magnet" then
		add("pull", pullAt(rank))
	elseif id == "swift" then
		add("speed", speedAt(rank) * 100)
		if class.swift.kind == "rage" then add("rage", rageAt(rank) * 100) elseif class.swift.kind == "wolf" then add("wolf", wolfAt(rank) * 100) else add("blink", BLINK) end
	elseif id == "armor" then
		if class.armor.kind == "leech" then
			add("health", healthAt(class, rank))
			add("leech", leechAt(rank))
		elseif class.armor.kind == "totem" then
			add("stream", streamAt(rank))
			add("radius", STREAM_SIZE)
			add("lasts", STREAM_LASTS)
			add("back", STREAM_EVERY)
		else
			add("shield", shieldAt(class, rank))
			add("back", SHIELD_BACK)
			add("slowed", class.armor.slow * 100)
		end
	else
		local ticks = spell.shape == "zone" or spell.shape == "mark"
		add(ticks and "tick" or "damage", damageAt(id, rank))
		add("every", everyAt(id, rank))
		add("beat", spell.beat)
		if spell.count or spell.mastery.count then add(COUNT_WORD[spell.shape], countAt(id, rank)) end
		add(spell.extra == "pierce" and "width" or spell.extra == "blast" and "radius" or SIZE_WORD[spell.shape], sizeAt(id, rank))
		if spell.extra == "finisher" then add("finish", FINISH * 100) end
		local mastery = masteryAt(id, rank)
		local slow = spell.slow or spell.mastery.slow and (mastery and mastery.slow or 0)
		if slow then add("slowed", slow * 100) end
		local brief = spell.shape == "ring" or spell.shape == "fan"
		add(spell.extra == "blast" and "fuse" or brief and "for_" .. (spell.brings or "") or "lasts", lastsAt(id, rank))
	end
	return list
end

-- A spell's numbers at the rank the run has it.
local function damageOf(run, id) return damageAt(id, run.ranks[id]) end
local function everyOf(run, id) return everyAt(id, run.ranks[id]) end
local function countOf(run, id) return countAt(id, run.ranks[id]) end
local function lastsOf(run, id) return lastsAt(id, run.ranks[id]) end
-- Is the spell mastered, and does its mastery do this?
local function does(run, id, what)
	local mastery = masteryAt(id, run.ranks[id])
	return mastery ~= nil and mastery.does == what
end
function Engine.Spells(run)
	local count = 0
	for _, id in ipairs(CLASSES[run.class].spells) do
		if (run.ranks[id] or 0) > 0 then count = count + 1 end
	end
	return count
end
-- The upgrades the run has, and how many it can have.
function Engine.Upgrades(run)
	local have, most = 0, MAX_RANK.armor + MAX_RANK.swift + MAX_RANK.magnet
	for _, rank in pairs(run.ranks) do have = have + rank end
	return have, most + min(Engine.MAX_SPELLS, #CLASSES[run.class].spells) * TOP
end
-- How often the blades of an orbit cut one enemy, a second.
function Engine.CutsASecond(blades) return min(blades * SPIN / (2 * pi), 1 / BLADE_REST) end
function Engine.SizeOf(run, id) return sizeAt(id, run.ranks[id]) end
local sizeOf = Engine.SizeOf

-- The player as a floor begins: a death goes back to it.
local function keepStart(run)
	local start = { hp = run.hp, rank = run.rank, xp = run.xp, kills = run.kills, new = run.new, ranks = {} }
	for id, rank in pairs(run.ranks) do start.ranks[id] = rank end
	run.start = start
end

-- cleared: the dungeons this class has cleared, by id; the spells they teach are among the picks.
-- new: a spell just learned (or nil); the first upgrade offers it.
function Engine.New(classId, dungeonId, cleared, new)
	local class = CLASSES[classId]
	local run = {
		class = classId, dungeon = dungeonId, floor = 1, time = 0, total = 0, kills = 0, rank = 1, xp = 0,
		hp = class.health, shield = 0, shieldIn = 0, x = W / 2, y = H / 2, face = 0,
		ranks = { armor = 0, swift = 0, magnet = 0 }, castIn = {},
		enemies = {}, bolts = {}, shots = {}, zones = {}, totems = {}, gems = {}, effects = {},
		spawnIn = 0.5, rest = 0, spin = 0, spinLeft = 0,
		paused = true, over = false, won = false, bossCame = false,
	}
	for _, id in ipairs(class.spells) do
		local unlock = Spells[id].unlock
		if not unlock or cleared[unlock] then
			run.ranks[id] = 0
			run.castIn[id] = 0.4
		end
	end
	run.ranks[class.starter] = 1
	if new and run.ranks[new] == 0 then run.new = new end
	keepStart(run)
	return run
end

-- An empty arena, the player in the middle of it, as a floor begins.
local function clearArena(run)
	run.enemies, run.bolts, run.shots, run.zones, run.totems, run.gems, run.effects = {}, {}, {}, {}, {}, {}, {}
	run.stream, run.streamIn = nil, nil
	run.time, run.spawnIn, run.rest, run.spinLeft = 0, 0.5, 0, 0
	run.echo, run.choices = nil, nil
	run.x, run.y = W / 2, H / 2
	run.shield, run.paused = Engine.MaxShield(run), true
end

-- After a death: the same floor, and the player as they were when it began. Never with less than half
-- their health: a floor begun nearly dead would be lost for good.
function Engine.Retry(run)
	local start = run.start
	if start then
		run.rank, run.xp, run.kills, run.new, run.ranks = start.rank, start.xp, start.kills, start.new, {}
		for id, rank in pairs(start.ranks) do run.ranks[id] = rank end
	end
	clearArena(run)
	run.hp = max(start and start.hp or 0, Engine.MaxHP(run) / 2)
	run.over, run.bossCame = false, false
end

-- A floor survived: a little health back, and the gems still lying there. It waits (`cleared`) for the player to go on.
local function nextFloor(run)
	for _, g in ipairs(run.gems) do run.xp = run.xp + g.xp end
	local hp = min(Engine.MaxHP(run), run.hp + FLOOR_HEAL * Engine.MaxHP(run))
	run.healed, run.hp = floor(hp - run.hp + 0.5), hp
	run.floor, run.cleared = run.floor + 1, true
	clearArena(run)
	keepStart(run)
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

local MODES = { chase = true, aim = true, swoop = true }

-- Is this a run this version can go on with? (A saved file may be edited, cut short or another version's.)
function Engine.Valid(run)
	if not numbers(run, "time", "total", "floor", "face", "kills", "rank", "xp", "hp", "shield", "shieldIn", "x", "y", "spawnIn", "rest", "spin", "spinLeft") then return false end
	local class = CLASSES[run.class]
	local dungeon = DUNGEONS[run.dungeon]
	if not class or not dungeon or not dungeon.floors[run.floor] or type(run.ranks) ~= "table" or type(run.castIn) ~= "table" then return false end
	local own = {}
	for _, id in ipairs(class.spells or {}) do own[id] = true end
	local function ranks(list)
		for id, rank in pairs(list) do
			if not (own[id] or MAX_RANK[id]) then return false end
			if not number(rank) or rank < 0 or rank > Engine.MaxRank(id) or rank ~= floor(rank) then return false end
			if own[id] and not number(run.castIn[id]) then return false end
		end
		return list.armor and list.swift and list.magnet and list[class.starter]
	end
	if class.soon or not ranks(run.ranks) then return false end
	local start = run.start
	if start ~= nil and not (numbers(start, "hp", "rank", "xp", "kills") and type(start.ranks) == "table" and ranks(start.ranks)) then return false end
	if start and start.new ~= nil and not start.ranks[start.new] then return false end
	if run.new ~= nil and not run.ranks[run.new] then return false end
	local function known(id) return own[id] and run.ranks[id] ~= nil end
	if run.cleared and not number(run.healed) then return false end
	if run.echo ~= nil and not (numbers(run.echo, "left") and known(run.echo.spell)) then return false end
	if run.stream ~= nil and not numbers(run.stream, "x", "y", "left") or run.streamIn ~= nil and not number(run.streamIn) then return false end
	if run.totems ~= nil and not each(run.totems, function(t) return numbers(t, "x", "y", "left", "beatIn") and known(t.spell) and Spells[t.spell].shape == "totem" end) then return false end
	if run.swings ~= nil and not number(run.swings) then return false end
	return each(run.enemies, function(e)
		if not numbers(e, "x", "y", "hp", "full", "slow", "frozen", "bladeRest", "markLeft", "markIn") or not ENEMIES[e.kind] then return false end
		if e.mark ~= nil and not known(e.mark) then return false end
		if e.fire ~= nil and not (known(e.fire) and numbers(e, "fireLeft", "fireIn")) then return false end
		if e.wet ~= nil and not number(e.wet) then return false end
		if e.slowBy ~= nil and not number(e.slowBy) or e.aimIn ~= nil and not number(e.aimIn) or e.shootIn ~= nil and not number(e.shootIn) then return false end
		local moves = ENEMIES[e.kind].moves
		return not moves or numbers(e, "modeIn", "dx", "dy") and moves[e.move] ~= nil and MODES[e.mode] == true
	end) and (run.bolts == nil or each(run.bolts, function(b)
			return numbers(b, "x", "y", "dx", "dy", "left") and ENEMIES[b.kind] ~= nil and ENEMIES[b.kind].shoot ~= nil
		end)) and each(run.shots, function(s) return numbers(s, "x", "y", "dx", "dy", "left") and known(s.spell) end)
		and each(run.zones, function(z) return numbers(z, "x", "y", "left", "tickIn") and known(z.spell) end)
		and each(run.gems, function(g) return numbers(g, "x", "y", "xp") end)
		and (run.choices == nil or each(run.choices, function(id) return run.ranks[id] ~= nil end) and run.choices[1] ~= nil)
end

-- The boss on the field, or nil.
function Engine.Boss(run)
	for _, e in ipairs(run.enemies) do
		if ENEMIES[e.kind].moves then return e end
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

-- How far the floor is: 0 as it begins, 1 as it ends; an endless one goes on past 1.
local function progress(run)
	local share = run.time / Engine.Floor(run).seconds
	return DUNGEONS[run.dungeon].endless and share or min(1, share)
end

local function add(run, kind, x, y)
	local boss, hp = ENEMIES[kind].moves ~= nil, ENEMIES[kind].health
	if not boss then
		local tough = Engine.Floor(run).tough
		hp = hp * (tough[1] + (tough[2] - tough[1]) * progress(run))
	end
	local e = { kind = kind, x = x, y = y, hp = hp, full = hp, slow = 0, frozen = 0, bladeRest = 0, markLeft = 0, markIn = 0 }
	if boss then e.mode, e.modeIn, e.move, e.dx, e.dy = "chase", ENEMIES[kind].chase, #ENEMIES[kind].moves, 0, 0 end
	run.enemies[#run.enemies + 1] = e
end

local function pickKind(run)
	local mobs, total = Engine.Floor(run).mobs, 0
	for _, m in ipairs(mobs) do
		if run.time >= (m.after or 0) then total = total + m.weight end
	end
	local roll = random() * total
	for _, m in ipairs(mobs) do
		if run.time >= (m.after or 0) then
			roll = roll - m.weight
			if roll <= 0 then return m.mob end
		end
	end
	return mobs[1].mob
end

local function near(run, x, y, reach) return (x - run.x) ^ 2 + (y - run.y) ^ 2 < reach * reach end

local function spawn(run, dt)
	run.spawnIn = run.spawnIn - dt
	if run.spawnIn > 0 then return end
	local every = Engine.Floor(run).every
	run.spawnIn = every[1] + (every[2] - every[1]) * min(1, progress(run))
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

-- A hit on the player: the shield takes it first.
local function hitPlayer(run, damage)
	local kept = min(run.shield, damage)
	run.shield, run.shieldIn = run.shield - kept, SHIELD_BACK
	run.hp = run.hp - (damage - kept)
	run.rest = HURT_REST
	if run.ranks.swift > 0 and CLASSES[run.class].swift.kind == "blink" then run.rest = run.rest + BLINK end
	if run.hp <= 0 then run.hp, run.over = 0, true end
end

-- What a boss does as its aim runs out. One that takes a while sets a mode of its own.
local MOVES = {}

function MOVES.swoop(_, e) e.mode, e.modeIn = "swoop", 1.5 end

function MOVES.slam(run, e, move)
	effect(run, "ring", e.x, e.y, move.size)
	if run.rest <= 0 and near(run, e.x, e.y, move.size + PLAYER_R * 0.5) then hitPlayer(run, move.damage) end
end

function MOVES.call(run, e, move)
	for n = 1, move.count do
		local angle, far = n * 2 * pi / move.count, ENEMIES[e.kind].r + 25
		if #run.enemies < MAX_ENEMIES then
			add(run, move.mob, max(0, min(W, e.x + cos(angle) * far)), max(0, min(H, e.y + sin(angle) * far)))
		end
	end
end

local function moveBoss(run, e, dt)
	local kind = ENEMIES[e.kind]
	local move = kind.moves[e.move]
	e.modeIn = e.modeIn - dt
	local dx, dy = run.x - e.x, run.y - e.y
	local far = max(1, sqrt(dx * dx + dy * dy))
	if e.mode == "chase" then
		-- Too big to freeze: cold only slows it, and less than the others.
		local pace = 1 - COLD * max(e.frozen > 0 and 0.7 or 0, e.slow > 0 and e.slowBy or 0)
		if far > 20 then
			e.x, e.y = e.x + dx / far * kind.speed * pace * dt, e.y + dy / far * kind.speed * pace * dt
		end
		if e.modeIn <= 0 then
			e.move = e.move % #kind.moves + 1
			e.mode, e.modeIn, e.dx, e.dy = "aim", kind.moves[e.move].aim, dx / far, dy / far
		end
	elseif e.mode == "aim" then
		if e.modeIn <= 0 then
			e.mode, e.modeIn = "chase", kind.chase
			MOVES[move.kind](run, e, move)
		end
	else
		local x, y = e.x + e.dx * move.speed * dt, e.y + e.dy * move.speed * dt
		e.x, e.y = max(BOSS_EDGE, min(W - BOSS_EDGE, x)), max(BOSS_EDGE, min(H - BOSS_EDGE, y))
		if e.modeIn <= 0 or x ~= e.x or y ~= e.y then e.mode, e.modeIn = "chase", kind.chase end
	end
end

-- One that shoots: walks until it is in range, stands to aim, shoots where the player is then. True: it stands.
local function shooter(run, e, shoot, dt, far)
	if e.aimIn then
		e.aimIn = e.aimIn - dt
		if e.aimIn <= 0 then
			e.aimIn, e.shootIn = nil, shoot.every
			run.bolts[#run.bolts + 1] = { kind = e.kind, x = e.x, y = e.y, dx = (run.x - e.x) / far, dy = (run.y - e.y) / far, left = 5 }
		end
		return true
	end
	e.shootIn = max(0, (e.shootIn or 0) - dt)
	if e.shootIn == 0 and far < shoot.range then e.aimIn = shoot.aim end
	return far < shoot.range * 0.8
end

local function moveBolts(run, dt)
	for i = #run.bolts, 1, -1 do
		local b = run.bolts[i]
		local shoot = ENEMIES[b.kind].shoot
		b.left, b.x, b.y = b.left - dt, b.x + b.dx * shoot.speed * dt, b.y + b.dy * shoot.speed * dt
		local hit = run.rest <= 0 and near(run, b.x, b.y, shoot.size + PLAYER_R - 2)
		if hit then hitPlayer(run, shoot.damage) end
		if hit or b.left <= 0 or b.x < 0 or b.y < 0 or b.x > W or b.y > H then drop(run.bolts, i) end
	end
end

local function moveEnemies(run, dt)
	local list = run.enemies
	for _, e in ipairs(list) do
		if ENEMIES[e.kind].moves then
			moveBoss(run, e, dt)
		elseif e.frozen == 0 then
			local dx, dy = run.x - e.x, run.y - e.y
			local far = sqrt(dx * dx + dy * dy)
			local stands = ENEMIES[e.kind].shoot and shooter(run, e, ENEMIES[e.kind].shoot, dt, far)
			if far > 1 and not stands then
				local step = ENEMIES[e.kind].speed * (1 - (e.slow > 0 and e.slowBy or 0)) * dt / far
				e.x, e.y = e.x + dx * step, e.y + dy * step
			end
		end
		e.wet = e.wet and e.wet > dt and e.wet - dt or nil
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
				and not (ENEMIES[a.kind].moves or ENEMIES[b.kind].moves) then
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
			for _, id in ipairs({ e.markLeft > 0 and e.mark or e.fire, e.markLeft > 0 and e.fire or nil }) do
				if does(run, id, "rupture") then
					hurtAround(run, e.x, e.y, RUPTURE_SIZE, damageOf(run, id) * RUPTURE, e)
					effect(run, "ring", e.x, e.y, RUPTURE_SIZE, id)
				end
			end
			if class.armor.kind == "leech" then
				run.hp = min(Engine.MaxHP(run), run.hp + leechAt(run.ranks.armor))
			end
			if kind.moves then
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
-- The spells: CAST by shape. False: nothing to cast at, tried again next frame. A number: seconds to the next.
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

-- A state on an enemy. slow: how much slower; the stronger one stays.
local function bring(e, id, state, lasts, slow)
	if state == "frozen" then
		e.frozen = max(e.frozen, lasts)
	elseif state == "slowed" then
		local now = e.slow > 0 and e.slowBy or 0
		if slow > now then
			e.slow, e.slowBy = lasts, slow
		elseif slow == now then
			e.slow = max(e.slow, lasts)
		end
	elseif state == "wet" then
		e.wet = max(e.wet or 0, lasts)
	elseif state == "bleeding" then
		if e.markLeft < lasts then
			if e.markLeft <= 0 then e.markIn = TICK end
			e.mark, e.markLeft = id, lasts
		end
	elseif (e.fireLeft or 0) < lasts then
		e.fire, e.fireLeft, e.fireIn = id, lasts, e.fireIn or TICK
	end
end

local IS = {
	frozen = function(e) return e.frozen > 0 end,
	slowed = function(e) return e.slow > 0 end,
	bleeding = function(e) return e.markLeft > 0 end,
	burning = function(e) return e.fire ~= nil end,
	wet = function(e) return e.wet ~= nil end,
}

-- What a mastered spell does to an enemy in a state. Returns how many times the damage, if not once.
local REACT = {}

function REACT.double() return 2 end

function REACT.heal(run) run.hp = min(Engine.MaxHP(run), run.hp + DRINK) end

function REACT.freeze(_, e, id) bring(e, id, "frozen", BROUGHT.frozen) end

function REACT.explode(run, e, id, state)
	if state == "frozen" then e.frozen = 0 elseif state == "slowed" then e.slow = 0 elseif state == "bleeding" then e.markLeft = 0 elseif state == "wet" then e.wet = nil else e.fire, e.fireLeft, e.fireIn = nil, nil, nil end
	hurtAround(run, e.x, e.y, EXPLODE_SIZE, damageOf(run, id) * EXPLODE)
	effect(run, "shatter", e.x, e.y, EXPLODE_SIZE, id)
end

function REACT.spread(run, e, _, state)
	local from, left = state == "bleeding" and e.mark or e.fire, state == "bleeding" and e.markLeft or e.fireLeft
	for _, o in ipairs(run.enemies) do
		if o ~= e and not IS[state](o) and (o.x - e.x) ^ 2 + (o.y - e.y) ^ 2 < SPREAD * SPREAD then bring(o, from, state, left) end
	end
end

-- Every hit of a spell goes through here: the reactions to the states the enemy is in, the damage, then the states it brings.
local STATES = { "frozen", "slowed", "bleeding", "burning", "wet" }
Engine.STATES = STATES
local function strike(run, e, id, share)
	local spell, mastery, times = Spells[id], masteryAt(id, run.ranks[id]), 1
	if mastery and mastery.with then
		for _, state in ipairs(STATES) do
			local reaction = mastery.with[state]
			if reaction and IS[state](e) then times = max(times, REACT[reaction](run, e, id, state) or 1) end
		end
	end
	hurt(e, damageOf(run, id) * (share or 1) * times)
	if spell.brings then
		local brief = spell.shape == "ring" or spell.shape == "fan"
		bring(e, id, spell.brings, brief and lastsOf(run, id) or SOAK[spell.brings] or 1, spell.slow)
	end
	if mastery and mastery.brings and (not mastery.chance or random() < mastery.chance) then
		bring(e, id, mastery.brings, BROUGHT[mastery.brings], mastery.slow)
	end
end

-- The enemy a spell aims at: `by` scores each one within reach, and the least wins.
local BY = {
	toughest = function(e) return -e.hp end,
	weakest = function(e) return e.hp / e.full end,
}
local function aimed(run, aim, reach, but)
	local by = BY[aim]
	if not by then return nearest(run, run, reach) end
	local least, target
	for _, e in ipairs(run.enemies) do
		if e.hp > 0 and e ~= but and (not reach or near(run, e.x, e.y, reach + ENEMIES[e.kind].r)) then
			local score = by(e)
			if not least or score < least then least, target = score, e end
		end
	end
	return target
end

local CAST = {}

function CAST.shot(run, id, spell)
	local target = aimed(run, spell.aim)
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
	local angle = spell.aim == "move" and run.face or atan2(target.y - run.y, target.x - run.x)
	local arc = spell.arc
	if does(run, id, "round") then
		run.swings = ((run.swings or 0) + 1) % 3
		if run.swings == 0 then arc = pi end
	end
	local hit = false
	for _, e in ipairs(run.enemies) do
		local reach = size + ENEMIES[e.kind].r
		if near(run, e.x, e.y, reach) then
			local turn = (atan2(e.y - run.y, e.x - run.x) - angle + pi) % (2 * pi) - pi
			-- Touching the player counts whatever its side.
			if (turn <= arc and turn >= -arc) or near(run, e.x, e.y, ENEMIES[e.kind].r + PLAYER_R) then
				strike(run, e, id)
				hit = true
			end
		end
	end
	-- One that goes the way the player moves waits until there is something that way.
	if not hit then return false end
	effect(run, arc == pi and "ring" or "fan", run.x, run.y, size, id, angle)
end

-- False: nothing in reach. From the enemy nearest to the player on to the nearest one not hit yet, each time.
local function chain(run, id)
	local hit, from = {}, run
	for n = 1, countOf(run, id) do
		local target, best = nil, n == 1 and sizeOf(run, id) or JUMP
		for _, e in ipairs(run.enemies) do
			local far = sqrt((e.x - from.x) ^ 2 + (e.y - from.y) ^ 2) - ENEMIES[e.kind].r
			if e.hp > 0 and not hit[e] and far < best then best, target = far, e end
		end
		if not target then return n > 1 end
		hit[target] = true
		strike(run, target, id)
		effect(run, "arc", from.x, from.y, 0, id)
		local fx = run.effects[#run.effects]
		fx.toX, fx.toY = target.x, target.y
		from = target
	end
	return true
end

function CAST.strike(run, id, spell)
	if spell.extra == "jump" then
		if not chain(run, id) then return false end
		return
	end
	local last, again
	for _ = 1, countOf(run, id) do
		-- Two at most, so the one before is all there is to leave out.
		local target = aimed(run, spell.aim, sizeOf(run, id), last)
		if not target or target == last then break end
		last = target
		strike(run, target, id)
		if spell.extra == "finisher" and not ENEMIES[target.kind].moves and target.hp < target.full * FINISH then target.hp = 0 end
		if target.hp <= 0 and does(run, id, "again") then again = 0.15 end
		effect(run, "strike", target.x, target.y, ENEMIES[target.kind].r + 12, id, atan2(target.y - run.y, target.x - run.x))
	end
	if not last then return false end
	return again
end

-- Around the player, or a totem.
local function burst(run, id, at)
	local size = sizeOf(run, id)
	at = at or run
	for _, e in ipairs(run.enemies) do
		if (e.x - at.x) ^ 2 + (e.y - at.y) ^ 2 < (size + ENEMIES[e.kind].r) ^ 2 then strike(run, e, id) end
	end
	effect(run, "ring", at.x, at.y, size, id)
end

function CAST.ring(run, id)
	if not nearest(run, run, sizeOf(run, id)) then return false end
	burst(run, id)
	if does(run, id, "echo") then run.echo = { spell = id, left = ECHO_AFTER } end
end

function CAST.zone(run, id)
	local target = crowded(run, sizeOf(run, id))
	if not target then return false end
	run.zones[#run.zones + 1] = { spell = id, x = target.x, y = target.y, left = lastsOf(run, id), tickIn = 0 }
end

function CAST.orbit(run, id)
	if not nearest(run, run, 130) then return false end
	run.spinLeft = lastsOf(run, id)
end

function CAST.mark(run, id, spell)
	local reach, state, by = sizeOf(run, id), spell.brings, BY[spell.aim] or function(e) return (e.x - run.x) ^ 2 + (e.y - run.y) ^ 2 end
	local cast = false
	for _ = 1, countOf(run, id) do
		local least, target
		for _, e in ipairs(run.enemies) do
			if e.hp > 0 and not IS[state](e) and near(run, e.x, e.y, reach + ENEMIES[e.kind].r) then
				local score = by(e)
				if not least or score < least then least, target = score, e end
			end
		end
		if not target then break end
		bring(target, id, state, lastsOf(run, id))
		-- The first tick at once.
		if state == "bleeding" then target.markIn = 0 else target.fireIn = 0 end
		cast = true
	end
	if not cast then return false end
end

function CAST.totem(run, id, spell)
	if not nearest(run, run, sizeOf(run, id) + 20) then return false end
	run.totems[#run.totems + 1] = { spell = id, x = run.x, y = run.y, left = lastsOf(run, id), beatIn = 0.2 }
end

local function tickTotems(run, dt)
	for i = #run.totems, 1, -1 do
		local t = run.totems[i]
		local id, spell = t.spell, Spells[t.spell]
		t.left, t.beatIn = t.left - dt, t.beatIn - dt
		if spell.extra == "blast" then
			if t.left <= 0 then
				burst(run, id, t)
				if not t.second and does(run, id, "echo") then t.second, t.left = true, ECHO_AFTER end
			end
		elseif t.beatIn <= 0 then
			local reach = sizeOf(run, id)
			local target = nearest(run, t, reach)
			if target then
				local far = max(1, sqrt((target.x - t.x) ^ 2 + (target.y - t.y) ^ 2))
				run.shots[#run.shots + 1] = { spell = id, x = t.x, y = t.y, dx = (target.x - t.x) / far, dy = (target.y - t.y) / far, left = reach / spell.speed * 1.3 }
				t.beatIn = spell.beat
			end
		end
		if t.left <= 0 then drop(run.totems, i) end
	end
end

-- The totem of the health option: a new one where the player is, again and again.
local function tickStream(run, dt)
	local rank = run.ranks.armor
	if CLASSES[run.class].armor.kind ~= "totem" or rank == 0 then return end
	run.streamIn = (run.streamIn or 0) - dt
	if run.streamIn <= 0 then
		run.stream, run.streamIn = { x = run.x, y = run.y, left = STREAM_LASTS }, STREAM_EVERY
	end
	local s = run.stream
	if not s then return end
	if near(run, s.x, s.y, STREAM_SIZE) then run.hp = min(Engine.MaxHP(run), run.hp + streamAt(rank) * dt) end
	for _, e in ipairs(run.enemies) do
		if (e.x - s.x) ^ 2 + (e.y - s.y) ^ 2 < STREAM_SIZE * STREAM_SIZE then bring(e, nil, "wet", BROUGHT.wet) end
	end
	s.left = s.left - dt
	if s.left <= 0 then run.stream = nil end
end

local function castSpells(run, dt)
	for _, id in ipairs(CLASSES[run.class].spells) do
		if (run.ranks[id] or 0) > 0 then
			run.castIn[id] = run.castIn[id] - dt
			if run.castIn[id] <= 0 then
				local wait = CAST[Spells[id].shape](run, id, Spells[id])
				run.castIn[id] = wait == false and 0 or wait or everyOf(run, id)
			end
		end
	end
	if run.echo then
		run.echo.left = run.echo.left - dt
		if run.echo.left <= 0 then
			burst(run, run.echo.spell)
			run.echo = nil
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
			local pierce = spell.extra == "pierce"
			local r = pierce and sizeOf(run, s.spell) or SHOT_R
			for _, e in ipairs(run.enemies) do
				local reach = ENEMIES[e.kind].r + r
				if e.hp > 0 and (e.x - s.x) ^ 2 + (e.y - s.y) ^ 2 < reach * reach then
					if pierce then
						-- Once each: it needs less than this to fly through.
						if (e.pierceRest or 0) <= run.total then
							e.pierceRest = run.total + 1
							strike(run, e, s.spell)
						end
					else
						strike(run, e, s.spell)
						if spell.extra == "burst" then
							local size = sizeOf(run, s.spell)
							for _, o in ipairs(run.enemies) do
								if o ~= e and (o.x - s.x) ^ 2 + (o.y - s.y) ^ 2 < (size + ENEMIES[o.kind].r) ^ 2 then strike(run, o, s.spell, 0.5) end
							end
							effect(run, "ring", s.x, s.y, size, s.spell)
						end
						-- One that a kill sent out sends out no more.
						if e.hp <= 0 and not s.child and does(run, s.spell, "reseek") then
							local angle = random() * 2 * pi
							run.shots[#run.shots + 1] = { spell = s.spell, x = e.x, y = e.y, dx = cos(angle), dy = sin(angle), left = 2, child = true }
						end
						gone = true
						break
					end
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
			local size = sizeOf(run, z.spell)
			for _, e in ipairs(run.enemies) do
				if (e.x - z.x) ^ 2 + (e.y - z.y) ^ 2 < (size + ENEMIES[e.kind].r) ^ 2 then strike(run, e, z.spell) end
			end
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
				hurt(e, damageOf(run, e.mark) * (Spells[e.mark].shape == "mark" and 1 or BLEED))
			end
		end
	end
end

local function tickFire(run, dt)
	for _, e in ipairs(run.enemies) do
		if e.fire then
			e.fireLeft, e.fireIn = e.fireLeft - dt, e.fireIn - dt
			if e.fireIn <= 0 then
				e.fireIn = e.fireIn + TICK
				hurt(e, damageOf(run, e.fire) * (Spells[e.fire].shape == "mark" and 1 or FIRE))
				-- It jumps with the time it has left, so every fire goes out.
				for _, o in ipairs(run.enemies) do
					if not o.fire and (o.x - e.x) ^ 2 + (o.y - e.y) ^ 2 < FIRE_JUMP * FIRE_JUMP then bring(o, e.fire, "burning", e.fireLeft) end
				end
			end
			if e.fireLeft <= 0 then e.fire, e.fireLeft, e.fireIn = nil, nil, nil end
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
	run.spin = (run.spin + SPIN * dt) % (2 * pi)
	Engine.EachBlade(run, function(x, y, _, id)
		for _, e in ipairs(run.enemies) do
			local reach = ENEMIES[e.kind].r + BLADE_R
			if e.bladeRest == 0 and (e.x - x) ^ 2 + (e.y - y) ^ 2 < reach * reach then
				e.bladeRest = BLADE_REST
				strike(run, e, id)
			end
		end
	end)
end

---------------------------------------------------------------------------
-- The player
---------------------------------------------------------------------------

function Engine.Speed(run)
	local rank = run.ranks.swift
	local gain = speedAt(rank)
	if rank > 0 and CLASSES[run.class].swift.kind == "wolf" then
		if not nearest(run, run, RAGE_REACH) then gain = gain + wolfAt(rank) end
	elseif rank > 0 and CLASSES[run.class].swift.kind == "rage" then
		local close = 0
		for _, e in ipairs(run.enemies) do
			if near(run, e.x, e.y, RAGE_REACH) then close = close + 1 end
		end
		gain = gain + min(rageAt(rank), 0.03 * close)
	end
	return SPEED * (1 + gain)
end

local function movePlayer(run, dt, dx, dy)
	local length = sqrt(dx * dx + dy * dy)
	if length == 0 then return end
	run.face = atan2(dy, dx)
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
			if run.shield > 0 then bring(e, nil, "slowed", BROUGHT.slowed, CLASSES[run.class].armor.slow) end
		end
	end
	if worst > 0 then hitPlayer(run, worst) end
end

local function gems(run, dt)
	local pull = pullAt(run.ranks.magnet)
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

-- Up to three different upgrades that still have a rank to give; nil when all are full. With all its
-- spells taken, a run is offered no new ones.
local function offer(run)
	local open, full = {}, Engine.Spells(run) >= Engine.MAX_SPELLS
	local function consider(id)
		local rank = run.ranks[id]
		if rank and rank < Engine.MaxRank(id) and not (full and rank == 0 and Spells[id]) then open[#open + 1] = id end
	end
	for _, id in ipairs(CLASSES[run.class].spells) do consider(id) end
	consider("armor")
	consider("swift")
	consider("magnet")
	local choices = {}
	-- The spell the last boss taught comes first.
	if run.new then
		for i, id in ipairs(open) do
			if id == run.new then choices[1] = table.remove(open, i); break end
		end
		run.new = nil
	end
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
	run.time, run.total = run.time + dt, run.total + dt
	run.bolts, run.totems = run.bolts or {}, run.totems or {} -- a run saved before there were any
	local dungeon = DUNGEONS[run.dungeon]
	if run.time >= Engine.Floor(run).seconds and not dungeon.endless and not run.bossCame then
		if dungeon.floors[run.floor + 1] then
			nextFloor(run)
			return true
		else
			run.bossCame = true
			add(run, dungeon.boss, run.x < W / 2 and W or 0, H / 2)
		end
	end
	for i = #run.effects, 1, -1 do
		local fx = run.effects[i]
		fx.age = fx.age + dt * 4
		if fx.age >= 1 then drop(run.effects, i) end
	end
	spawn(run, dt)
	movePlayer(run, dt, dx, dy)
	moveEnemies(run, dt)
	moveBolts(run, dt)
	if run.over then return true end
	castSpells(run, dt)
	tickTotems(run, dt)
	tickStream(run, dt)
	moveShots(run, dt)
	tickZones(run, dt)
	tickMarks(run, dt)
	tickFire(run, dt)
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
		run.hp = min(Engine.MaxHP(run), run.hp + Engine.PickHeal(run.class))
		run.shield = Engine.MaxShield(run)
	end
	run.rest = max(run.rest, PICK_REST)
	levelUp(run)
	return true
end
