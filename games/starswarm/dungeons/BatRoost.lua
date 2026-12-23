-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- Bat Roost: quick and light, and one boss move to learn. What each field means is in Data.lua; docs/starswarm/dungeons/ shows it all, made from these files.
local _, game = ...
local L = Polestar.L

game.StarswarmBoss("giantbat", {
	name = L["Giant Bat"], look = "giantbat", size = 150, color = { 0.72, 0.52, 1 },
	r = 38, health = 2600, speed = 46, damage = 20, chase = 2.2,
	moves = {
		{ kind = "swoop", aim = 0.9, speed = 470 },
	},
})

game.StarswarmDungeon({
	id = "roost", name = L["Bat Roost"], level = 1, boss = "giantbat",
	floors = {
		{
			seconds = 60, tough = { 1, 1.5 }, every = { 0.64, 0.29 },
			mobs = {
				{ mob = "bat", weight = 3 },
				{ mob = "ghoul", weight = 1, after = 25 },
			},
		},
		{
			seconds = 60, tough = { 1.5, 2 }, every = { 0.44, 0.21 },
			mobs = {
				{ mob = "bat", weight = 3 },
				{ mob = "ghoul", weight = 2 },
			},
		},
		{
			seconds = 60, tough = { 2, 2.6 }, every = { 0.34, 0.16 },
			mobs = {
				{ mob = "bat", weight = 2 },
				{ mob = "ghoul", weight = 2 },
				{ mob = "watcher", weight = 0.06, after = 10 },
			},
		},
	},
})
