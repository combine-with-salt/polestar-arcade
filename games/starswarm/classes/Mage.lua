-- Starswarm by combine-with-salt, a survivors game in Polestar's Arcade (Polestar_Arcade/games/starswarm).
-- GPL-3.0-only, as Polestar: see LICENSE-GPL-3.0.txt in the addon's folder.
-- The Mage. What each field means is in Data.lua; docs/starswarm/classes/mage.md shows every rank, made from this file.
local _, game = ...
local L = Polestar.L
local ICON = "Interface\\Icons\\"

game.StarswarmClass({
	id = "mage",
	name = L["Mage"],
	icon = ICON .. "ClassIcon_Mage",
	color = { 0.5, 0.8, 1 },
	health = 70,
	feel = L["Strikes from far away. Fragile."],
	armor = { kind = "shield", slow = 0.45, name = L["Frost Armor"], icon = ICON .. "Spell_Frost_FrostArmor02",
		note = L["A shield that comes back, and slows what touches you"] },
	swift = { kind = "blink", name = L["Blink"], icon = ICON .. "Spell_Arcane_Blink",
		note = L["You move faster, and stay safe a second longer after a hit"] },

	-- Fire makes the frozen explode. Frost freezes the slowed. Frost Nova and Arcane Missiles hit the burning twice as hard.
	spells = {
		{
			id = "fireball",
			name = L["Fireball"], icon = ICON .. "Spell_Fire_FlameBolt", color = { 1, 0.54, 0.24 },
			note = L["Flies at the nearest enemy and bursts"],
			shape = "shot", aim = "nearest", extra = "burst",
			damage = 23, every = 0.7, speed = 340, size = 36,
			mastery = { name = L["Shatter"], note = L["A wider burst that sets fire, and frozen enemies explode"],
				size = 1.3, brings = "burning", with = { frozen = "explode" } },
		},
		{
			id = "frostnova",
			name = L["Frost Nova"], icon = ICON .. "Spell_Frost_FrostNova", color = { 0.5, 0.82, 1 },
			note = L["Hurts and freezes everything around you"],
			shape = "ring", aim = "self", brings = "frozen",
			damage = 20, every = 3.4, size = 84, lasts = 1.4,
			mastery = { name = L["Echo"], note = L["A second nova follows the first, and burning enemies take double"],
				does = "echo", with = { burning = "double" } },
		},
		{
			id = "missiles",
			name = L["Arcane Missiles"], icon = ICON .. "Spell_Nature_StarFall", color = { 0.78, 0.6, 1 },
			note = L["A quick volley that follows its target"],
			shape = "shot", aim = "nearest", extra = "follow",
			damage = 13, every = 1.3, speed = 290, count = 3, more = 0.34,
			mastery = { name = L["Seekers"], note = L["Each kill sends out another, and burning enemies take double"],
				does = "reseek", with = { burning = "double" } },
		},
		{
			id = "blizzard", unlock = "roost",
			name = L["Blizzard"], icon = ICON .. "Spell_Frost_IceStorm", color = { 0.7, 0.9, 1 },
			note = L["Ice rains on the thickest crowd and slows it"],
			shape = "zone", aim = "crowd", brings = "slowed", slow = 0.3,
			damage = 11, every = 4.5, size = 66, lasts = 3,
			mastery = { name = L["Whiteout"], note = L["Now and then freezes enemies inside it"],
				brings = "frozen", chance = 0.2 },
		},
		{
			id = "coneofcold", unlock = "crypt",
			name = L["Cone of Cold"], icon = ICON .. "Spell_Frost_Glacier", color = { 0.6, 0.88, 1 },
			note = L["Hurts everything in the way you move, and slows it to a crawl"],
			shape = "fan", aim = "move", brings = "slowed", slow = 0.75,
			damage = 50, every = 2, size = 130, arc = 0.75, lasts = 3,
			mastery = { name = L["Flash Freeze"], note = L["Reaches farther, and freezes enemies that are already slowed"],
				size = 1.2, with = { slowed = "freeze" } },
		},
		{
			id = "pyroblast", unlock = "pit",
			name = L["Pyroblast"], icon = ICON .. "Spell_Fire_Fireball02", color = { 1, 0.4, 0.15 },
			note = L["A huge fireball at the toughest enemy, through all in its way"],
			shape = "shot", aim = "toughest", extra = "pierce",
			damage = 130, every = 4, speed = 260, size = 15,
			mastery = { name = L["Wildfire"], note = L["Sets fire to all it hits, and frozen enemies explode"],
				brings = "burning", with = { frozen = "explode" } },
		},
	},
})
