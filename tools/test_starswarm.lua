-- Plays Starswarm's rules outside WoW: lua5.1 tools/test_starswarm.lua [runs] (from the repository's root).
-- The computer player also shows how the classes compare, level by level.
Polestar = { L = setmetatable({}, { __index = function(_, key) return key end }) }
local game = {}
for _, file in ipairs({ "Classes", "Engine" }) do
	assert(loadfile("games/starswarm/" .. file .. ".lua"))("Polestar_Arcade", game)
end
local E, Spells, Levels = game.Starswarm, game.StarswarmSpells, game.StarswarmLevels
local RUNS = tonumber((...)) or 30
local DT = 1 / 30

-- Goes for gems, and keeps the distance its class fights at; steps out of a boss's line.
local KEEP = { mage = 105, warrior = 50 }
local function steer(run)
	local x, y = 0, 0
	local keep = KEEP[run.class]
	for _, e in ipairs(run.enemies) do
		local dx, dy = run.x - e.x, run.y - e.y
		local kind = E.ENEMIES[e.kind]
		local far = math.max(1, math.sqrt(dx * dx + dy * dy) - kind.r)
		if far < keep then x, y = x + dx / far * 40 / far, y + dy / far * 40 / far end
		if e.mode == "aim" or e.mode == "swoop" then
			local side = dx * -e.dy + dy * e.dx
			local way = side >= 0 and 1 or -1
			if math.abs(side) < 60 then x, y = x + -e.dy * way * 4, y + e.dx * way * 4 end
		end
	end
	x = x + 30 / run.x - 30 / (E.WIDTH - run.x)
	y = y + 30 / run.y - 30 / (E.HEIGHT - run.y)
	local goal, best
	for _, g in ipairs(run.gems) do
		local far = (g.x - run.x) ^ 2 + (g.y - run.y) ^ 2
		if not best or far < best then best, goal = far, g end
	end
	-- Nothing to pick up: a Warrior goes to the fight.
	if not goal and run.class == "warrior" then goal = run.enemies[1] end
	if goal then
		local far = math.sqrt((goal.x - run.x) ^ 2 + (goal.y - run.y) ^ 2) + 1
		x, y = x + (goal.x - run.x) / far * 0.8, y + (goal.y - run.y) / far * 0.8
	end
	local function way(v) return v > 0.25 and 1 or v < -0.25 and -1 or 0 end
	return way(x), way(y)
end
local function still() return 0, 0 end

