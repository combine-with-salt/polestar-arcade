-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- The classes and their spells. All of it is data: a new class or spell is a new entry here, and
-- docs/starswarm.md has blank ones to copy. The dungeons are in Dungeons.lua.
local _, game = ...
local L = Polestar.L
local ICON = "Interface\\Icons\\"

---The one health option of a class.
---@class StarswarmArmor
---@field kind "shield"|"leech" shield: comes back when not hit, slows who touches it; leech: more health, kills heal
---@field name string
---@field icon string
---@field note string

---The one speed option of a class: always faster, plus one thing that happens by itself.
---@class StarswarmSwift
---@field kind "blink"|"rage" blink: safe for longer after a hit; rage: faster still with enemies close
---@field name string
---@field icon string
---@field note string

---@class StarswarmClass
---@field id string never change it: saves name it
---@field name string
---@field color StarswarmColor
---@field health number the closer it fights, the more: 70 far, 95 middle, 120 close
---@field feel string how it wants the player to move, in a few words
---@field starter string the one spell a dungeon begins with
---@field spells string[] every spell, the starter included, in the order shown (room for eight)
---@field armor StarswarmArmor
---@field swift StarswarmSwift

---What a spell becomes at rank 5. `size`, `lasts` and `count` change its numbers, `does` adds one new thing.
---The ones that need a state (frozen, slowed, bleeding) are the synergies: any spell may bring the state.
---@class StarswarmMastery
---@field name string
---@field note string
---@field size number? times the size
---@field lasts number? times the seconds
---@field count number? this many more
---@field does nil|"shatter"|"reseek"|"ignite"|"echo"|"spread"|"round"|"deepen"|"freeze"|"drink"|"rupture"|"again"|"crush"
--- shot: shatter (a frozen enemy it hits explodes), reseek (with follow: a kill sends out another), ignite (fire that jumps to others);
--- ring: echo (casts twice), spread (one bleeding enemy makes all it hits bleed); fan: round (every third is a full circle),
--- deepen (freezes the slowed); zone: freeze (at random, those inside); orbit: drink (cutting the bleeding heals);
--- mark: rupture (who dies with it bursts); strike: again (at once after a kill), crush (double to the slowed and frozen)

---A spell: a shape, an aim and one extra. One that hits many should hurt each less.
---@class StarswarmSpell
---@field name string
---@field icon string
---@field color StarswarmColor
---@field note string what it does, in one line
---@field unlock string? the id of the dungeon that teaches it; without one it is there from the start
---@field mastery StarswarmMastery
---@field shape "shot"|"fan"|"ring"|"zone"|"orbit"|"mark"|"strike"
--- shot: flies out; fan: sweeps to one side at once; ring: bursts out around the player at once;
--- zone: lies on the ground and hurts twice a second; orbit: circles the player for a while;
--- mark: sticks to enemies and hurts twice a second; strike: hits one enemy at once
---@field aim "nearest"|"toughest"|"weakest"|"crowd"|"move"|"self"
--- ring and orbit are always "self", zone "crowd", mark "nearest"; "move" (the way the player last moved) is for fan
---@field extra "burst"|"follow"|"pierce"|"freeze"|"slow"|"finisher"|"wide"|"quick"|"heavy"
--- burst, follow, pierce: for shot; freeze, slow: for ring and fan; finisher: for strike, kills what is nearly dead;
--- wide, quick, heavy: in the numbers alone
---@field damage number a hit or a tick, at rank 1; each rank adds 40% of it
---@field every number seconds between casts at rank 1; each rank takes 7% off
---@field size number? shot: its burst, or its own radius with pierce; orbit: its distance; the others: radius or reach
---@field speed number? shot: pixels a second
---@field arc number? fan: how far to each side, in radians
---@field lasts number? seconds: zone, orbit, mark, and what freezes or slows
---@field count number? shots, blades or enemies marked at once
---@field more number? count gained a rank (0.5: one every second rank)

---@type StarswarmClass[]
game.StarswarmClasses = {
	{
		id = "mage", name = L["Mage"], color = { 0.5, 0.8, 1 }, health = 70,
		feel = L["Strikes from far away. Fragile."],
		starter = "fireball", spells = { "fireball", "frostnova", "missiles", "blizzard", "coneofcold", "pyroblast" },
		armor = { kind = "shield", name = L["Frost Armor"], icon = ICON .. "Spell_Frost_FrostArmor02",
			note = L["A shield that comes back, and slows what touches you"] },
		swift = { kind = "blink", name = L["Blink"], icon = ICON .. "Spell_Arcane_Blink",
			note = L["You move faster, and stay safe a second longer after a hit"] },
	},
	{
		id = "warrior", name = L["Warrior"], color = { 0.95, 0.68, 0.4 }, health = 120,
		feel = L["Fights up close. Tough."],
		starter = "cleave", spells = { "cleave", "thunderclap", "whirlwind", "rend", "execute", "mortalstrike" },
		armor = { kind = "leech", name = L["Bloodthirst"], icon = ICON .. "Spell_Nature_BloodLust",
			note = L["More health, and each kill heals you a little"] },
		swift = { kind = "rage", name = L["Berserker Rage"], icon = ICON .. "Spell_Nature_AncestralGuardian",
			note = L["You move faster, and faster still with enemies close by"] },
	},
}

