# Adding to Starswarm

Everything you meet in Starswarm is an entry in one of two files. To add something, copy a template below, fill it in, and run the check. You don't need to change any other code.

| To add | Edit | List |
|---|---|---|
| A mob | `games/starswarm/Dungeons.lua` | `game.StarswarmMobs` |
| A boss | `games/starswarm/Dungeons.lua` | `game.StarswarmBosses` |
| A dungeon | `games/starswarm/Dungeons.lua` | `game.StarswarmDungeons` |
| A spell | `games/starswarm/Classes.lua` | `game.StarswarmSpells` |
| A class | `games/starswarm/Classes.lua` | `game.StarswarmClasses` |

Every field is described at the top of each file, as `---@class` types that editors with the Lua language server also check.

## Check it

```
lua5.1 tools/test_starswarm.lua
```

It names the entry and the field when something is wrong, such as `dungeon crypt, floor 2: there is no mob skul`. Then a computer player clears every dungeon with every class and prints how often it died. Use those numbers to compare: a new dungeon should be a little harder than the one before it, for every class.

## A mob

```lua
	wisp = { name = L["Wisp"], look = "dot", size = 24, color = { 0.6, 1, 0.8 },
		r = 9, health = 12, speed = 80, damage = 8, xp = 1 },
```

`look` is a picture in `games/starswarm/Media/`. The pictures are white, so one picture in another colour and size makes another mob. The player moves at 150, so a mob near that speed is hard to escape.

## A boss

```lua
	wispking = { name = L["Wisp King"], look = "giantskull", size = 130, color = { 0.6, 1, 0.8 },
		r = 40, health = 3000, speed = 45, damage = 20, chase = 2.2,
		moves = {
			{ kind = "slam", aim = 1, size = 130, damage = 30 },
			{ kind = "swoop", aim = 0.9, speed = 470 },
			{ kind = "call", aim = 0.9, mob = "wisp", count = 5 },
		} },
```

It walks at the player for `chase` seconds, warns for `aim` seconds, does the next move in the list, and begins again.

## A dungeon

```lua
	{
		id = "grove", name = L["Wisp Grove"], level = 4, boss = "wispking",
		floors = {
			{ seconds = 60, tough = { 1, 1.5 }, every = { 0.8, 0.45 }, mobs = { { mob = "wisp", weight = 3 }, { mob = "ghoul", weight = 1, after = 20 } } },
			{ seconds = 60, tough = { 1.5, 2.2 }, every = { 0.5, 0.3 }, mobs = { { mob = "wisp", weight = 2 }, { mob = "ghoul", weight = 2 } } },
		},
	},
```

- Dungeons open in the order of the list. Keep the endless one last, and give it the highest `level`.
- `tough` multiplies every mob's health, and `every` is the seconds between mobs. Both run from the first number to the second over the floor.
- A mob with `weight` 3 comes three times as often as one with 1. `after` holds it back until that second.
- Every dungeon needs a spell for each class to learn there (see `unlock` below).
- The class screen has room for six dungeons, the endless one included.

## A spell

```lua
	arcaneblast = { shape = "strike", aim = "nearest", extra = "heavy", damage = 60, every = 1.8, size = 120, unlock = "grove",
		name = L["Arcane Blast"], icon = ICON .. "Spell_Arcane_Blast", color = { 0.8, 0.6, 1 },
		note = L["Strikes the nearest enemy"],
		mastery = { name = L["Overload"], note = L["Strikes two at once"], count = 1 } },
```

Then add its id to the class's `spells`, which has room for eight. `unlock` is the id of the dungeon whose boss teaches it; without `unlock`, the class has it from the start. The tooltips and the numbers shown at a level up are made from these fields.

### Rank 5 and synergies

At rank 5 a spell becomes its `mastery`. It can change a number (`size`, `lasts`, `count`) and add one new thing (`does`). Synergies come from states that enemies are in. Any spell may bring the state, and only the spell at rank 5 has to know what to do with it.

| State | Brought by | What rank 5 spells do with it |
|---|---|---|
| Frozen | Frost Nova, Blizzard at rank 5, Cone of Cold at rank 5 | Fireball: it explodes (`shatter`). Mortal Strike: double damage (`crush`) |
| Slowed | Cone of Cold, Thunder Clap, Frost Armor | Cone of Cold: it freezes (`deepen`). Mortal Strike: double damage (`crush`) |
| Bleeding | Rend | Thunder Clap: all it hits bleed (`spread`). Whirlwind: cutting it heals you (`drink`). Rend: it bursts as it dies (`rupture`) |
| On fire | Pyroblast at rank 5 (`ignite`) | The fire jumps to enemies close by |

Keep a new one to a single sentence, like the ones above. If it needs a second, it is too much.

## A class

```lua
	{
		id = "shaman", name = L["Shaman"], color = { 0.35, 0.6, 1 }, health = 95,
		feel = L["Fights at middle distance."],
		starter = "lightningbolt", spells = { "lightningbolt", "chainlightning", "flameshock" },
		armor = { kind = "shield", name = L["Stoneskin"], icon = ICON .. "Spell_Nature_StoneSkinTotem", note = L["A shield that comes back"] },
		swift = { kind = "rage", name = L["Ghost Wolf"], icon = ICON .. "Spell_Nature_SpiritWolf", note = L["You move faster, more so in a crowd"] },
	},
```

The class screen has room for two classes today, so a third also needs a change to `build()` in `games/starswarm/Window.lua`. A new `shape`, `extra`, boss move, or health or speed `kind` is a new rule, and those are in `games/starswarm/Engine.lua`.
