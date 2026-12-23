-- Plays Starswarm's rules outside WoW: lua5.1 tools/test_starswarm.lua (from the repository's root).
local game = {}
assert(loadfile("games/starswarm/Engine.lua"))("Polestar_Arcade", game)
local E = game.Starswarm
local DT = 1 / 60

-- Runs from the nearest enemies and the walls, toward gems when nothing is near; picks the first upgrade.
local function steer(run)
	local x, y = 0, 0
	for _, e in ipairs(run.enemies) do
		local dx, dy = run.x - e.x, run.y - e.y
		local far = dx * dx + dy * dy
		if far < 110 * 110 then x, y = x + dx / far * 40, y + dy / far * 40 end
	end
	x = x + 30 / run.x - 30 / (E.WIDTH - run.x)
	y = y + 30 / run.y - 30 / (E.HEIGHT - run.y)
	local near
	for _, g in ipairs(run.gems) do
		local far = (g.x - run.x) ^ 2 + (g.y - run.y) ^ 2
		if not near or far < near.far then near = { far = far, g = g } end
	end
	if near then
		local far = math.sqrt(near.far) + 1
		x, y = x + (near.g.x - run.x) / far, y + (near.g.y - run.y) / far
	end
	local function way(v) return v > 0.2 and 1 or v < -0.2 and -1 or 0 end
	return way(x), way(y)
end

local function play(seed, move)
	math.randomseed(seed)
	local run, most = E.New(), 0
	run.paused = false
	while not run.over do
		if run.choices then
			local seen = {}
			for _, id in ipairs(run.choices) do
				assert(not seen[id], "the same upgrade offered twice")
				seen[id] = true
			end
			assert(E.Choose(run, 1))
		else
			assert(E.Tick(run, DT, move(run)))
		end
		assert(run.x >= E.PLAYER_R and run.x <= E.WIDTH - E.PLAYER_R and run.y >= E.PLAYER_R and run.y <= E.HEIGHT - E.PLAYER_R, "the player left the arena")
		most = math.max(most, #run.enemies)
	end
	assert(E.Valid(run))
	return run, most
end

-- Paused, over or choosing: nothing moves.
local run = E.New()
assert(run.paused and not E.Tick(run, DT, 1, 0) and run.time == 0)
run.paused, run.choices = false, { "bolt" }
assert(not E.Tick(run, DT, 1, 0) and not E.Choose(run, 2) and E.Choose(run, 1) and run.ranks.bolt == 2)

-- One very long frame is one short step.
E.Tick(run, 30, 0, 0)
assert(run.time < 0.1)

-- Every upgrade taken: a level gives nothing to pick, and the game goes on.
for _, u in ipairs(E.UPGRADES) do run.ranks[u.id] = u.max end
run.xp = 1000
E.Tick(run, DT, 0, 0)
assert(run.level > 2 and not run.choices)

-- A save that makes no sense is turned down.
assert(E.Valid(E.New()) and not E.Valid(nil) and not E.Valid({}))
for _, spoil in ipairs({
	function(r) r.hp = "full" end,
	function(r) r.x = 0 / 0 end,
	function(r) r.ranks.moons = 99 end,
	function(r) r.enemies[1] = { kind = "dragon", x = 1, y = 1, hp = 1, moonRest = 0 } end,
	function(r) r.bolts[1] = { x = 1, y = 1 } end,
	function(r) r.choices = { "wings" } end,
}) do
	local r = E.New()
	spoil(r)
	assert(not E.Valid(r))
end

-- Whole runs: standing still loses, moving goes far longer.
local started, frames = os.clock(), 0
local function average(move)
	local total, wins, most, kills, level = 0, 0, 0, 0, 0
	for seed = 1, 20 do
		local r, m = play(seed, move)
		total, wins, most = total + r.time, wins + (r.won and 1 or 0), math.max(most, m)
		kills, level = kills + r.kills, level + r.level
		frames = frames + r.time / DT
	end
	return total / 20, wins, most, kills / 20, level / 20
end
local report = "%-14s %5.0f s on average, %d of 20 won, %.0f kills, level %.0f, at most %d enemies"
local still, stillWins, m1, k1, l1 = average(function() return 0, 0 end)
print(report:format("standing still", still, stillWins, k1, l1, m1))
local moving, movingWins, m2, k2, l2 = average(steer)
print(report:format("moving", moving, movingWins, k2, l2, m2))
print(("%.3f ms a frame"):format((os.clock() - started) * 1000 / frames))
assert(moving > still, "moving is worth nothing")
assert(stillWins == 0, "won without moving")
print("ok")
