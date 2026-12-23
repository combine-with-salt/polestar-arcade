-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- The classes, each filled in on the same card, and the levels. A new class or spell is a new entry
-- here; Engine.lua knows only the parts.
--
-- A class: health (the closer it fights, the more), a health option and a swift option (faster, plus
-- one thing that happens by itself), its starter spell and the others in the order they are offered.
-- A spell with `boss` is offered once that boss is beaten.
--
-- A spell: a shape, an aim and one extra.
--   shape  shot   flies out                              size: its burst
--          fan    sweeps to one side at once             size: its reach
--          ring   bursts out around the player at once   size: its radius
--          zone   lies on the ground and hurts by ticks  size: its radius   lasts
--          orbit  circles the player for a while         size: its distance lasts, count
--          mark   sticks to enemies and hurts by ticks   size: its reach    lasts, count
--   aim    nearest | crowd | self
--   extra  burst (hurts those around the one hit) | follow | freeze | slow | wide | quick | heavy
--          (the last three are in the numbers alone)
--   damage a hit or a tick, at rank 1; every: seconds between uses; more: count gained a rank
-- One that hits many hurts each less.
local _, game = ...
local L = Polestar.L
local ICON = "Interface\\Icons\\"

game.StarswarmClasses = {
	{
		id = "mage", name = L["Mage"], color = { 0.5, 0.8, 1 }, health = 70,
		feel = L["Strikes from far away. Fragile."],
		starter = "fireball", spells = { "fireball", "frostnova", "missiles", "blizzard" },
		armor = { kind = "shield", name = L["Frost Armor"], icon = ICON .. "Spell_Frost_FrostArmor02",
			note = L["Heals 25. A shield that comes back, and slows what touches you"] },
		swift = { kind = "blink", name = L["Blink"], icon = ICON .. "Spell_Arcane_Blink",
			note = L["You move faster, and stay safe a second longer after a hit"] },
	},
	{
		id = "warrior", name = L["Warrior"], color = { 0.95, 0.68, 0.4 }, health = 120,
		feel = L["Fights up close. Tough."],
		starter = "cleave", spells = { "cleave", "thunderclap", "whirlwind", "rend" },
		armor = { kind = "leech", name = L["Bloodthirst"], icon = ICON .. "Spell_Nature_BloodLust",
			note = L["Heals 50 and adds 25 health. Each kill heals you a little"] },
		swift = { kind = "rage", name = L["Berserker Rage"], icon = ICON .. "Spell_Nature_AncestralGuardian",
			note = L["You move faster, and faster still with enemies close by"] },
	},
}

game.StarswarmSpells = {
	fireball = { shape = "shot", aim = "nearest", extra = "burst", damage = 2.1, every = 0.7, speed = 340, size = 36,
		name = L["Fireball"], icon = ICON .. "Spell_Fire_FlameBolt", color = { 1, 0.54, 0.24 },
		note = L["Flies at the nearest enemy and bursts"] },
	frostnova = { shape = "ring", aim = "self", extra = "freeze", damage = 2, every = 3.4, size = 84, lasts = 1.4,
		name = L["Frost Nova"], icon = ICON .. "Spell_Frost_FrostNova", color = { 0.5, 0.82, 1 },
		note = L["Hurts and freezes everything around you"] },
	missiles = { shape = "shot", aim = "nearest", extra = "follow", damage = 1.2, every = 1.3, speed = 290, count = 3, more = 0.5,
		name = L["Arcane Missiles"], icon = ICON .. "Spell_Nature_StarFall", color = { 0.78, 0.6, 1 },
		note = L["A quick volley that follows its target"] },
	blizzard = { shape = "zone", aim = "crowd", extra = "wide", damage = 0.9, every = 4.5, size = 66, lasts = 3, boss = "giantbat",
		name = L["Blizzard"], icon = ICON .. "Spell_Frost_IceStorm", color = { 0.7, 0.9, 1 },
		note = L["Ice rains on the thickest crowd"] },
	cleave = { shape = "fan", aim = "nearest", extra = "wide", damage = 1.9, every = 0.75, size = 74, arc = 1.05,
		name = L["Cleave"], icon = ICON .. "Ability_Warrior_Cleave", color = { 1, 0.9, 0.7 },
		note = L["A wide swing at the nearest enemies"] },
	thunderclap = { shape = "ring", aim = "self", extra = "slow", damage = 1.8, every = 3.2, size = 90, lasts = 2,
		name = L["Thunder Clap"], icon = ICON .. "Spell_Nature_ThunderClap", color = { 1, 0.88, 0.45 },
		note = L["Hurts and slows everything around you"] },
	whirlwind = { shape = "orbit", aim = "self", extra = "quick", damage = 1.3, every = 4.2, size = 56, lasts = 2.2, count = 2, more = 0.5,
		name = L["Whirlwind"], icon = ICON .. "Ability_Whirlwind", color = { 0.9, 0.92, 1 },
		note = L["Blades spin around you for a moment"] },
	rend = { shape = "mark", aim = "nearest", extra = "heavy", damage = 1.1, every = 1.6, size = 115, lasts = 4, count = 2, more = 0.5, boss = "giantbat",
		name = L["Rend"], icon = ICON .. "Ability_Gouge", color = { 1, 0.35, 0.4 },
		note = L["Enemies near you keep bleeding"] },
}

-- The levels in order, then the endless one. tough: enemy health; ramp: seconds until it has doubled;
-- from, to: seconds between enemies as the level begins and as it ends (or, endless, after `length`);
-- swarm: { kind, from which second, weight }.
game.StarswarmLevels = {
	{ length = 75, tough = 1, ramp = 110, from = 0.8, to = 0.42, swarm = { { "bat", 0, 3 }, { "ghoul", 30, 1 } } },
	{ length = 75, tough = 1.1, ramp = 95, from = 0.75, to = 0.36, swarm = { { "bat", 0, 3 }, { "ghoul", 10, 2 } } },
	{ length = 75, tough = 1.2, ramp = 85, from = 0.7, to = 0.33, boss = "giantbat", swarm = { { "bat", 0, 2 }, { "ghoul", 5, 2 } } },
	endless = { length = 180, endless = true, tough = 1.1, ramp = 70, from = 0.75, to = 0.16,
		swarm = { { "bat", 0, 3 }, { "ghoul", 10, 3 }, { "brute", 60, 1 } } },
}
