-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- The Shaman. What each field means is in Data.lua; docs/starswarm/classes/shaman.md shows every rank, made from this file.
local _, game = ...
local L = Polestar.L
local ICON = "Interface\\Icons\\"

game.StarswarmClass({
	id = "shaman",
	name = L["Shaman"],
	icon = ICON .. "ClassIcon_Shaman",
	color = { 0.25, 0.6, 1 },
	health = 95,
	feel = L["Fights around totems."],
	armor = { kind = "totem", name = L["Healing Stream"], icon = ICON .. "INV_Spear_04",
		note = L["Stay near the totem to heal. Enemies near it get wet"] },
	swift = { kind = "wolf", name = L["Ghost Wolf"], icon = ICON .. "Spell_Nature_SpiritWolf",
		note = L["You move faster, and faster still when nothing is close"] },

	-- Water makes enemies wet, for lightning. Fire makes them burn, for Fire Nova Totem and for steam.
	spells = {
		{
			id = "lightningbolt",
			name = L["Lightning Bolt"], icon = ICON .. "Spell_Nature_Lightning", color = { 0.62, 0.85, 1 },
			note = L["Flies at the nearest enemy, through all in its way"],
			shape = "shot", aim = "nearest", extra = "pierce",
			damage = 24, every = 0.75, speed = 430, size = 7,
			mastery = { name = L["Overload"], note = L["Throws two bolts, and wet enemies take double"],
				count = 1, with = { wet = "double" } },
		},
		{
			id = "chainlightning",
			name = L["Chain Lightning"], icon = ICON .. "Spell_Nature_ChainLightning", color = { 0.5, 0.75, 1 },
			note = L["Strikes the nearest enemy and jumps to others"],
			shape = "strike", aim = "nearest", extra = "jump",
			damage = 21, every = 1.6, size = 130, count = 3, more = 0.5,
			mastery = { name = L["Conduction"], note = L["Jumps to two more, and stuns wet enemies"],
				count = 2, with = { wet = "freeze" } },
		},
		{
			id = "searingtotem",
			name = L["Searing Totem"], icon = ICON .. "Spell_Fire_SearingTotem", color = { 1, 0.6, 0.25 },
			note = L["Stands where you were and shoots the nearest enemy"],
			shape = "totem", aim = "nearest",
			damage = 16, every = 6, beat = 0.55, speed = 330, size = 170, lasts = 6,
			mastery = { name = L["Totemic Fury"], note = L["Stands half as long again, and sets fire to what it hits"],
				lasts = 1.5, brings = "burning" },
		},
		{
			id = "watershield", unlock = "roost",
			name = L["Water Shield"], icon = ICON .. "Ability_Shaman_WaterShield", color = { 0.3, 0.65, 1 },
			note = L["Globes of water circle you, and make enemies wet"],
			shape = "orbit", aim = "self", look = "dot", brings = "wet",
			damage = 13, every = 4.4, size = 60, lasts = 2.6, count = 2, more = 0.5,
			mastery = { name = L["Steam"], note = L["One more globe, and burning enemies burst into steam"],
				count = 1, with = { burning = "explode" } },
		},
		{
			id = "flameshock", unlock = "crypt",
			name = L["Flame Shock"], icon = ICON .. "Spell_Fire_FlameShock", color = { 1, 0.45, 0.2 },
			note = L["Sets fire to the toughest enemy near you. The fire jumps to others"],
			shape = "mark", aim = "toughest", brings = "burning",
			damage = 11, every = 2.5, size = 160, lasts = 4, count = 1,
			mastery = { name = L["Eruption"], note = L["Burns two at once, and enemies that die of it erupt"],
				count = 1, does = "rupture" },
		},
		{
			id = "firenovatotem", unlock = "pit",
			name = L["Fire Nova Totem"], icon = ICON .. "Spell_Fire_SealOfFire", color = { 1, 0.5, 0.15 },
			note = L["Stands where you were for a moment, then goes off"],
			shape = "totem", aim = "self", extra = "blast",
			damage = 70, every = 3.8, size = 95, lasts = 1,
			mastery = { name = L["Aftershocks"], note = L["Goes off twice, and burning enemies take double"],
				does = "echo", with = { burning = "double" } },
		},
	},
})