---@type table<string, StarswarmSpell>
game.StarswarmSpells = {
	fireball = { shape = "shot", aim = "nearest", extra = "burst", damage = 23, every = 0.7, speed = 340, size = 36,
		name = L["Fireball"], icon = ICON .. "Spell_Fire_FlameBolt", color = { 1, 0.54, 0.24 },
		note = L["Flies at the nearest enemy and bursts"],
		mastery = { name = L["Shatter"], note = L["A wider burst, and frozen enemies explode"], size = 1.3, does = "shatter" } },
	frostnova = { shape = "ring", aim = "self", extra = "freeze", damage = 20, every = 3.4, size = 84, lasts = 1.4,
		name = L["Frost Nova"], icon = ICON .. "Spell_Frost_FrostNova", color = { 0.5, 0.82, 1 },
		note = L["Hurts and freezes everything around you"],
		mastery = { name = L["Echo"], note = L["A second nova follows the first"], does = "echo" } },
	missiles = { shape = "shot", aim = "nearest", extra = "follow", damage = 13, every = 1.3, speed = 290, count = 3, more = 0.5,
		name = L["Arcane Missiles"], icon = ICON .. "Spell_Nature_StarFall", color = { 0.78, 0.6, 1 },
		note = L["A quick volley that follows its target"],
		mastery = { name = L["Seekers"], note = L["One more missile, and each kill sends out another"], count = 1, does = "reseek" } },
	blizzard = { shape = "zone", aim = "crowd", extra = "wide", damage = 11, every = 4.5, size = 66, lasts = 3, unlock = "roost",
		name = L["Blizzard"], icon = ICON .. "Spell_Frost_IceStorm", color = { 0.7, 0.9, 1 },
		note = L["Ice rains on the thickest crowd"],
		mastery = { name = L["Whiteout"], note = L["Now and then freezes enemies inside it"], does = "freeze" } },
	coneofcold = { shape = "fan", aim = "move", extra = "slow", damage = 30, every = 2.2, size = 120, arc = 0.6, lasts = 2, unlock = "crypt",
		name = L["Cone of Cold"], icon = ICON .. "Spell_Frost_Glacier", color = { 0.6, 0.88, 1 },
		note = L["Slows and hurts everything in the way you move"],
		mastery = { name = L["Flash Freeze"], note = L["Freezes enemies that are already slowed"], does = "deepen" } },
	pyroblast = { shape = "shot", aim = "toughest", extra = "pierce", damage = 130, every = 4, speed = 260, size = 15, unlock = "pit",
		name = L["Pyroblast"], icon = ICON .. "Spell_Fire_Fireball02", color = { 1, 0.4, 0.15 },
		note = L["A huge fireball at the toughest enemy, through all in its way"],
		mastery = { name = L["Wildfire"], note = L["Sets enemies on fire, and the fire jumps to others close by"], does = "ignite" } },
	cleave = { shape = "fan", aim = "nearest", extra = "wide", damage = 17, every = 0.75, size = 74, arc = 1.05,
		name = L["Cleave"], icon = ICON .. "Ability_Warrior_Cleave", color = { 1, 0.9, 0.7 },
		note = L["A wide swing at the nearest enemies"],
		mastery = { name = L["Full Swing"], note = L["Every third swing goes all the way round"], does = "round" } },
	thunderclap = { shape = "ring", aim = "self", extra = "slow", damage = 18, every = 3.2, size = 90, lasts = 2,
		name = L["Thunder Clap"], icon = ICON .. "Spell_Nature_ThunderClap", color = { 1, 0.88, 0.45 },
		note = L["Hurts and slows everything around you"],
		mastery = { name = L["Aftershock"], note = L["Slows for longer, and spreads bleeding to all it hits"], lasts = 1.5, does = "spread" } },
	whirlwind = { shape = "orbit", aim = "self", extra = "quick", damage = 13, every = 4.2, size = 56, lasts = 2.2, count = 2, more = 0.5,
		name = L["Whirlwind"], icon = ICON .. "Ability_Whirlwind", color = { 0.9, 0.92, 1 },
		note = L["Blades spin around you for a moment"],
		mastery = { name = L["Bloodstorm"], note = L["One more blade, and cutting a bleeding enemy heals you"], count = 1, does = "drink" } },
	rend = { shape = "mark", aim = "nearest", extra = "heavy", damage = 11, every = 1.6, size = 115, lasts = 4, count = 2, more = 0.5, unlock = "roost",
		name = L["Rend"], icon = ICON .. "Ability_Gouge", color = { 1, 0.35, 0.4 },
		note = L["Enemies near you keep bleeding"],
		mastery = { name = L["Rupture"], note = L["Enemies that die bleeding burst and hurt the others"], does = "rupture" } },
	execute = { shape = "strike", aim = "weakest", extra = "finisher", damage = 45, every = 1.8, size = 110, unlock = "crypt",
		name = L["Execute"], icon = ICON .. "INV_Sword_48", color = { 1, 0.45, 0.35 },
		note = L["Strikes the weakest enemy near you, and kills it if it is nearly dead"],
		mastery = { name = L["Sudden Death"], note = L["After a kill it strikes again at once"], does = "again" } },
	mortalstrike = { shape = "strike", aim = "toughest", extra = "heavy", damage = 110, every = 2.6, size = 105, unlock = "pit",
		name = L["Mortal Strike"], icon = ICON .. "Ability_Warrior_SavageBlow", color = { 1, 0.75, 0.3 },
		note = L["One heavy blow to the toughest enemy near you"],
		mastery = { name = L["Colossus"], note = L["Strikes two at once, and slowed enemies take double"], count = 1, does = "crush" } },
}
