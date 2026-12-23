-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- The rules, with nothing of the client in them (tools/test_starswarm.lua plays them outside WoW).
-- One arena, positions in pixels from its top left, y downward. The player only moves; the weapons
-- fire on their own. A run is a table of plain numbers, strings and lists, so it saves as it is.
local _, game = ...
local Engine = {}
game.Starswarm = Engine

local sqrt, min, max, floor, random = math.sqrt, math.min, math.max, math.floor, math.random
local cos, sin, pi = math.cos, math.sin, math.pi

Engine.WIDTH, Engine.HEIGHT = 560, 380
Engine.LENGTH = 180       -- seconds to survive
Engine.PLAYER_R = 11
Engine.MOON_ORBIT = 58
local MAX_STEP = 0.05     -- a slow frame slows the game instead of skipping through walls
local MAX_ENEMIES = 90    -- what the window draws and the client moves without a hitch
local MAX_GEMS = 80
local SPAWN_CLEAR = 150   -- no enemy appears nearer than this
local BOLT_SPEED, BOLT_R, MOON_R = 380, 5, 9
local HURT_REST = 0.5     -- seconds without damage after a hit
local PICK_REST = 0.8     -- and after an upgrade is picked

local ENEMIES = {
	bat = { r = 9, hp = 1, speed = 88, damage = 8, xp = 1 },
	ghoul = { r = 12, hp = 3, speed = 58, damage = 12, xp = 2 },
	brute = { r = 19, hp = 16, speed = 40, damage = 22, xp = 8 },
}
Engine.ENEMIES = ENEMIES

-- The upgrades, with how often each can be taken. The bolt starts at rank 1.
local UPGRADES = {
	{ id = "bolt", max = 6 },
	{ id = "moons", max = 5 },
	{ id = "nova", max = 5 },
	{ id = "speed", max = 4 },
	{ id = "magnet", max = 3 },
	{ id = "health", max = 4 },
}
Engine.UPGRADES = UPGRADES

function Engine.XPNeeded(level) return 3 + level * 3 end
function Engine.MaxHP(run) return 100 + 25 * run.ranks.health end
function Engine.NovaRadius(run) return 60 + 14 * run.ranks.nova end

function Engine.New()
	local run = {
		time = 0, kills = 0, level = 1, xp = 0, hp = 100,
		x = Engine.WIDTH / 2, y = Engine.HEIGHT / 2,
		ranks = {}, enemies = {}, bolts = {}, gems = {},
		spawnIn = 0.5, boltIn = 0.3, novaIn = 1, moonAngle = 0, rest = 0,
		paused = true, over = false, won = false,
	}
	for _, u in ipairs(UPGRADES) do run.ranks[u.id] = 0 end
	run.ranks.bolt = 1
	return run
end

local function number(v) return type(v) == "number" and v == v and v > -1e9 and v < 1e9 end