local BEATEN = { giantbat = true }
local function play(class, level, seed, move)
	math.randomseed(seed)
	local run, most = E.New(class, level, level == "endless" and BEATEN or {}), 0
	run.paused = false
	while not run.over and run.time < 900 do
		if run.choices then
			local seen = {}
			for _, id in ipairs(run.choices) do
				assert(not seen[id] and run.ranks[id] < E.MaxRank(id), "a bad upgrade offered")
				seen[id] = true
			end
			assert(E.Choose(run, math.random(#run.choices)))
		else
			assert(E.Tick(run, DT, move(run)))
		end
		assert(run.x >= E.PLAYER_R and run.x <= E.WIDTH - E.PLAYER_R and run.y >= E.PLAYER_R and run.y <= E.HEIGHT - E.PLAYER_R, "the player left the arena")
		assert(run.hp <= E.MaxHP(run) and run.shield <= E.MaxShield(run))
		most = math.max(most, #run.enemies)
	end
	assert(E.Valid(run))
	return run, most
end

local function fresh(class) local run = E.New(class or "mage", 1, {}); run.paused = false; return run end
local function enemy(run, kind, x, y, hp)
	local e = { kind = kind, x = x, y = y, hp = hp, full = hp, slow = 0, frozen = 0, bladeRest = 0, markLeft = 0, markIn = 0 }
	run.enemies[#run.enemies + 1] = e
	return e
end

-- Every class fills in the whole card, and every level names what exists.
for _, class in ipairs(game.StarswarmClasses) do
	assert(Spells[class.starter] and not Spells[class.starter].boss and class.armor.note and class.swift.note and class.feel)
	for _, id in ipairs(class.spells) do assert(Spells[id] and Spells[id].note, id) end
end
for _, level in pairs(Levels) do
	for _, s in ipairs(level.swarm) do assert(E.ENEMIES[s[1]]) end
	assert(not level.boss or E.ENEMIES[level.boss].boss)
end

-- Paused or choosing: nothing moves. One very long frame is one short step.
local run = E.New("mage", 1, {})
assert(not E.Tick(run, DT, 1, 0) and run.time == 0)
run.paused, run.choices = false, { "fireball" }
assert(not E.Tick(run, DT, 1, 0) and not E.Choose(run, 2) and E.Choose(run, 1) and run.ranks.fireball == 2)
E.Tick(run, 30, 0, 0)
assert(run.time < 0.1)

-- A level begins with one spell; a boss's spell joins the picks once it is beaten.
for class, id in pairs({ mage = "blizzard", warrior = "rend" }) do
	local before, after, had = E.New(class, 1, {}), E.New(class, 1, BEATEN), 0
	assert(before.ranks[id] == nil and after.ranks[id] == 0)
	for spell, rank in pairs(after.ranks) do had = had + rank end
	assert(had == 1)
end

-- Frost Nova freezes, Thunder Clap slows, and a boss can't be frozen in place.
run = fresh("mage"); run.ranks.fireball, run.ranks.frostnova, run.castIn.frostnova = 0, 1, 0
local ghoul, bat = enemy(run, "ghoul", run.x + 60, run.y, 50), enemy(run, "giantbat", run.x - 100, run.y, 500)
bat.mode, bat.modeIn, bat.dx, bat.dy = "chase", 9, 0, 0
E.Tick(run, DT, 0, 0)
assert(ghoul.frozen > 0 and ghoul.hp < 50)
local gx, bx = ghoul.x, bat.x
E.Tick(run, DT, 0, 0)
assert(ghoul.x == gx and bat.x ~= bx)
run = fresh("warrior"); run.ranks.thunderclap, run.castIn.thunderclap = 1, 0
ghoul = enemy(run, "ghoul", run.x + 60, run.y, 50)
E.Tick(run, DT, 0, 0)
assert(ghoul.slow > 0 and ghoul.frozen == 0)

-- Cleave hits its side only, Rend bleeds, Whirlwind's blades stop again.
run = fresh("warrior"); run.castIn.cleave = 0
local front, back = enemy(run, "ghoul", run.x + 40, run.y, 50), enemy(run, "ghoul", run.x - 60, run.y, 50)
E.Tick(run, DT, 0, 0)
assert(front.hp < 50 and back.hp == 50)
run = E.New("warrior", 1, BEATEN); run.paused = false
run.ranks.cleave, run.ranks.rend, run.ranks.whirlwind, run.castIn.rend, run.castIn.whirlwind = 0, 1, 1, 0, 0
ghoul = enemy(run, "ghoul", run.x + 100, run.y, 500)
E.Tick(run, DT, 0, 0)
assert(ghoul.markLeft > 0 and ghoul.hp < 500 and run.spinLeft > 0)
local blades = 0
E.EachBlade(run, function() blades = blades + 1 end)
assert(blades == 2)

-- The shield takes the hit first, slows the one that hit, and comes back; Blink makes the rest longer.
run = fresh("mage"); run.ranks.fireball, run.ranks.armor, run.ranks.swift, run.shield = 0, 1, 1, 20
ghoul = enemy(run, "ghoul", run.x, run.y, 50)
E.Tick(run, DT, 0, 0)
assert(run.hp == 70 and run.shield == 8 and ghoul.slow > 0 and run.rest == 1.5)
run.enemies, run.spawnIn = {}, 99
for _ = 1, 8.1 / DT do E.Tick(run, DT, 0, 0) end
assert(run.shield == 20)

-- Bloodthirst heals by kills; Berserker Rage quickens in a crowd.
run = fresh("warrior"); run.ranks.armor, run.ranks.swift, run.hp, run.castIn.cleave = 1, 1, 50, 0
local alone = E.Speed(run)
enemy(run, "bat", run.x + 40, run.y, 1); enemy(run, "bat", run.x + 42, run.y + 10, 1)
assert(E.Speed(run) > alone)
E.Tick(run, DT, 0, 0)
assert(run.kills == 2 and run.hp == 50.5)

-- Every upgrade taken: a rank gives nothing to pick, and the game goes on.
run = fresh()
for id in pairs(run.ranks) do run.ranks[id] = E.MaxRank(id) end
run.xp = 1000
E.Tick(run, DT, 0, 0)
assert(run.rank > 2 and not run.choices)

-- A save that makes no sense, or the first version's, is turned down.
assert(E.Valid(E.New("mage", 1, {})) and E.Valid(E.New("warrior", "endless", BEATEN)) and not E.Valid(nil) and not E.Valid({}))
for i, spoil in ipairs({
	function(r) r.hp = "full" end,
	function(r) r.x = 0 / 0 end,
	function(r) r.class = "bard" end,
	function(r) r.level = 44 end,
	function(r) r.ranks.frostnova = 99 end,
	function(r) r.ranks.cleave = 1 end,
	function(r) r.castIn = {} end,
	function(r) enemy(r, "dragon", 1, 1, 1) end,
	function(r) enemy(r, "giantbat", 1, 1, 1) end,
	function(r) r.shots[1] = { x = 1, y = 1, spell = "fireball" } end,
	function(r) r.zones[1] = { x = 1, y = 1, left = 1, tickIn = 1, spell = "blizzard" } end,
	function(r) r.choices = { "wings" } end,
}) do
	local r = E.New("mage", 1, {})
	spoil(r)
	assert(not E.Valid(r), "spoiled save " .. i .. " accepted")
end

-- Whole runs.
local started, frames = os.clock(), 0
local function average(class, level, move)
	local sum = { time = 0, won = 0, kills = 0, rank = 0, most = 0 }
	for seed = 1, RUNS do
		local r, most = play(class, level, seed, move)
		sum.time, sum.won, sum.kills, sum.rank = sum.time + r.time, sum.won + (r.won and 1 or 0), sum.kills + r.kills, sum.rank + r.rank
		sum.most = math.max(sum.most, most)
		frames = frames + r.time / DT
	end
	print(("%-8s %-8s%s %4.0f s  %3.0f%% won  %4.0f kills  %4.1f picks  at most %d enemies"):format(class, level, move == still and " still" or "      ",
		sum.time / RUNS, sum.won / RUNS * 100, sum.kills / RUNS, sum.rank / RUNS - 1, sum.most))
	return sum.won / RUNS, sum.time / RUNS
end
for _, class in ipairs(game.StarswarmClasses) do
	for level = 1, #Levels do average(class.id, level, steer) end
	average(class.id, "endless", steer)
	assert(average(class.id, 3, still) < 0.2, "level 3 won without moving")
end
print(("%.3f ms a frame"):format((os.clock() - started) * 1000 / frames))
print("ok")
