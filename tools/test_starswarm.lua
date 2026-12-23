-- Plays Starswarm's rules outside WoW: lua5.1 tools/test_starswarm.lua [runs] (from the repository's root).
-- First it checks every entry of classes/ and dungeons/ and says what is wrong with it; then the
-- rules; then a computer player shows how the classes compare, dungeon by dungeon.
local game = dofile("tools/starswarm_load.lua")
local E, Spells, Dungeons = game.Starswarm, game.StarswarmSpells, game.StarswarmDungeons
local Playable = {}
for _, class in ipairs(game.StarswarmClasses) do
	if not class.soon then Playable[#Playable + 1] = class end
end
local RUNS = tonumber((...)) or 20
local DT = 1 / 30

-- Goes for gems, and keeps the distance its class fights at; steps out of a boss's line.
local KEEP = { mage = 105, warrior = 50, shaman = 85 }
local function steer(run)
	local x, y = 0, 0
	local keep = KEEP[run.class]
	for _, e in ipairs(run.enemies) do
		local dx, dy = run.x - e.x, run.y - e.y
		local kind = E.ENEMIES[e.kind]
		local far = math.max(1, math.sqrt(dx * dx + dy * dy) - kind.r)
		if far < keep then x, y = x + dx / far * 40 / far, y + dy / far * 40 / far end
		local move = kind.moves and kind.moves[e.move]
		if move and move.kind == "slam" and e.mode == "aim" and far < move.size then x, y = x + dx / far * 4, y + dy / far * 4 end
		if move and move.kind == "swoop" and e.mode ~= "chase" then
			local side = dx * -e.dy + dy * e.dx
			local way = side >= 0 and 1 or -1
			if math.abs(side) < 60 then x, y = x + -e.dy * way * 4, y + e.dx * way * 4 end
		end
	end
	-- Out of the way of what is shot at it.
	for _, b in ipairs(run.bolts) do
		local dx, dy = run.x - b.x, run.y - b.y
		local side, ahead = dx * -b.dy + dy * b.dx, dx * b.dx + dy * b.dy
		if ahead > 0 and ahead < 110 and math.abs(side) < 24 then
			local way = side >= 0 and 1 or -1
			x, y = x - b.dy * way * 3, y + b.dx * way * 3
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

-- One life: ends with a death or the boss.
local function live(run, move)
	local most = 0
	run.paused = false
	while not run.over and run.total < 2400 do
		if run.choices then
			local seen = {}
			for _, id in ipairs(run.choices) do
				assert(not seen[id] and run.ranks[id] < E.MaxRank(id), "a bad upgrade offered")
				seen[id] = true
			end
			-- As a player does: mostly on with what it has, spells first.
			local best, pick
			for n, id in ipairs(run.choices) do
				local score = run.ranks[id] + (Spells[id] and 1.5 or 0) + math.random() * 3
				if not best or score > best then best, pick = score, n end
			end
			assert(E.Choose(run, pick))
			assert(E.Spells(run) <= E.MAX_SPELLS, "too many spells")
		else
			run.paused = false
			assert(E.Tick(run, DT, move(run)))
		end
		assert(run.x >= E.PLAYER_R and run.x <= E.WIDTH - E.PLAYER_R and run.y >= E.PLAYER_R and run.y <= E.HEIGHT - E.PLAYER_R, "the player left the arena")
		assert(run.hp <= E.MaxHP(run) and run.shield <= E.MaxShield(run))
		most = math.max(most, #run.enemies)
	end
	assert(E.Valid(run))
	return most
end

-- Every dungeon before this one, cleared.
local function before(dungeon)
	local cleared = {}
	for _, d in ipairs(Dungeons) do
		if d.id == dungeon then return cleared end
		cleared[d.id] = true
	end
	return cleared
end

local function fresh(class, dungeon)
	local run = E.New(class or "mage", dungeon or "roost", before(dungeon or "roost"))
	run.paused = false
	return run
end
local function enemy(run, kind, x, y, hp)
	local e = { kind = kind, x = x, y = y, hp = hp, full = hp, slow = 0, frozen = 0, bladeRest = 0, markLeft = 0, markIn = 0 }
	if E.ENEMIES[kind] and E.ENEMIES[kind].moves then e.mode, e.modeIn, e.move, e.dx, e.dy = "chase", 99, 1, 0, 0 end
	run.enemies[#run.enemies + 1] = e
	return e
end

---------------------------------------------------------------------------
-- The entries of classes/ and dungeons/
---------------------------------------------------------------------------

local wrong = {}
local function check(ok, where, ...)
	if not ok then wrong[#wrong + 1] = where .. ": " .. string.format(...) end
	return ok
end
-- Every field there and of its type; `one` lists the values a field may have.
local function fields(where, entry, types, one)
	for field, kind in pairs(types) do
		local optional = kind:sub(-1) == "?"
		local value = entry[field]
		if not (optional and value == nil) then
			check(type(value) == kind:gsub("%?", ""), where, "%s should be a %s, not %s", field, (kind:gsub("%?", "")), type(value))
		end
	end
	for field in pairs(entry) do check(types[field], where, "nothing reads a field called %s", tostring(field)) end
	for field, values in pairs(one or {}) do
		check((" " .. values .. " "):find(" " .. tostring(entry[field]) .. " ", 1, true), where, "%s is %s, but can be: %s", field, tostring(entry[field]), values)
	end
end
local function sprite(where, look)
	local file = io.open("games/starswarm/Media/" .. tostring(look) .. ".tga", "rb")
	if check(file, where, "there is no Media/%s.tga", tostring(look)) then file:close() end
end
local BODY = { name = "string", look = "string", size = "number", color = "table", r = "number", health = "number", speed = "number", damage = "number" }
local function with(more)
	local all = {}
	for k, v in pairs(BODY) do all[k] = v end
	for k, v in pairs(more) do all[k] = v end
	return all
end

for id, mob in pairs(game.StarswarmMobs) do
	local where = "mob " .. id
	fields(where, mob, with({ xp = "number", shoot = "table?" }))
	if mob.shoot then fields(where .. ", shoot", mob.shoot, { range = "number", every = "number", aim = "number", speed = "number", damage = "number", size = "number" }) end
	sprite(where, mob.look)
	check(not game.StarswarmBosses[id], where, "a boss has the same id")
end
local NEEDS = { swoop = { "speed" }, slam = { "size", "damage" }, call = { "mob", "count" } }
for id, boss in pairs(game.StarswarmBosses) do
	local where = "boss " .. id
	fields(where, boss, with({ chase = "number", moves = "table" }))
	sprite(where, boss.look)
	check(boss.moves and boss.moves[1], where, "needs at least one move")
	for i, move in ipairs(boss.moves or {}) do
		local at = where .. ", move " .. i
		fields(at, move, { kind = "string", aim = "number", speed = "number?", size = "number?", damage = "number?", mob = "string?", count = "number?" }, { kind = "swoop slam call" })
		for _, field in ipairs(NEEDS[move.kind] or {}) do check(move[field], at, "a %s needs %s", move.kind, field) end
		check(not move.mob or game.StarswarmMobs[move.mob], at, "there is no mob %s", tostring(move.mob))
	end
end
check(#Dungeons <= 6, "dungeons", "the dungeon screen has room for six dungeons, the endless one included")
for i, d in ipairs(Dungeons) do
	local where = "dungeon " .. tostring(d.id or i)
	fields(where, d, { id = "string", name = "string", level = "number", floors = "table", boss = "string?", endless = "boolean?" })
	check(E.DUNGEONS[d.id] == d, where, "another dungeon has the same id")
	check(d.endless and not d.boss or game.StarswarmBosses[d.boss], where, "there is no boss %s", tostring(d.boss))
	check(d.floors and d.floors[1] and (not d.endless or #d.floors == 1), where, "needs a floor (an endless one: exactly one)")
	for n, floor in ipairs(d.floors or {}) do
		local at = where .. ", floor " .. n
		fields(at, floor, { seconds = "number", tough = "table", every = "table", mobs = "table" })
		check(floor.tough and #floor.tough == 2 and floor.every and #floor.every == 2, at, "tough and every each need two numbers")
		check(floor.mobs and floor.mobs[1] and not floor.mobs[1].after, at, "the first mob must come from second 0 (no `after`)")
		for _, m in ipairs(floor.mobs or {}) do
			fields(at .. ", mob " .. tostring(m.mob), m, { mob = "string", weight = "number", after = "number?" })
			check(game.StarswarmMobs[m.mob], at, "there is no mob %s", tostring(m.mob))
		end
	end
end
local ALWAYS = { ring = "self", orbit = "self", zone = "crowd", mark = "nearest toughest" }
local NAME = 16 -- letters: what fits a pick's card
local EXTRA = { burst = "shot", follow = "shot", pierce = "shot", finisher = "strike", jump = "strike", blast = "totem" }
local DOES = { reseek = "shot", echo = "ring totem", round = "fan", again = "strike", rupture = "mark" }
local STATES, REACTIONS = table.concat(E.STATES, " "), "explode double heal freeze spread"
for id, spell in pairs(Spells) do
	local where = "spell " .. id
	fields(where, spell, { id = "string", name = "string", icon = "string", color = "table", note = "string", unlock = "string?", shape = "string", aim = "string", extra = "string?",
		brings = "string?", slow = "number?", grow = "table?",
		damage = "number", every = "number", size = "number?", speed = "number?", beat = "number?", look = "string?", arc = "number?", lasts = "number?", count = "number?", more = "number?", mastery = "table" },
		{ shape = "shot fan ring zone orbit mark strike totem", aim = "nearest toughest weakest crowd move self", extra = "nil burst follow pierce finisher jump blast", brings = "nil " .. STATES })
	check(#tostring(spell.name) <= NAME, where, "the name is longer than the %d letters that fit", NAME)
	check(not ALWAYS[spell.shape] or ALWAYS[spell.shape]:find(spell.aim, 1, true), where, "a %s can only aim at %s", spell.shape, tostring(ALWAYS[spell.shape]))
	check(spell.aim ~= "move" or spell.shape == "fan", where, "only a fan can aim the way the player moves")
	check(not EXTRA[spell.extra] or EXTRA[spell.extra] == spell.shape, where, "%s does nothing on a %s", tostring(spell.extra), spell.shape)
	check(spell.size or spell.shape == "shot" and spell.extra ~= "burst" and spell.extra ~= "pierce", where, "needs size")
	check(spell.shape ~= "shot" or spell.speed, where, "a shot needs speed")
	check(spell.shape ~= "totem" or spell.extra == "blast" and spell.aim == "self" or spell.beat and spell.speed and spell.aim == "nearest", where, "a totem needs aim = \"nearest\", beat and speed, or extra = \"blast\" and aim = \"self\"")
	check(spell.extra ~= "jump" or spell.count, where, "jump needs count")
	if spell.look then sprite(where, spell.look) end
	check(spell.shape ~= "fan" or spell.arc, where, "a fan needs arc")
	check(spell.shape ~= "mark" or spell.brings == "bleeding" or spell.brings == "burning", where, "a mark brings bleeding or burning")
	check((spell.brings == "slowed") == (spell.slow ~= nil), where, "slow goes with brings = \"slowed\"")
	local brief = spell.shape == "ring" or spell.shape == "fan"
	check(not (({ zone = true, orbit = true, mark = true, totem = true })[spell.shape] or brief and spell.brings) or spell.lasts, where, "needs lasts")
	check(not (brief and spell.lasts) or spell.brings, where, "lasts, but it brings nothing that could")
	if spell.grow then fields(where .. ", grow", spell.grow, { damage = "number?", every = "number?", size = "number?" }) end
	local mastery = spell.mastery or {}
	fields(where .. ", mastery", mastery, { name = "string", note = "string", size = "number?", lasts = "number?", count = "number?", does = "string?",
		brings = "string?", chance = "number?", slow = "number?", with = "table?" }, { brings = "nil " .. STATES })
	if mastery.does then
		local on = check(DOES[mastery.does], where, "mastery: does is %s, which nothing knows", tostring(mastery.does)) and DOES[mastery.does]
		check(not on or on:find(spell.shape, 1, true), where, "mastery: %s is for a %s", mastery.does, tostring(on))
	end
	check((mastery.brings == "slowed") == (mastery.slow ~= nil), where, "mastery: slow goes with brings = \"slowed\"")
	for state, reaction in pairs(mastery.with or {}) do
		check((" " .. STATES .. " "):find(" " .. tostring(state) .. " ", 1, true), where, "mastery: with names %s, but the states are: %s", tostring(state), STATES)
		check((" " .. REACTIONS .. " "):find(" " .. tostring(reaction) .. " ", 1, true), where, "mastery: with has %s, but the reactions are: %s", tostring(reaction), REACTIONS)
		check(reaction ~= "spread" or state == "bleeding" or state == "burning", where, "mastery: only bleeding and burning spread")
	end
	check(mastery.does or mastery.size or mastery.lasts or mastery.count or mastery.brings, where, "the mastery does nothing without another spell")
	check(not mastery.size or spell.size, where, "mastery: size, but the spell has none")
	check(not mastery.lasts or spell.lasts, where, "mastery: lasts, but the spell has none")
	check(not spell.unlock or E.DUNGEONS[spell.unlock], where, "unlock: there is no dungeon %s", tostring(spell.unlock))
end
for _, class in ipairs(game.StarswarmClasses) do
	if class.soon then
		fields("class " .. tostring(class.id), class, { id = "string", name = "string", icon = "string", color = "table", soon = "boolean", spells = "table" })
	end
end
check(#game.StarswarmClasses <= 9, "classes", "the class screen has room for nine")
for _, class in ipairs(Playable) do
	local where, teaches = "class " .. tostring(class.id), {}
	fields(where, class, { id = "string", name = "string", icon = "string", color = "table", health = "number", feel = "string", starter = "string", spells = "table", armor = "table", swift = "table" })
	fields(where .. ", armor", class.armor, { kind = "string", name = "string", icon = "string", note = "string", slow = "number?" }, { kind = "shield leech totem" })
	check((class.armor.kind == "shield") == (class.armor.slow ~= nil), where, "armor: a shield, and only a shield, needs slow")
	fields(where .. ", swift", class.swift, { kind = "string", name = "string", icon = "string", note = "string" }, { kind = "blink rage wolf" })
	check(#class.armor.name <= NAME and #class.swift.name <= NAME, where, "the name of armor or swift is longer than the %d letters that fit", NAME)
	check(#class.spells <= 8, where, "there is room for eight spells")
	for _, id in ipairs(class.spells) do
		if Spells[id].unlock then teaches[Spells[id].unlock] = true end
	end
	check(Spells[class.starter] and not Spells[class.starter].unlock, where, "the first spell must be one without unlock")
	for _, d in ipairs(Dungeons) do check(d.endless or teaches[d.id], where, "no spell has unlock = \"%s\", so that boss teaches it nothing", tostring(d.id)) end

	-- Synergies: every spell has one, and none hangs on a single other pick.
	local from, reacts = {}, {}
	local function brings(state, id) from[state] = from[state] or {}; from[state][id] = true end
	if class.armor.slow then brings("slowed", "armor") end
	if class.armor.kind == "totem" then brings("wet", "armor") end
	for _, id in ipairs(class.spells) do
		local spell = Spells[id]
		if spell.brings then brings(spell.brings, id) end
		if spell.mastery.brings then brings(spell.mastery.brings, id) end
		for state, reaction in pairs(spell.mastery.with or {}) do
			reacts[state] = reacts[state] or {}
			reacts[state][id] = true
			if reaction == "freeze" then brings("frozen", id) end
		end
	end
	local function others(list, id)
		local n = 0
		for other in pairs(list or {}) do n = n + (other ~= id and 1 or 0) end
		return n
	end
	for _, id in ipairs(class.spells) do
		local links = 0
		for state in STATES:gmatch("%a+") do
			if from[state] and from[state][id] then links = links + others(reacts[state], id) end
			if reacts[state] and reacts[state][id] then
				local sources = others(from[state], id)
				links = links + sources
				check(sources >= 2, where, "%s reacts to %s, which %s", id, state, sources == 0 and "nothing else of this class brings" or "only one other thing brings, so that one is required")
			end
		end
		check(links > 0, where, "%s has no synergy: nothing reacts to what it brings, and it reacts to nothing", id)
	end
end
if wrong[1] then
	print(table.concat(wrong, "\n"))
	os.exit(1)
end

---------------------------------------------------------------------------
-- The rules
---------------------------------------------------------------------------

-- Paused or choosing: nothing moves. One very long frame is one short step.
local run = E.New("mage", "roost", {})
assert(not E.Tick(run, DT, 1, 0) and run.time == 0)
run.paused, run.choices = false, { "fireball" }
assert(not E.Tick(run, DT, 1, 0) and not E.Choose(run, 2) and E.Choose(run, 1) and run.ranks.fireball == 2)
E.Tick(run, 30, 0, 0)
assert(run.time < 0.1)

-- A dungeon begins with one spell; what a cleared one taught joins the picks, and is in the first of them.
for class, id in pairs({ mage = "blizzard", warrior = "rend", shaman = "watershield" }) do
	local none, one, had = E.New(class, "roost", {}), E.New(class, "crypt", { roost = 300 }, id), 0
	assert(none.ranks[id] == nil and one.ranks[id] == 0 and one.new == id and E.Valid(one))
	for _, rank in pairs(one.ranks) do had = had + rank end
	assert(had == 1)
	one.paused, one.xp = false, E.XPNeeded(1)
	E.Tick(one, DT, 0, 0)
	assert(one.choices[1] == id and not one.new)
end

-- Upgrades and the swarm go on from floor to floor; the boss comes after the last one, and ends it.
run = fresh("warrior"); run.ranks.cleave, run.ranks.whirlwind, run.time = 3, 2, 59.99
enemy(run, "ghoul", 5, 5, 500)
run.gems[1], run.hp = { x = 5, y = 300, xp = 3 }, 40
E.Tick(run, DT, 0, 0)
assert(run.floor == 2 and run.time == 0 and run.ranks.cleave == 3 and run.ranks.whirlwind == 2)
-- In between: the arena is empty, the gems left count, a little health is back, and it waits.
assert(run.paused and run.cleared and #run.enemies == 0 and #run.gems == 0 and run.xp == 3 and run.hp == 58 and run.healed == 18 and E.Valid(run))
run.paused = false
run.floor, run.time = 3, 59.99
E.Tick(run, DT, 0, 0)
assert(run.floor == 3 and run.bossCame and E.Boss(run).kind == "giantbat" and not run.over)
-- A death goes back to the player as the floor began, with half the health at least, and without the boss.
run.hp, run.over, run.ranks.cleave, run.rank, run.xp, run.kills = 0, true, 5, 9, 2, 80
assert(E.Valid(run))
E.Retry(run)
assert(run.floor == 3 and run.time == 0 and run.hp == 60 and run.ranks.cleave == 3 and run.rank == 1 and run.xp == 3 and run.kills == 0 and not run.over and not E.Boss(run) and E.Valid(run))
run.paused, run.time = false, 59.99
E.Tick(run, DT, 0, 0)
E.Boss(run).hp = 0
E.Tick(run, DT, 0, 0)
assert(run.over and run.won)

-- Each upgrade costs more than the last, and by more.
for rank = 2, 40 do assert(E.XPNeeded(rank) - E.XPNeeded(rank - 1) >= 3) end

-- The boss's other moves: a slam hits those near it, a call brings mobs.
for i, near in ipairs({ true, false }) do
	run = fresh("warrior", "crypt"); run.castIn.cleave, run.spawnIn = 99, 99
	local boss = enemy(run, "bonelord", 100, 190, 5000)
	run.x, run.y = near and 190 or 400, 190
	boss.mode, boss.modeIn, boss.move = "aim", 0.01, 2
	E.Tick(run, DT, 0, 0)
	assert(run.hp == (near and 90 or 120) and boss.mode == "chase", i)
	boss.mode, boss.modeIn, boss.move = "aim", 0.01, 1
	E.Tick(run, DT, 0, 0)
	assert(#run.enemies == 7 and E.Valid(run))
end

-- Every stat of every upgrade changes or stays between ranks, and at least one gets better.
for _, class in ipairs(Playable) do
	for id in pairs(E.New(class.id, "endless", before("endless")).ranks) do
		for rank = 1, E.MaxRank(id) - 1 do
			local a, b, better = E.Stats(class.id, id, rank), E.Stats(class.id, id, rank + 1), false
			assert(#a == #b and #a > 0)
			for i = 1, #a do better = better or a[i][2] ~= b[i][2] end
			assert(better, id)
		end
	end
end

-- Cone of Cold goes the way the player moved, Pyroblast flies through, Execute finishes, Mortal Strike takes the toughest.
run = fresh("mage", "endless"); run.ranks.fireball, run.ranks.coneofcold, run.castIn.coneofcold, run.face = 0, 1, 0, math.pi
local left, right = enemy(run, "ghoul", run.x - 80, run.y, 500), enemy(run, "ghoul", run.x + 60, run.y, 500)
E.Tick(run, DT, 0, 0)
assert(left.slow > 0 and left.hp < 500 and right.hp == 500)
run = fresh("mage", "endless"); run.ranks.fireball, run.ranks.pyroblast, run.castIn.pyroblast, run.spawnIn = 0, 1, 0, 99
left, right = enemy(run, "ghoul", run.x + 60, run.y, 400), enemy(run, "ghoul", run.x + 160, run.y, 900)
for _ = 1, 30 do E.Tick(run, DT, 0, 0) end
assert(left.hp == 400 - Spells.pyroblast.damage and right.hp == 900 - Spells.pyroblast.damage)
run = fresh("warrior", "endless"); run.ranks.cleave, run.ranks.execute, run.ranks.mortalstrike, run.castIn.execute, run.castIn.mortalstrike = 0, 1, 1, 0, 0
left, right = enemy(run, "ghoul", run.x + 60, run.y, 300), enemy(run, "ghoul", run.x - 60, run.y, 900)
left.hp = 130
E.Tick(run, DT, 0, 0)
assert(run.kills == 1 and right.hp == 790)

-- Frost Nova freezes, Thunder Clap slows, and a boss can't be frozen in place.
run = fresh("mage"); run.ranks.fireball, run.ranks.frostnova, run.castIn.frostnova = 0, 1, 0
local ghoul, bat = enemy(run, "ghoul", run.x + 60, run.y, 500), enemy(run, "giantbat", run.x - 100, run.y, 500)
E.Tick(run, DT, 0, 0)
assert(ghoul.frozen > 0 and ghoul.hp < 500)
local gx, bx = ghoul.x, bat.x
E.Tick(run, DT, 0, 0)
assert(ghoul.x == gx and bat.x ~= bx)
run = fresh("warrior"); run.ranks.thunderclap, run.castIn.thunderclap = 1, 0
ghoul = enemy(run, "ghoul", run.x + 60, run.y, 500)
E.Tick(run, DT, 0, 0)
assert(ghoul.slow > 0 and ghoul.frozen == 0)

-- Cleave hits its side only, Rend bleeds, Whirlwind's blades stop again.
run = fresh("warrior"); run.castIn.cleave = 0
local front, back = enemy(run, "ghoul", run.x + 40, run.y, 500), enemy(run, "ghoul", run.x - 60, run.y, 500)
E.Tick(run, DT, 0, 0)
assert(front.hp < 500 and back.hp == 500)
run = fresh("warrior", "crypt")
run.ranks.cleave, run.ranks.rend, run.ranks.whirlwind, run.castIn.rend, run.castIn.whirlwind = 0, 1, 1, 0, 0
ghoul = enemy(run, "ghoul", run.x + 100, run.y, 500)
E.Tick(run, DT, 0, 0)
assert(ghoul.markLeft > 0 and ghoul.hp < 500 and run.spinLeft > 0)
local blades = 0
E.EachBlade(run, function() blades = blades + 1 end)
assert(blades == 2)

-- No more than four spells: with four, only what the run has is offered.
run = fresh("mage", "endless"); run.ranks.frostnova, run.ranks.missiles, run.ranks.blizzard = 1, 1, 1
for _ = 1, 40 do
	run.xp = E.XPNeeded(run.rank)
	run.choices = nil
	E.Tick(run, DT, 0, 0)
	for _, id in ipairs(run.choices or {}) do assert(id ~= "coneofcold" and id ~= "pyroblast", "a fifth spell offered") end
end

-- What each spell becomes at rank 5. One spell, ready to cast, and nothing else about.
local function master(class, id, rank)
	local r = fresh(class, "endless")
	r.ranks[E.CLASSES[class].starter] = 0
	r.ranks[id], r.castIn[id], r.spawnIn = rank or 5, 0, 99
	return r
end
local function run_for(r, seconds) for _ = 1, seconds / DT do E.Tick(r, DT, 0, 0) end end
for _, rank in ipairs({ 4, 5 }) do
	local top = rank == 5
	-- Fire on frozen: the one hit thaws, and one far outside the burst is hurt.
	run = master("mage", "fireball", rank)
	local ice, far = enemy(run, "ghoul", run.x + 60, run.y, 9000), enemy(run, "ghoul", run.x + 75, run.y + 70, 9000)
	ice.frozen, far.frozen = 9, 0
	run_for(run, 0.3)
	assert((ice.frozen == 0) == top and (far.hp < 9000) == top, "shatter")
	-- Echo: hurt twice by one cast.
	run = master("mage", "frostnova", rank)
	ice = enemy(run, "ghoul", run.x + 60, run.y, 9000)
	run_for(run, 0.5)
	local once = ice.hp
	run_for(run, 0.5)
	assert((ice.hp < once) == top, "echo")
	-- Reseek: the volley outlives its kills, but not for ever.
	run = master("mage", "missiles", rank); run.ranks.missiles = rank
	for n = 1, 12 do enemy(run, "bat", run.x + 90, run.y - 60 + n * 10, 1) end
	E.Tick(run, DT, 0, 0); run.castIn.missiles = 99
	local volley = #run.shots
	run_for(run, 3.5)
	assert(run.kills > 0 and (run.kills > volley) == top and run.kills <= 2 * volley and #run.shots == 0, "reseek")
	-- Whiteout freezes some.
	run = master("mage", "blizzard", rank)
	for n = 1, 10 do enemy(run, "ghoul", run.x + 100 + n, run.y, 9000) end
	local froze = false
	for _ = 1, 90 do
		E.Tick(run, DT, 0, 0)
		for _, e in ipairs(run.enemies) do froze = froze or e.frozen > 0 end
	end
	assert(froze == top, "freeze")
	-- Flash Freeze: only what was slowed.
	run = master("mage", "coneofcold", rank)
	local slowed, not_yet = enemy(run, "ghoul", run.x + 60, run.y, 9000), enemy(run, "ghoul", run.x + 60, run.y + 20, 9000)
	slowed.slow, slowed.slowBy = 1, 0.3
	E.Tick(run, DT, 0, 0)
	assert((slowed.frozen > 0) == top and not_yet.frozen == 0 and not_yet.slow > 0, "deepen")
	-- Burning takes double from the nova and the missiles.
	for id, damage in pairs({ frostnova = Spells.frostnova.damage, missiles = Spells.missiles.damage }) do
		run = master("mage", id, rank)
		local lit = enemy(run, "ghoul", run.x + 25, run.y, 9000)
		lit.fire, lit.fireLeft, lit.fireIn = "fireball", 9, 9
		if id == "missiles" then run.ranks.fireball = 0 end
		run_for(run, 0.3)
		local hits = (9000 - lit.hp) / (damage * (1 + 0.4 * (rank - 1)))
		assert(hits % (top and 2 or 1) < 0.001 or hits % 1 > 0.999, id .. " on burning")
		assert(hits >= (top and 2 or 1), id .. " on burning")
	end
	-- Wildfire jumps to one that was not hit, and goes out.
	run = master("mage", "pyroblast", rank)
	local wood, twig = enemy(run, "ghoul", run.x + 60, run.y, 9000), enemy(run, "ghoul", run.x + 60, run.y + 42, 5000)
	E.Tick(run, DT, 0, 0); run.castIn.pyroblast = 99
	run_for(run, 1.5)
	assert((wood.fire ~= nil) == top and (twig.hp < 5000) == top and E.Valid(run), "ignite")
	run_for(run, 4)
	assert(not wood.fire and not twig.fire, "a fire that never goes out")
	-- Full Swing: behind the player too, the third time.
	run = master("warrior", "cleave", rank)
	enemy(run, "ghoul", run.x + 35, run.y, 9000).frozen = 9
	local back = enemy(run, "ghoul", run.x - 55, run.y, 9000)
	back.frozen = 9
	run_for(run, 2.5)
	assert((back.hp < 9000) == top, "round")
	assert((run.enemies[1].markLeft > 0) == top and not run.enemies[1].fire, "cleave bleeds")
	-- Aftershock: one bleeds, then all do.
	run = master("warrior", "thunderclap", rank); run.ranks.rend, run.castIn.rend = 1, 99
	local cut, whole = enemy(run, "ghoul", run.x + 60, run.y, 9000), enemy(run, "ghoul", run.x + 10, run.y + 50, 9000)
	cut.mark, cut.markLeft, cut.markIn = "rend", 3, 1
	E.Tick(run, DT, 0, 0)
	assert((whole.markLeft > 0) == top, "spread")
	-- Bloodstorm heals on the bleeding.
	run = master("warrior", "whirlwind", rank); run.ranks.rend, run.castIn.rend, run.hp = 1, 99, 50
	cut = enemy(run, "ghoul", run.x + 60, run.y, 9000)
	cut.mark, cut.markLeft, cut.markIn, cut.frozen = "rend", 9, 1, 9
	run_for(run, 1.5)
	assert((run.hp > 50) == top and (cut.slow > 0) == top, "drink")
	-- Rupture hurts the one next to it.
	run = master("warrior", "rend", rank)
	run.castIn.rend = 99
	cut, whole = enemy(run, "ghoul", run.x + 60, run.y, 1), enemy(run, "ghoul", run.x + 95, run.y + 30, 9000)
	cut.mark, cut.markLeft, cut.markIn = "rend", 3, 0
	E.Tick(run, DT, 0, 0)
	assert(run.kills == 1 and (whole.hp < 9000) == top, "rupture")
	-- Sudden Death: at once again after a kill, not after a hit.
	run = master("warrior", "execute", rank)
	enemy(run, "ghoul", run.x + 60, run.y, 1)
	E.Tick(run, DT, 0, 0)
	assert((run.castIn.execute < 0.2) == top, "again")
	-- And double to the bleeding.
	run = master("warrior", "execute", rank); run.ranks.rend, run.castIn.rend = 1, 99
	cut = enemy(run, "ghoul", run.x + 60, run.y, 9000)
	cut.mark, cut.markLeft, cut.markIn = "rend", 9, 9
	E.Tick(run, DT, 0, 0)
	assert(math.abs(9000 - cut.hp - Spells.execute.damage * (1 + 0.4 * (rank - 1)) * (top and 2 or 1)) < 0.01, "double")
	-- The Shaman's: two bolts, double on the wet.
	run = master("shaman", "lightningbolt", rank)
	local wet = enemy(run, "ghoul", run.x + 40, run.y, 9000)
	wet.wet = 9
	E.Tick(run, DT, 0, 0); run.castIn.lightningbolt = 99
	assert(#run.shots == (top and 2 or 1), "overload")
	run.shots[1].dx, run.shots[1].dy = 1, 0
	run_for(run, 0.5)
	assert(math.abs(9000 - wet.hp - Spells.lightningbolt.damage * (1 + 0.4 * (rank - 1)) * (top and 2 or 1)) < 0.01, "wet")
	-- Lightning jumps along a line, each enemy once, as many as it has; the wet can't move.
	run = master("shaman", "chainlightning", rank)
	for n = 1, 9 do enemy(run, "ghoul", run.x - 120 + n * 60 + 30, run.y + 60, 9000).wet = n == 5 and 9 or nil end
	E.Tick(run, DT, 0, 0)
	local struck, stunned = 0, 0
	for _, e in ipairs(run.enemies) do
		struck, stunned = struck + (e.hp < 9000 and 1 or 0), stunned + (e.frozen > 0 and 1 or 0)
	end
	assert(struck == math.floor(3 + 0.5 * (rank - 1)) + (top and 2 or 0), "jump " .. struck)
	assert(stunned <= (top and 1 or 0), "stun")
	-- A Searing Totem stays where it was put, shoots, and sets fire.
	run = master("shaman", "searingtotem", rank)
	local far_off = enemy(run, "ghoul", run.x + 100, run.y, 9000)
	far_off.frozen = 99
	E.Tick(run, DT, 0, 0); run.castIn.searingtotem = 99
	assert(run.totems[1].x == 280 and run.totems[1].left > (top and 8 or 5) and E.Valid(run))
	for _ = 1, 60 do E.Tick(run, DT, -1, 0) end
	assert(run.totems[1].x == 280 and far_off.hp < 9000 and (far_off.fire ~= nil) == top, "searing totem")
	run_for(run, 11)
	assert(#run.totems == 0, "a totem that never goes")
	-- Water Shield soaks, and steam bursts out of the burning.
	run = master("shaman", "watershield", rank)
	local lit, by = enemy(run, "ghoul", run.x + 60, run.y, 9000), enemy(run, "ghoul", run.x + 125, run.y, 9000)
	lit.fire, lit.fireLeft, lit.fireIn, lit.frozen, by.frozen, by.bladeRest = "searingtotem", 9, 9, 9, 9, 99
	run_for(run, 1.5)
	assert(lit.wet and (lit.fire == nil) == top and (by.hp < 9000) == top, "steam")
	-- Flame Shock: the toughest, for its full damage; and an eruption.
	run = master("shaman", "flameshock", rank)
	local weak, tough = enemy(run, "ghoul", run.x + 40, run.y, 20), enemy(run, "ghoul", run.x - 100, run.y, 9000)
	E.Tick(run, DT, 0, 0); run.castIn.flameshock = 99
	assert(tough.fire == "flameshock" and (run.kills == 1) == top and math.abs(9000 - tough.hp - Spells.flameshock.damage * (1 + 0.4 * (rank - 1))) < 0.01, "flame shock")
	tough.hp = 1
	local close = enemy(run, "ghoul", run.x - 100, run.y + 60, 9000)
	run_for(run, 0.6)
	assert((close.hp < 9000) == top, "eruption")
	-- Fire Nova Totem goes off where it stands, once or twice.
	run = master("shaman", "firenovatotem", rank)
	local target = enemy(run, "ghoul", run.x + 60, run.y, 9000)
	target.frozen = 99
	E.Tick(run, DT, 0, 0); run.castIn.firenovatotem = 99
	assert(target.hp == 9000 and #run.totems == 1)
	run_for(run, 2.2)
	assert(math.abs(9000 - target.hp - Spells.firenovatotem.damage * (1 + 0.4 * (rank - 1)) * (top and 2 or 1)) < 0.01 and #run.totems == 0, "fire nova")
	-- Colossus: two, and double to the slowed.
	run = master("warrior", "mortalstrike", rank)
	slowed, whole = enemy(run, "ghoul", run.x + 60, run.y, 9000), enemy(run, "ghoul", run.x - 60, run.y, 8000)
	slowed.slow, slowed.slowBy = 1, 0.3
	E.Tick(run, DT, 0, 0)
	assert((whole.hp < 8000) == top and (not top or (9000 - slowed.hp) == 2 * (8000 - whole.hp)), "crush")
end

-- Each slow has its own strength; the stronger one stays while it lasts, and a boss feels less of it.
for id, slow in pairs({ coneofcold = Spells.coneofcold.slow, blizzard = Spells.blizzard.slow }) do
	run = master("mage", id, 1); run.face = 0
	ghoul = enemy(run, "ghoul", run.x + 60, run.y, 9000)
	E.Tick(run, DT, 0, 0)
	if id == "blizzard" then E.Tick(run, DT, 0, 0) end
	assert(ghoul.slowBy == slow, id)
	local x = ghoul.x
	E.Tick(run, DT, 0, 0)
	assert(math.abs((x - ghoul.x) - E.ENEMIES.ghoul.speed * (1 - slow) * DT) < 0.001, id)
end
assert(Spells.coneofcold.slow > Spells.blizzard.slow)

-- A Watcher keeps its distance, aims, and shoots at where the player was: moving on is enough.
for _, moves in ipairs({ false, true }) do
	run = fresh("warrior"); run.spawnIn, run.castIn.cleave = 99, 99
	local eye, shot, aimed = enemy(run, "watcher", run.x - 260, run.y, 500), false, false
	for _ = 1, 4 / DT do
		aimed = aimed or eye.aimIn ~= nil
		shot = shot or #run.bolts > 0
		E.Tick(run, DT, 0, moves and #run.bolts > 0 and 1 or 0)
	end
	assert(aimed and shot and (run.hp == 120) == moves and (run.x - eye.x) ^ 2 + (run.y - eye.y) ^ 2 > 120 ^ 2 and E.Valid(run), "watcher")
end

-- The count of upgrades: what the run has, of four spells to rank 5 and the three others.
run = fresh("mage"); run.ranks.fireball, run.ranks.armor = 3, 2
local have, most = E.Upgrades(run)
assert(have == 5 and most == 4 * 5 + E.MaxRank("armor") + E.MaxRank("swift") + E.MaxRank("magnet"))

-- `from` copies and changes, and leaves the one copied alone.
assert(game.StarswarmMobs.gravewatcher.speed == game.StarswarmMobs.watcher.speed and game.StarswarmMobs.gravewatcher.shoot.damage ~= game.StarswarmMobs.watcher.shoot.damage)
assert(game.StarswarmMobs.gravewatcher.shoot.range == game.StarswarmMobs.watcher.shoot.range)
assert(not pcall(game.StarswarmMob, "bat", {}) and not pcall(game.StarswarmMob, "newbat", { from = "nobody" }))

-- The shield takes the hit first, slows the one that hit, and comes back; Blink makes the rest longer.
run = fresh("mage"); run.ranks.fireball, run.ranks.armor, run.ranks.swift, run.shield = 0, 1, 1, 20
ghoul = enemy(run, "ghoul", run.x, run.y, 500)
E.Tick(run, DT, 0, 0)
assert(run.hp == 70 and run.shield == 8 and ghoul.slow > 0 and run.rest == 1.5)
run.enemies, run.spawnIn = {}, 99
for _ = 1, 8.1 / DT do E.Tick(run, DT, 0, 0) end
assert(run.shield == 20)

-- Healing Stream Totem heals who stays near it and soaks the enemies there; Ghost Wolf is fastest alone.
for _, stays in ipairs({ true, false }) do
	run = fresh("shaman"); run.ranks.lightningbolt, run.ranks.armor, run.ranks.swift, run.hp, run.spawnIn = 0, 2, 1, 40, 99
	run_for(run, 2)
	assert(run.stream and math.abs(run.hp - 46) < 0.2 and E.Valid(run), run.hp)
	if not stays then run.x = 20 end
	run_for(run, 2)
	assert((run.hp > 47) == stays, "stream")
	local alone = E.Speed(run)
	ghoul = enemy(run, "ghoul", run.stream.x + 50, run.stream.y, 9000)
	E.Tick(run, DT, 0, 0)
	assert(ghoul.wet and (E.Speed(run) < alone) == stays, "wolf")
end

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
assert(E.Valid(E.New("mage", "roost", {})) and E.Valid(fresh("warrior", "endless")) and not E.Valid(nil) and not E.Valid({}))
for i, spoil in ipairs({
	function(r) r.hp = "full" end,
	function(r) r.x = 0 / 0 end,
	function(r) r.class = "bard" end,
	function(r) r.dungeon = "attic" end,
	function(r) r.floor = 9 end,
	function(r) r.new = "blizzard" end,
	function(r) r.ranks.frostnova = 99 end,
	function(r) r.ranks.cleave = 1 end,
	function(r) r.castIn = {} end,
	function(r) enemy(r, "dragon", 1, 1, 1) end,
	function(r) enemy(r, "giantbat", 1, 1, 1).move = 7 end,
	function(r) enemy(r, "giantbat", 1, 1, 1).mode = "nap" end,
	function(r) r.shots[1] = { x = 1, y = 1, spell = "fireball" } end,
	function(r) r.zones[1] = { x = 1, y = 1, left = 1, tickIn = 1, spell = "blizzard" } end,
	function(r) r.choices = { "wings" } end,
	function(r) r.class = "druid" end,
	function(r) r.start.hp = "full" end,
	function(r) r.totems[1] = { spell = "fireball", x = 1, y = 1, left = 1, beatIn = 1 } end,
	function(r) r.stream = { x = 1 } end,
	function(r) r.start.ranks.cleave = 1 end,
	function(r) r.bolts[1] = { kind = "bat", x = 1, y = 1, dx = 1, dy = 0, left = 1 } end,
}) do
	local r = E.New("mage", "roost", {})
	spoil(r)
	assert(not E.Valid(r), "spoiled save " .. i .. " accepted")
end

---------------------------------------------------------------------------
-- Whole dungeons, played on after each death
---------------------------------------------------------------------------

local started, frames = os.clock(), 0
local function average(class, dungeon, move)
	local endless = E.DUNGEONS[dungeon].endless
	local sum = { total = 0, won = 0, first = 0, deaths = 0, kills = 0, rank = 0, most = 0, top = 0 }
	for seed = 1, RUNS do
		math.randomseed(seed)
		local r, deaths = fresh(class, dungeon), 0
		while true do
			sum.most = math.max(sum.most, live(r, move))
			if r.won or endless or deaths == 12 then break end
			deaths = deaths + 1
			E.Retry(r)
		end
		sum.total, sum.won, sum.first = sum.total + r.total, sum.won + (r.won and 1 or 0), sum.first + (r.won and deaths == 0 and 1 or 0)
		for id in pairs(Spells) do sum.top = sum.top + ((r.ranks[id] or 0) == 5 and 1 or 0) end
		sum.deaths, sum.kills, sum.rank = sum.deaths + deaths, sum.kills + r.kills, sum.rank + r.rank
		frames = frames + r.total / DT
	end
	print(("%-8s %-8s%s %4.0f s  %3.0f%% cleared, %3.0f%% without a death  %4.1f deaths  %4.0f kills  %4.1f picks  %3.1f at rank 5  at most %d enemies"):format(class, dungeon,
		move == still and " still" or "      ", sum.total / RUNS, sum.won / RUNS * 100, sum.first / RUNS * 100, sum.deaths / RUNS, sum.kills / RUNS, sum.rank / RUNS - 1, sum.top / RUNS, sum.most))
	return sum.first / RUNS
end
for _, class in ipairs(Playable) do
	for _, d in ipairs(Dungeons) do average(class.id, d.id, steer) end
end
print(("%.3f ms a frame"):format((os.clock() - started) * 1000 / frames))
for _, class in ipairs(Playable) do
	local r = fresh(class.id)
	live(r, still)
	assert(not r.won, "a dungeon cleared without moving")
end
print("ok")
-- Last, for it ends the script when they are not.
assert(loadfile("tools/starswarm_docs.lua"))("--check")
