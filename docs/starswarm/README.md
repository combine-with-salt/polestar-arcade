# Starswarm: read it, change it, add to it

Every class and every dungeon is one file of plain data. Change a number, run two commands, and see what it did.

| Read | Change |
|---|---|
| [Mage](classes/mage.md) | `games/starswarm/classes/Mage.lua` |
| [Warrior](classes/warrior.md) | `games/starswarm/classes/Warrior.lua` |
| [Shaman](classes/shaman.md) | `games/starswarm/classes/Shaman.lua` |
| [Bat Roost](dungeons/roost.md) | `games/starswarm/dungeons/BatRoost.lua` |
| [Bone Crypt](dungeons/crypt.md) | `games/starswarm/dungeons/BoneCrypt.lua` |
| [Ember Pit](dungeons/pit.md) | `games/starswarm/dungeons/EmberPit.lua` |
| [Endless](dungeons/endless.md) | `games/starswarm/dungeons/Endless.lua` |
| [Every mob and boss](dungeons/all-mobs.md) | `games/starswarm/dungeons/Common.lua` has the ones made to be shared |

The pages on the left are made from the files on the right, so change the files and never the pages. What each field means is in `games/starswarm/Data.lua`, as `---@class` types that editors with the Lua language server also check.

## After a change

```
lua5.1 tools/test_starswarm.lua
lua5.1 tools/starswarm_docs.lua
```

The first names the entry and the field when something is wrong, such as `dungeon crypt, floor 2: there is no mob skul`. Then a computer player clears every dungeon with every class and prints how often it died. Compare those numbers with the ones from before your change. The second makes the pages again.

## Copy and change: `from`

A mob, a boss or a spell can begin as a copy of another. Write only what differs:

```lua
game.StarswarmMob("frostwatcher", {
	from = "watcher",
	name = L["Frost Watcher"], color = { 0.6, 0.85, 1 },
	shoot = { damage = 16 },
})
```

This one looks, walks and aims as a Watcher, and its shot hurts more.

- A table of named fields, such as `shoot` or a spell's `mastery`, is copied and changed the same way. A list, such as `color` or a boss's `moves`, is replaced whole.
- `false` takes a field away: `shoot = false` makes a Watcher that only walks.
- The one you copy must be there already. `Common.lua` is loaded before the dungeons, and the dungeons in their order in `Polestar_Arcade.toc`.
- A change to the original reaches every copy that doesn't say otherwise.

## A mob

```lua
game.StarswarmMob("wisp", {
	name = L["Wisp"], look = "dot", size = 24, color = { 0.6, 1, 0.8 },
	r = 9, health = 12, speed = 80, damage = 8, xp = 1,
})
```

`look` is a picture in `games/starswarm/Media/`. The pictures are white, so one picture in another colour and size makes another mob. The player moves at 150, so a mob near that speed is hard to escape.

A mob with `shoot` keeps its distance. It stands still to aim, a red ring closes on it, and it shoots at where the player is at that moment. Keep these rare, with a `weight` of about 0.1.

## A boss

```lua
game.StarswarmBoss("wispking", {
	name = L["Wisp King"], look = "giantskull", size = 130, color = { 0.6, 1, 0.8 },
	r = 40, health = 3000, speed = 45, damage = 20, chase = 2.2,
	moves = {
		{ kind = "slam", aim = 1, size = 130, damage = 30 },
		{ kind = "swoop", aim = 0.9, speed = 470 },
		{ kind = "call", aim = 0.9, mob = "wisp", count = 5 },
	},
})
```

It walks at the player for `chase` seconds, warns for `aim` seconds, does the next move in the list, and begins again.

## A dungeon

```lua
game.StarswarmDungeon({
	id = "grove", name = L["Wisp Grove"], level = 4, boss = "wispking",
	floors = {
		{
			seconds = 60, tough = { 1, 1.5 }, every = { 0.6, 0.3 },
			mobs = {
				{ mob = "wisp", weight = 3 },
				{ mob = "ghoul", weight = 1, after = 20 },
			},
		},
	},
})
```

- Copy a file in `dungeons/`, and add the new one to `Polestar_Arcade.toc`. Dungeons open in that order. Keep `Endless.lua` last, and give it the highest `level`.
- `tough` multiplies every mob's health, and `every` is the seconds between mobs. Both run from the first number to the second over the floor.
- A mob with `weight` 3 comes three times as often as one with 1. `after` holds it back until that second.
- Every dungeon needs a spell for each class to learn there (see `unlock` below).
- The dungeon screen has room for six, the endless one included.

## A spell

Spells are inside their class's file, in the order they are shown. The first is the one a dungeon begins with.

```lua
		{
			id = "arcaneblast", unlock = "grove",
			name = L["Arcane Blast"], icon = ICON .. "Spell_Arcane_Blast", color = { 0.8, 0.6, 1 },
			note = L["Strikes the nearest enemy"],
			shape = "strike", aim = "nearest",
			damage = 60, every = 1.8, size = 120,
			mastery = { name = L["Overload"], note = L["Strikes two at once, and burning enemies take double"],
				count = 1, with = { burning = "double" } },
		},
```

- `unlock` is the id of the dungeon whose boss teaches it. Without it, the class has the spell from the start.
- Each rank adds 40% of rank 1's damage and 7% of its size, and casts 7% sooner. `grow = { damage = 0.3 }` changes that for one spell.
- `shape = "totem"` stands where the player was and shoots every `beat` seconds, or goes off once with `extra = "blast"`.
- A name has room for 16 letters.
- A class has room for eight spells. The tooltips and the numbers at a level up are made from these fields.

### Rank 5 and synergies

At rank 5 a spell becomes its `mastery`, which is one sentence. It does something good alone, and at best one reaction to a state enemies are in.

- **States:** `frozen`, `slowed`, `bleeding`, `burning` and `wet`. A spell leaves one with `brings`. With `slowed`, `slow` says by how much: `slow = 0.75` takes away 75% of an enemy's speed. When two slows meet, the stronger stays. Bosses feel about half.
- **Reactions:** `with = { frozen = "explode" }`. The others are `double`, `heal`, `freeze` and `spread`.

The check makes sure that every spell of a class has a synergy with another, that every state a spell reacts to comes from at least two others, and that every mastery does something alone. So no spell is required.

## A class

Take its line out of `classes/ComingSoon.lua`, copy `classes/Mage.lua`, and add the new file to `Polestar_Arcade.toc`. Its place in that list is its place in the grid.

Work in this order:

1. **Feel and health.** One sentence on how it wants the player to move. The closer it fights, the more health: 70 far, 95 middle, 120 close.
2. **Health and speed option.** These make a class its own more than its spells do, so expect to want a new `kind` here.
3. **Two or three states.** Pick them before the spells, such as water and fire for the Shaman. Then give each state at least two spells or options that leave it.
4. **Six spells.** One to begin with, two more from the start, and one for each boss. Use at least four different shapes, with one spell for crowds among the first three and one that is good against a boss.
5. **The numbers.** Start from a spell of the same shape in another class, then run the test and compare.

A new `shape`, `extra`, `does`, reaction, boss move, or health or speed `kind` is a new rule, and those are in `games/starswarm/Engine.lua`.
