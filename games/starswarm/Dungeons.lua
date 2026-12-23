-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- The mobs, the bosses and the dungeons built from them. All of it is data: a new mob, boss or dungeon
-- is a new entry here, and nothing else has to change. docs/starswarm.md has blank entries to copy, and
-- `lua5.1 tools/test_starswarm.lua` says what is wrong with one.
--
-- A dungeon is the same for every class. The player keeps their spells from floor to floor, and after a
-- death; they start over once the boss is beaten. A spell of Classes.lua with `unlock = "<dungeon id>"`
-- is learned by clearing that dungeon.
local _, game = ...
local L = Polestar.L

---@alias StarswarmColor number[] red, green, blue, each 0 to 1

---The swarm: walks at the player and hurts by touch.
---@class StarswarmMob
---@field name string
---@field look string a sprite in Media/, without .tga: white, coloured by `color`
---@field size number the sprite's width in pixels
---@field color StarswarmColor
---@field r number the radius that touches and is hit, in pixels
---@field health number before the floor's `tough`
---@field speed number pixels a second (the player: 150)
---@field damage number to the player, a touch
---@field xp number in the gem it leaves

---What a boss does between chases. It always stands still for `aim` seconds first, and the arena shows where it will land.
---@class StarswarmBossMove
---@field kind "swoop"|"slam"|"call" swoop: flies in a line to the wall; slam: hits all around it; call: brings mobs
---@field aim number seconds of warning
---@field speed number? swoop: pixels a second
---@field size number? slam: its radius
---@field damage number? slam
---@field mob string? call: which mob
---@field count number? call: how many

---@class StarswarmBoss
---@field name string
---@field look string
---@field size number
---@field color StarswarmColor
---@field r number
---@field health number as it is: no floor makes it tougher
---@field speed number
---@field damage number a touch
---@field chase number seconds it walks at the player between moves
---@field moves StarswarmBossMove[] done in this order, over and over

---@class StarswarmFloorMob
---@field mob string an id of game.StarswarmMobs
---@field weight number how often it comes, against the others' weights
---@field after number? second of the floor from which it comes

---@class StarswarmFloor
---@field seconds number how long to survive
---@field tough number[] { as it begins, as it ends }: every mob's health times this
---@field every number[] { as it begins, as it ends }: seconds between mobs
---@field mobs StarswarmFloorMob[] the first one comes from second 0

---@class StarswarmDungeon
---@field id string never change it: saves and `unlock` name it
---@field name string
---@field level number shown to the player; higher is harder
---@field floors StarswarmFloor[]
---@field boss string? an id of game.StarswarmBosses: comes at the end of the last floor
---@field endless boolean? one floor that never ends, and no boss

---@type table<string, StarswarmMob>
game.StarswarmMobs = {
	bat = { name = L["Bat"], look = "bat", size = 30, color = { 0.72, 0.52, 1 },
		r = 9, health = 10, speed = 88, damage = 8, xp = 1 },
	ghoul = { name = L["Ghoul"], look = "ghoul", size = 32, color = { 0.45, 0.85, 0.5 },
		r = 12, health = 30, speed = 58, damage = 12, xp = 2 },
	skull = { name = L["Skull"], look = "skull", size = 28, color = { 0.9, 0.87, 0.75 },
		r = 10, health = 18, speed = 94, damage = 9, xp = 2 },
	imp = { name = L["Imp"], look = "brute", size = 28, color = { 1, 0.62, 0.25 },
		r = 11, health = 24, speed = 82, damage = 11, xp = 2 },
	brute = { name = L["Brute"], look = "brute", size = 48, color = { 0.95, 0.42, 0.35 },
		r = 19, health = 160, speed = 40, damage = 22, xp = 8 },
}

