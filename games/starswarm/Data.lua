-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- What a class, a spell, a mob, a boss and a dungeon are made of, and the five functions that add one.
-- The entries themselves are in classes/ and dungeons/, a file each. docs/starswarm/README.md is the
-- guide to editing them, and `lua5.1 tools/test_starswarm.lua` says what is wrong with one.
--
-- `from`: any spell, mob or boss may begin with `from = "<id>"`. It is then a copy of that one, and only
-- what differs has to be written. A table of named fields (`shoot`, `mastery`) is copied and changed the
-- same way; a list (`color`, `moves`) is replaced whole. `false` takes a field away.
-- The one copied must be there already: earlier in the file, or in a file earlier in Polestar_Arcade.toc.
local _, game = ...

---@alias StarswarmColor number[] red, green, blue, each 0 to 1
---@alias StarswarmState "frozen"|"slowed"|"bleeding"|"burning"|"wet"

---------------------------------------------------------------------------
-- Classes and spells
---------------------------------------------------------------------------

---The one health option of a class.
---@class StarswarmArmor
---@field kind "shield"|"leech"|"totem"
--- shield: comes back when not hit, slows who touches it; leech: more health, kills heal;
--- totem: heals the player while they are near it, and makes enemies near it wet
---@field name string
---@field icon string
---@field note string
---@field slow number? shield: how much slower who touches it gets (0.45: 45%)

---The one speed option of a class: always faster, plus one thing that happens by itself.
---@class StarswarmSwift
---@field kind "blink"|"rage"|"wolf" blink: safe for longer after a hit; rage: faster still with enemies close; wolf: with none close
---@field name string
---@field icon string
---@field note string

---@class StarswarmClass
---@field id string never change it: saves name it
---@field name string
---@field icon string
---@field color StarswarmColor
---@field soon boolean? only shown, as coming soon; the fields below are for a class that can be played
---@field health number the closer it fights, the more: 70 far, 95 middle, 120 close
---@field feel string how it wants the player to move, in a few words
---@field armor StarswarmArmor
---@field swift StarswarmSwift
---@field spells StarswarmSpell[] at most eight; the first is the one a dungeon begins with

---A spell: a shape, an aim, and what it does to whom it hits. One that hits many should hurt each less.
---@class StarswarmSpell
---@field id string never change it: saves name it
---@field from string? the id of a spell to copy
---@field name string
---@field icon string
---@field color StarswarmColor
---@field note string what it does, in one line
---@field unlock string? the id of the dungeon that teaches it; without one it is there from the start
---@field shape "shot"|"fan"|"ring"|"zone"|"orbit"|"mark"|"strike"|"totem"
--- shot: flies out; fan: sweeps to one side at once; ring: bursts out around the player at once;
--- zone: lies on the ground and hurts twice a second; orbit: circles the player for a while;
--- mark: makes enemies bleed or burn, for its own damage twice a second; strike: hits one enemy at once;
--- totem: stands where the player was, and shoots
---@field aim "nearest"|"toughest"|"weakest"|"crowd"|"move"|"self"
--- ring and orbit are always "self", zone "crowd", mark "nearest" or "toughest"; "move" (the way the player last moved) is for fan
---@field extra nil|"burst"|"follow"|"pierce"|"finisher"|"jump"|"blast"
--- the first three: for shot; finisher: for strike, kills what is nearly dead; jump: for strike, goes on from enemy to
--- enemy, `count` in all; blast: for totem (aim "self"), it does not shoot but goes off as its time ends
---@field brings StarswarmState? the state it leaves on whom it hits (a mark: "bleeding" or "burning")
---@field slow number? with "slowed": how much slower (0.45: 45%)
---@field damage number a hit, or a tick of a zone or a mark, at rank 1
---@field every number seconds between casts at rank 1
---@field size number? shot: its burst, or its own radius with pierce; orbit: its distance; the others: radius or reach
---@field beat number? totem: seconds between its shots
---@field look string? orbit: a sprite in Media/ for what circles, coloured by `color`; without one, a blade
---@field speed number? shot, and a totem that shoots: pixels a second
---@field arc number? fan: how far to each side, in radians
---@field lasts number? seconds: a zone, an orbit, a mark or a totem; for ring and fan, the state it brings
---@field count number? shots, blades or enemies at once
---@field more number? count gained a rank (0.5: one every second rank)
---@field grow StarswarmGrow? how it grows with each rank, where it differs from the usual
---@field mastery StarswarmMastery what it becomes at rank 5

---@class StarswarmGrow
---@field damage number? of rank 1's, added each rank; usually 0.4
---@field every number? shorter each rank; usually 0.07
---@field size number? of rank 1's, added each rank; usually 0.07