-- Is this a run this version can go on with? (A saved file may be edited, cut short or a later version's.)
function Engine.Valid(run)
	if type(run) ~= "table" then return false end
	for _, key in ipairs({ "time", "kills", "level", "xp", "hp", "x", "y", "spawnIn", "boltIn", "novaIn", "moonAngle", "rest" }) do
		if not number(run[key]) then return false end
	end
	if type(run.ranks) ~= "table" then return false end
	local known = {}
	for _, u in ipairs(UPGRADES) do
		local rank = run.ranks[u.id]
		if not number(rank) or rank < 0 or rank > u.max or rank ~= floor(rank) then return false end
		known[u.id] = true
	end
	for _, list in ipairs({ "enemies", "bolts", "gems" }) do
		if type(run[list]) ~= "table" then return false end
		for _, thing in ipairs(run[list]) do
			if type(thing) ~= "table" or not number(thing.x) or not number(thing.y) then return false end
		end
	end
	for _, e in ipairs(run.enemies) do
		if not ENEMIES[e.kind] or not number(e.hp) or not number(e.moonRest) then return false end
	end
	for _, b in ipairs(run.bolts) do
		if not number(b.dx) or not number(b.dy) then return false end
	end
	for _, g in ipairs(run.gems) do
		if not number(g.xp) then return false end
	end
	if run.choices ~= nil then
		if type(run.choices) ~= "table" or #run.choices == 0 then return false end
		for _, id in ipairs(run.choices) do
			if not known[id] then return false end
		end
	end
	return true
end

-- The order within these lists means nothing: the last one fills the gap.
local function drop(list, i)
	list[i] = list[#list]
	list[#list] = nil
end

local function spawn(run)
	if #run.enemies >= MAX_ENEMIES then return end
	local kind, roll = "bat", random()
	if run.time > 60 and roll < 0.08 + run.time / 2000 then
		kind = "brute"
	elseif run.time > 20 and roll < 0.55 then
		kind = "ghoul"
	end
	local w, h = Engine.WIDTH, Engine.HEIGHT
	local x, y
	if random() < w / (w + h) then
		x, y = random() * w, random(2) == 1 and 0 or h
	else
		x, y = random(2) == 1 and 0 or w, random() * h
	end
	if (x - run.x) ^ 2 + (y - run.y) ^ 2 < SPAWN_CLEAR ^ 2 then
		x, y = w - x, h - y
		-- The player stands in the middle of a short side: the corner farthest off is always clear.
		if (x - run.x) ^ 2 + (y - run.y) ^ 2 < SPAWN_CLEAR ^ 2 then
			x, y = run.x < w / 2 and w or 0, run.y < h / 2 and h or 0
		end
	end
	run.enemies[#run.enemies + 1] = {
		kind = kind, x = x, y = y, moonRest = 0,
		hp = ENEMIES[kind].hp * (1 + run.time / 75),
	}
end

local function hit(run, i, damage)
	local e = run.enemies[i]
	e.hp = e.hp - damage
	e.flash = 0.08
	if e.hp > 0 then return end
	run.kills = run.kills + 1
	local xp = ENEMIES[e.kind].xp
	if #run.gems < MAX_GEMS then
		run.gems[#run.gems + 1] = { x = e.x, y = e.y, xp = xp }
	else
		local g = run.gems[random(#run.gems)]
		g.xp = g.xp + xp
	end
	drop(run.enemies, i)
end

local function movePlayer(run, dt, dx, dy)
	local length = sqrt(dx * dx + dy * dy)
	if length == 0 then return end
	local step = (150 + 22 * run.ranks.speed) * dt / length
	local r = Engine.PLAYER_R
	run.x = max(r, min(Engine.WIDTH - r, run.x + dx * step))
	run.y = max(r, min(Engine.HEIGHT - r, run.y + dy * step))
end

local function moveEnemies(run, dt)
	local list = run.enemies
	for _, e in ipairs(list) do
		local dx, dy = run.x - e.x, run.y - e.y
		local far = sqrt(dx * dx + dy * dy)
		if far > 1 then
			local step = ENEMIES[e.kind].speed * dt / far
			e.x, e.y = e.x + dx * step, e.y + dy * step
		end
		e.moonRest = max(0, e.moonRest - dt)
		if e.flash then
			e.flash = e.flash - dt
			if e.flash <= 0 then e.flash = nil end
		end
	end
	-- Kept apart, so a swarm surrounds the player instead of stacking into one.
	for i = 1, #list - 1 do
		local a = list[i]
		local ar = ENEMIES[a.kind].r
		for j = i + 1, #list do
			local b = list[j]
			local reach = (ar + ENEMIES[b.kind].r) * 0.85
			local dx, dy = b.x - a.x, b.y - a.y
			if dx < reach and dx > -reach and dy < reach and dy > -reach then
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

local function fireBolts(run, dt)
	run.boltIn = run.boltIn - dt
	if run.boltIn > 0 then return end
	local best, target
	for _, e in ipairs(run.enemies) do
		local far = (e.x - run.x) ^ 2 + (e.y - run.y) ^ 2
		if not best or far < best then best, target = far, e end
	end
	if not target then run.boltIn = 0; return end
	local rank = run.ranks.bolt
	run.boltIn = 0.62 - 0.05 * rank
	local far = max(1, sqrt(best))
	local dx, dy = (target.x - run.x) / far, (target.y - run.y) / far
	-- A second bolt at rank 3, a third at rank 5, fanned about the target.
	local count = 1 + floor((rank - 1) / 2)
	for n = 1, count do
		local turn = (n - (count + 1) / 2) * 0.16
		local c, s = cos(turn), sin(turn)
		run.bolts[#run.bolts + 1] = { x = run.x, y = run.y, dx = dx * c - dy * s, dy = dx * s + dy * c }
	end
end

local function moveBolts(run, dt)
	local damage = 1 + 0.5 * run.ranks.bolt
	for i = #run.bolts, 1, -1 do
		local b = run.bolts[i]
		b.x, b.y = b.x + b.dx * BOLT_SPEED * dt, b.y + b.dy * BOLT_SPEED * dt
		local gone = b.x < 0 or b.y < 0 or b.x > Engine.WIDTH or b.y > Engine.HEIGHT
		if not gone then
			for j, e in ipairs(run.enemies) do
				local reach = ENEMIES[e.kind].r + BOLT_R
				if (e.x - b.x) ^ 2 + (e.y - b.y) ^ 2 < reach * reach then
					hit(run, j, damage)
					gone = true
					break
				end
			end
		end
		if gone then drop(run.bolts, i) end
	end
end

-- The moons, as x, y pairs called back one by one.
function Engine.EachMoon(run, fn)
	local count = run.ranks.moons
	for n = 1, count do
		local angle = run.moonAngle + n * 2 * pi / count
		fn(run.x + cos(angle) * Engine.MOON_ORBIT, run.y + sin(angle) * Engine.MOON_ORBIT, n)
	end
end

local function moons(run, dt)
	if run.ranks.moons == 0 then return end
	run.moonAngle = (run.moonAngle + 3.2 * dt) % (2 * pi)
	Engine.EachMoon(run, function(x, y)
		for i = #run.enemies, 1, -1 do
			local e = run.enemies[i]
			local reach = ENEMIES[e.kind].r + MOON_R
			if e.moonRest == 0 and (e.x - x) ^ 2 + (e.y - y) ^ 2 < reach * reach then
				e.moonRest = 0.35
				hit(run, i, 1.5 + 0.5 * run.ranks.moons)
			end
		end
	end)
end

local function nova(run, dt)
	if run.novaShown then
		run.novaShown = run.novaShown + dt * 4
		if run.novaShown >= 1 then run.novaShown = nil end
	end
	local rank = run.ranks.nova
	if rank == 0 then return end
	run.novaIn = run.novaIn - dt
	if run.novaIn > 0 then return end
	run.novaIn = 2.6 - 0.2 * rank
	run.novaShown = 0
	local radius = Engine.NovaRadius(run)
	for i = #run.enemies, 1, -1 do
		local e = run.enemies[i]
		local reach = radius + ENEMIES[e.kind].r
		if (e.x - run.x) ^ 2 + (e.y - run.y) ^ 2 < reach * reach then hit(run, i, 1.5 + rank) end
	end
end

local function touch(run, dt)
	run.rest = max(0, run.rest - dt)
	if run.rest > 0 then return end
	local worst = 0
	for _, e in ipairs(run.enemies) do
		local kind = ENEMIES[e.kind]
		local reach = kind.r + Engine.PLAYER_R - 3
		if kind.damage > worst and (e.x - run.x) ^ 2 + (e.y - run.y) ^ 2 < reach * reach then worst = kind.damage end
	end
	if worst == 0 then return end
	run.hp = run.hp - worst
	run.rest = HURT_REST
	if run.hp <= 0 then run.hp, run.over = 0, true end
end

-- Three different upgrades that still have a rank to give; fewer, or none, when most are full.
local function offer(run)
	local open = {}
	for _, u in ipairs(UPGRADES) do
		if run.ranks[u.id] < u.max then open[#open + 1] = u.id end
	end
	local choices = {}
	while #choices < 3 and #open > 0 do
		choices[#choices + 1] = table.remove(open, random(#open))
	end
	return choices[1] and choices or nil
end

local function levelUp(run)
	while not run.choices and run.xp >= Engine.XPNeeded(run.level) do
		run.xp = run.xp - Engine.XPNeeded(run.level)
		run.level = run.level + 1
		run.choices = offer(run)
	end
end

local function gems(run, dt)
	local pull = 45 + 35 * run.ranks.magnet
	for i = #run.gems, 1, -1 do
		local g = run.gems[i]
		local dx, dy = run.x - g.x, run.y - g.y
		local far = sqrt(dx * dx + dy * dy)
		if far < Engine.PLAYER_R + 6 then
			run.xp = run.xp + g.xp
			drop(run.gems, i)
		elseif far < pull then
			local step = min(far, 320 * dt) / far
			g.x, g.y = g.x + dx * step, g.y + dy * step
		end
	end
end

-- One frame: dx, dy the way the player holds (-1, 0, 1 each). True while the run is being played.
function Engine.Tick(run, dt, dx, dy)
	if run.paused or run.over or run.choices then return false end
	dt = min(dt, MAX_STEP)
	run.time = run.time + dt
	if run.time >= Engine.LENGTH then
		run.time, run.over, run.won = Engine.LENGTH, true, true
		return true
	end
	run.spawnIn = run.spawnIn - dt
	if run.spawnIn <= 0 then
		spawn(run)
		run.spawnIn = max(0.16, 0.85 - run.time / 210)
	end
	movePlayer(run, dt, dx, dy)
	moveEnemies(run, dt)
	fireBolts(run, dt)
	moveBolts(run, dt)
	moons(run, dt)
	nova(run, dt)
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
	if id == "health" then run.hp = min(Engine.MaxHP(run), run.hp + 50) end
	run.rest = PICK_REST
	levelUp(run)
	return true
end
