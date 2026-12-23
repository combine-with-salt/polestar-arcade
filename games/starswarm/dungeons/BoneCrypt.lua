-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- Bone Crypt: fast skulls, and a boss that brings more. What each field means is in Data.lua; docs/starswarm/dungeons/ shows it all, made from these files.
local _, game = ...
local L = Polestar.L

game.StarswarmMob("gravewatcher", {
	from = "watcher",
	name = L["Grave Watcher"], color = { 0.8, 0.95, 0.7 },
	health = 32, shoot = { damage = 12 },
})

game.StarswarmBoss("bonelord", {
	name = L["Bone Lord"], look = "giantskull", size = 120, color = { 0.9, 0.87, 0.75 },
	r = 42, health = 4800, speed = 40, damage = 22, chase = 2.4,
	moves = {
		{ kind = "call", aim = 0.9, mob = "skull", count = 6 },
		{ kind = "slam", aim = 1.1, size = 125, damage = 30 },
	},
})

game.StarswarmDungeon({
	id = "crypt", name = L["Bone Crypt"], level = 2, boss = "bonelord",
	floors = {
		{
			seconds = 60, tough = { 1, 1.4 }, every = { 0.6, 0.27 },
			mobs = {
				{ mob = "ghoul", weight = 2 },
				{ mob = "skull", weight = 1, after = 15 },
			},
		},
		{
			seconds = 60, tough = { 1.4, 1.9 }, every = { 0.4, 0.2 },
			mobs = {
				{ mob = "ghoul", weight = 2 },
				{ mob = "skull", weight = 2 },
				{ mob = "gravewatcher", weight = 0.08, after = 10 },
			},
		},
		{
			seconds = 60, tough = { 1.9, 2.5 }, every = { 0.32, 0.14 },
			mobs = {
				{ mob = "skull", weight = 3 },
				{ mob = "ghoul", weight = 3 },
				{ mob = "brute", weight = 0.3, after = 20 },
				{ mob = "gravewatcher", weight = 0.12 },
			},
		},
	},
})
