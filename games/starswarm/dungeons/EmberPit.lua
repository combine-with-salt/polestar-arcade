-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- Ember Pit: imps in numbers, and a boss with every move. What each field means is in Data.lua; docs/starswarm/dungeons/ shows it all, made from these files.
local _, game = ...
local L = Polestar.L

game.StarswarmMob("emberwatcher", {
	from = "watcher",
	name = L["Ember Watcher"], color = { 1, 0.55, 0.3 },
	health = 34, shoot = { every = 2.8, speed = 170, damage = 14 },
})

game.StarswarmBoss("pitlord", {
	name = L["Pit Lord"], look = "giantbrute", size = 136, color = { 0.95, 0.42, 0.35 },
	r = 46, health = 7500, speed = 50, damage = 26, chase = 2,
	moves = {
		{ kind = "slam", aim = 1, size = 140, damage = 34 },
		{ kind = "swoop", aim = 0.8, speed = 500 },
		{ kind = "call", aim = 0.8, mob = "imp", count = 5 },
	},
})

game.StarswarmDungeon({
	id = "pit", name = L["Ember Pit"], level = 3, boss = "pitlord",
	floors = {
		{
			seconds = 60, tough = { 1, 1.5 }, every = { 0.56, 0.26 },
			mobs = {
				{ mob = "bat", weight = 2 },
				{ mob = "imp", weight = 1, after = 10 },
				{ mob = "emberwatcher", weight = 0.06, after = 25 },
			},
		},
		{
			seconds = 60, tough = { 1.5, 2.1 }, every = { 0.38, 0.18 },
			mobs = {
				{ mob = "imp", weight = 3 },
				{ mob = "bat", weight = 1 },
				{ mob = "brute", weight = 0.3, after = 20 },
				{ mob = "emberwatcher", weight = 0.1 },
			},
		},
		{
			seconds = 60, tough = { 2.1, 2.9 }, every = { 0.3, 0.13 },
			mobs = {
				{ mob = "imp", weight = 4 },
				{ mob = "ghoul", weight = 2 },
				{ mob = "brute", weight = 0.5 },
				{ mob = "emberwatcher", weight = 0.16 },
			},
		},
	},
})
