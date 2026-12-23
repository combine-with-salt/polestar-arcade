-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- Endless: a bit of everything, for as long as it lasts. Keep it the last dungeon in Polestar_Arcade.toc. What each field means is in Data.lua; docs/starswarm/dungeons/ shows it all, made from these files.
local _, game = ...
local L = Polestar.L

game.StarswarmDungeon({
	id = "endless", name = L["Endless"], level = 4, endless = true,
	floors = {
		{
			seconds = 240, tough = { 1, 5 }, every = { 0.65, 0.13 },
			mobs = {
				{ mob = "bat", weight = 3 },
				{ mob = "ghoul", weight = 2, after = 15 },
				{ mob = "skull", weight = 2, after = 45 },
				{ mob = "brute", weight = 1, after = 75 },
				{ mob = "imp", weight = 2, after = 90 },
				{ mob = "watcher", weight = 0.15, after = 60 },
			},
		},
	},
})
