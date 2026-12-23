-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- The Warrior. What each field means is in Data.lua; docs/starswarm/classes/warrior.md shows every rank, made from this file.
local _, game = ...
local L = Polestar.L
local ICON = "Interface\\Icons\\"

game.StarswarmClass({
	id = "warrior",
	name = L["Warrior"],
	icon = ICON .. "ClassIcon_Warrior",
	color = { 0.95, 0.68, 0.4 },
	health = 120,
	feel = L["Fights up close. Tough."],
	armor = { kind = "leech", name = L["Bloodthirst"], icon = ICON .. "Spell_Nature_BloodLust",
		note = L["More health, and each kill heals you a little"] },
	swift = { kind = "rage", name = L["Berserker Rage"], icon = ICON .. "Spell_Nature_AncestralGuardian",
		note = L["You move faster, and faster still with enemies close by"] },

	-- Rend and Cleave make enemies bleed, for Thunder Clap, Whirlwind and Execute. Thunder Clap and Whirlwind slow, for Mortal Strike.
	spells = {
		{
			id = "cleave",
			name = L["Cleave"], icon = ICON .. "Ability_Warrior_Cleave", color = { 1, 0.9, 0.7 },
			note = L["A wide swing at the nearest enemies"],
			shape = "fan", aim = "nearest",
			damage = 17, every = 0.75, size = 74, arc = 1.05,
			mastery = { name = L["Full Swing"], note = L["Makes enemies bleed, and every third swing goes all the way round"],
				does = "round", brings = "bleeding" },
		},
		{
			id = "thunderclap",
			name = L["Thunder Clap"], icon = ICON .. "Spell_Nature_ThunderClap", color = { 1, 0.88, 0.45 },
			note = L["Hurts and slows everything around you"],
			shape = "ring", aim = "self", brings = "slowed", slow = 0.45,
			damage = 18, every = 3.2, size = 90, lasts = 2,
			mastery = { name = L["Aftershock"], note = L["Slows for longer, and spreads bleeding"],
				lasts = 1.5, with = { bleeding = "spread" } },
		},
		{
			id = "whirlwind",
			name = L["Whirlwind"], icon = ICON .. "Ability_Whirlwind", color = { 0.9, 0.92, 1 },
			note = L["Blades spin around you for a moment"],
			shape = "orbit", aim = "self",
			damage = 13, every = 4.2, size = 56, lasts = 2.2, count = 2, more = 0.5,
			mastery = { name = L["Bloodstorm"], note = L["Its cuts slow, and cutting a bleeding enemy heals you"],
				brings = "slowed", slow = 0.3, with = { bleeding = "heal" } },
		},
		{
			id = "rend", unlock = "roost",
			name = L["Rend"], icon = ICON .. "Ability_Gouge", color = { 1, 0.35, 0.4 },
			note = L["Enemies near you keep bleeding"],
			shape = "mark", aim = "nearest", brings = "bleeding",
			damage = 11, every = 1.6, size = 115, lasts = 4, count = 2, more = 0.5,
			mastery = { name = L["Rupture"], note = L["Enemies that die of it burst and hurt the others"],
				does = "rupture" },
		},
		{
			id = "execute", unlock = "crypt",
			name = L["Execute"], icon = ICON .. "INV_Sword_48", color = { 1, 0.45, 0.35 },
			note = L["Strikes the weakest enemy near you, and kills it if it is nearly dead"],
			shape = "strike", aim = "weakest", extra = "finisher",
			damage = 45, every = 1.8, size = 110,
			mastery = { name = L["Sudden Death"], note = L["Strikes again at once after a kill, and bleeding enemies take double"],
				does = "again", with = { bleeding = "double" } },
		},
		{
			id = "mortalstrike", unlock = "pit",
			name = L["Mortal Strike"], icon = ICON .. "Ability_Warrior_SavageBlow", color = { 1, 0.75, 0.3 },
			note = L["One heavy blow to the toughest enemy near you"],
			shape = "strike", aim = "toughest",
			damage = 110, every = 2.6, size = 105,
			mastery = { name = L["Colossus"], note = L["Strikes two at once, and slowed enemies take double"],
				count = 1, with = { slowed = "double" } },
		},
	},
})