---What a spell becomes at rank 5: at least one thing that is good alone, and at best one reaction to a
---state. Any spell may bring the state, so no spell needs a certain other one.
---@class StarswarmMastery
---@field name string
---@field note string one sentence
---@field size number? times the size
---@field lasts number? times the seconds
---@field count number? this many more
---@field does nil|"reseek"|"echo"|"round"|"again"|"rupture"
--- reseek (shot): a kill sends out another; echo (ring, or a totem that blasts): twice; round (fan): every third is a full circle;
--- again (strike): at once after a kill; rupture (mark): who dies of it bursts
---@field brings StarswarmState? a state it now leaves as well
---@field chance number? of bringing it, each hit (0.2: one in five)
---@field slow number? with brings = "slowed"
---@field with table<StarswarmState, "explode"|"double"|"heal"|"freeze"|"spread">? its reaction to a state
--- explode: ends the state and hurts all around; double: twice the damage; heal: a little health back;
--- freeze: it can't move for a moment; spread: bleeding or burning goes to all around

---------------------------------------------------------------------------
-- Mobs, bosses and dungeons
---------------------------------------------------------------------------

---The swarm: walks at the player and hurts by touch.
---@class StarswarmMob
---@field from string? the id of a mob to copy
---@field name string
---@field look string a sprite in Media/, without .tga: white, coloured by `color`
---@field size number the sprite's width in pixels
---@field color StarswarmColor
---@field r number the radius that touches and is hit, in pixels
---@field health number before the floor's `tough`
---@field speed number pixels a second (the player: 150)
---@field damage number to the player, a touch
---@field xp number in the gem it leaves
---@field shoot StarswarmShoot? with it, the mob keeps its distance and shoots

---@class StarswarmShoot
---@field range number from how far, in pixels
---@field every number seconds between shots
---@field aim number seconds it stands still first, as a warning
---@field speed number pixels a second
---@field damage number
---@field size number the shot's radius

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
---@field from string? the id of a boss to copy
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
---@field mob string a mob's id
---@field weight number how often it comes, against the others' weights
---@field after number? second of the floor from which it comes

---@class StarswarmFloor
---@field seconds number how long to survive
---@field tough number[] { as it begins, as it ends }: every mob's health times this
---@field every number[] { as it begins, as it ends }: seconds between mobs
---@field mobs StarswarmFloorMob[] the first one comes from second 0

---The same for every class. The player keeps their upgrades from floor to floor and starts over once the boss is beaten.
---@class StarswarmDungeon
---@field id string never change it: saves and `unlock` name it
---@field name string
---@field level number shown to the player; higher is harder
---@field floors StarswarmFloor[]
---@field boss string? a boss's id: comes at the end of the last floor
---@field endless boolean? one floor that never ends, and no boss

---------------------------------------------------------------------------
-- Adding one
---------------------------------------------------------------------------

game.StarswarmClasses, game.StarswarmDungeons = {}, {}                     -- lists, in the order added
game.StarswarmSpells, game.StarswarmMobs, game.StarswarmBosses = {}, {}, {} -- by id
game.StarswarmFrom = {}                                                     -- [entry] = the id it copies

local function merge(base, own)
	local out = {}
	for key, value in pairs(base) do out[key] = value end
	for key, value in pairs(own) do
		if value == false then
			out[key] = nil
		elseif type(value) == "table" and type(out[key]) == "table" and value[1] == nil then
			out[key] = merge(out[key], value)
		else
			out[key] = value
		end
	end
	return out
end

local function put(where, what, id, entry)
	if where[id] then error(("Starswarm: there are two %ss called %s"):format(what, id), 3) end
	local from = entry.from
	if from then
		if not where[from] then error(("Starswarm: %s %s is from %s, which is not there yet"):format(what, id, tostring(from)), 3) end
		entry = merge(where[from], entry)
		entry.from = nil
		game.StarswarmFrom[entry] = from
	end
	where[id] = entry
end

---@param id string
---@param mob StarswarmMob
function game.StarswarmMob(id, mob) put(game.StarswarmMobs, "mob", id, mob) end

---@param id string
---@param boss StarswarmBoss
function game.StarswarmBoss(id, boss) put(game.StarswarmBosses, "boss", id, boss) end

---@param dungeon StarswarmDungeon
function game.StarswarmDungeon(dungeon) table.insert(game.StarswarmDungeons, dungeon) end

---@param class StarswarmClass
function game.StarswarmClass(class)
	local ids = {}
	for i, spell in ipairs(class.spells or {}) do
		put(game.StarswarmSpells, "spell", spell.id, spell)
		ids[i] = spell.id
	end
	class.spells, class.starter = ids, ids[1]
	table.insert(game.StarswarmClasses, class)
end
