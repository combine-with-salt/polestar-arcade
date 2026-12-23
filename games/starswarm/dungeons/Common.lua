-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- The mobs any dungeon may use as they are, or copy with `from` and change. What each field means is in Data.lua; docs/starswarm/dungeons/ shows it all, made from these files.
local _, game = ...
local L = Polestar.L

game.StarswarmMob("bat", {
	name = L["Bat"], look = "bat", size = 30, color = { 0.72, 0.52, 1 },
	r = 9, health = 10, speed = 88, damage = 8, xp = 1,
})

game.StarswarmMob("ghoul", {
	name = L["Ghoul"], look = "ghoul", size = 32, color = { 0.45, 0.85, 0.5 },
	r = 12, health = 30, speed = 58, damage = 12, xp = 2,
})

game.StarswarmMob("skull", {
	name = L["Skull"], look = "skull", size = 28, color = { 0.9, 0.87, 0.75 },
	r = 10, health = 18, speed = 94, damage = 9, xp = 2,
})

game.StarswarmMob("brute", {
	name = L["Brute"], look = "brute", size = 48, color = { 0.95, 0.42, 0.35 },
	r = 19, health = 160, speed = 40, damage = 22, xp = 8,
})

-- Small and quick, with a brute's face.
game.StarswarmMob("imp", {
	from = "brute",
	name = L["Imp"], size = 28, color = { 1, 0.62, 0.25 },
	r = 11, health = 24, speed = 82, damage = 11, xp = 2,
})

-- Keeps its distance and shoots. Keep these rare: a few are a puzzle, many are a wall.
game.StarswarmMob("watcher", {
	name = L["Watcher"], look = "eye", size = 34, color = { 0.55, 0.8, 0.95 },
	r = 12, health = 26, speed = 52, damage = 8, xp = 4,
	shoot = { range = 210, every = 3.2, aim = 0.8, speed = 150, damage = 10, size = 6 },
})