---@type table<string, StarswarmBoss>
game.StarswarmBosses = {
	giantbat = { name = L["Giant Bat"], look = "giantbat", size = 150, color = { 0.72, 0.52, 1 },
		r = 38, health = 2600, speed = 46, damage = 20, chase = 2.2,
		moves = { { kind = "swoop", aim = 0.9, speed = 470 } } },
	bonelord = { name = L["Bone Lord"], look = "giantskull", size = 120, color = { 0.9, 0.87, 0.75 },
		r = 42, health = 4800, speed = 40, damage = 22, chase = 2.4,
		moves = { { kind = "call", aim = 0.9, mob = "skull", count = 6 }, { kind = "slam", aim = 1.1, size = 125, damage = 30 } } },
	pitlord = { name = L["Pit Lord"], look = "giantbrute", size = 136, color = { 0.95, 0.42, 0.35 },
		r = 46, health = 7500, speed = 50, damage = 26, chase = 2,
		moves = { { kind = "slam", aim = 1, size = 140, damage = 34 }, { kind = "swoop", aim = 0.8, speed = 500 },
			{ kind = "call", aim = 0.8, mob = "imp", count = 5 } } },
}

-- In the order they open: each once the one before it is cleared.
---@type StarswarmDungeon[]
game.StarswarmDungeons = {
	{
		id = "roost", name = L["Bat Roost"], level = 1, boss = "giantbat",
		floors = {
			{ seconds = 60, tough = { 1, 1.5 }, every = { 0.64, 0.29 }, mobs = { { mob = "bat", weight = 3 }, { mob = "ghoul", weight = 1, after = 25 } } },
			{ seconds = 60, tough = { 1.5, 2 }, every = { 0.44, 0.21 }, mobs = { { mob = "bat", weight = 3 }, { mob = "ghoul", weight = 2 } } },
			{ seconds = 60, tough = { 2, 2.6 }, every = { 0.34, 0.16 }, mobs = { { mob = "bat", weight = 2 }, { mob = "ghoul", weight = 2 } } },
		},
	},
	{
		id = "crypt", name = L["Bone Crypt"], level = 2, boss = "bonelord",
		floors = {
			{ seconds = 60, tough = { 1, 1.4 }, every = { 0.6, 0.27 }, mobs = { { mob = "ghoul", weight = 2 }, { mob = "skull", weight = 1, after = 15 } } },
			{ seconds = 60, tough = { 1.4, 1.9 }, every = { 0.4, 0.2 }, mobs = { { mob = "ghoul", weight = 2 }, { mob = "skull", weight = 2 } } },
			{ seconds = 60, tough = { 1.9, 2.5 }, every = { 0.32, 0.14 }, mobs = { { mob = "skull", weight = 3 }, { mob = "ghoul", weight = 3 }, { mob = "brute", weight = 0.3, after = 20 } } },
		},
	},
	{
		id = "pit", name = L["Ember Pit"], level = 3, boss = "pitlord",
		floors = {
			{ seconds = 60, tough = { 1, 1.5 }, every = { 0.56, 0.26 }, mobs = { { mob = "bat", weight = 2 }, { mob = "imp", weight = 1, after = 10 } } },
			{ seconds = 60, tough = { 1.5, 2.1 }, every = { 0.38, 0.18 }, mobs = { { mob = "imp", weight = 3 }, { mob = "bat", weight = 1 }, { mob = "brute", weight = 0.3, after = 20 } } },
			{ seconds = 60, tough = { 2.1, 2.9 }, every = { 0.3, 0.13 }, mobs = { { mob = "imp", weight = 4 }, { mob = "ghoul", weight = 2 }, { mob = "brute", weight = 0.5 } } },
		},
	},
	{
		id = "endless", name = L["Endless"], level = 4, endless = true,
		floors = {
			{ seconds = 240, tough = { 1, 5 }, every = { 0.65, 0.13 }, mobs = { { mob = "bat", weight = 3 }, { mob = "ghoul", weight = 2, after = 15 },
				{ mob = "skull", weight = 2, after = 45 }, { mob = "imp", weight = 2, after = 90 }, { mob = "brute", weight = 1, after = 75 } } },
		},
	},
}
