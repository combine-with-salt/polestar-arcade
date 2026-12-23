# Mage

Made from [`games/starswarm/classes/Mage.lua`](../../../games/starswarm/classes/Mage.lua). Change the numbers there, then run `lua5.1 tools/starswarm_docs.lua` to make this page again.

Strikes from far away. Fragile. 70 health. At most 4 spells at once, each to rank 5.

## At a glance

| Spell | Learned | Damage a second, rank 1 | Rank 5 | Rank 5 becomes |
|---|---|---|---|---|
| [Fireball](#fireball) | Start | 33 | 114 | **Shatter**: A wider burst that sets fire, and frozen enemies explode |
| [Frost Nova](#frost-nova) | Start | 5.9 | 20 | **Echo**: A second nova follows the first, and burning enemies take double |
| [Arcane Missiles](#arcane-missiles) | Start | 30 | 139 | **Seekers**: Each kill sends out another, and burning enemies take double |
| [Blizzard](#blizzard) | Bat Roost | 14.7 | 51 | **Whiteout**: Now and then freezes enemies inside it |
| [Cone of Cold](#cone-of-cold) | Bone Crypt | 25 | 87 | **Flash Freeze**: Reaches farther, and freezes enemies that are already slowed |
| [Pyroblast](#pyroblast) | Ember Pit | 32 | 113 | **Wildfire**: Sets fire to all it hits, and frozen enemies explode |

The damage is to one enemy that takes all of it, before reactions. A spell that hits many is meant to show less.

## Spells

### Fireball

`fireball`. Flies at the nearest enemy and bursts. Aims at the nearest enemy. There from the start.

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a hit | 23 | 32.2 | 41.4 | 50.6 | 59.8 |
| Seconds between casts | 0.7 | 0.65 | 0.61 | 0.56 | 0.52 |
| Burst radius | 36 | 38.52 | 41.04 | 43.56 | 59.9 |
| Damage a second to one enemy | 33 | 49 | 68 | 90 | 114 |

**Rank 5, Shatter:** A wider burst that sets fire, and frozen enemies explode.

In the data: size x1.3; leaves enemies burning; a frozen enemy explodes and hurts all around.

### Frost Nova

`frostnova`. Hurts and freezes everything around you. Hits all around the player. There from the start.

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a hit | 20 | 28 | 36 | 44 | 52 |
| Seconds between casts | 3.4 | 3.16 | 2.94 | 2.73 | 2.54 |
| Radius | 84 | 89.88 | 95.76 | 101.64 | 107.52 |
| Freezes for (s) | 1.4 | 1.4 | 1.4 | 1.4 | 1.4 |
| Damage a second to one enemy | 5.9 | 8.9 | 12.2 | 16.1 | 20 |

**Rank 5, Echo:** A second nova follows the first, and burning enemies take double.

In the data: goes off twice; a burning enemy takes double damage.

### Arcane Missiles

`missiles`. A quick volley that follows its target. Aims at the nearest enemy. There from the start.

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a hit | 13 | 18.2 | 23.4 | 28.6 | 33.8 |
| Seconds between casts | 1.3 | 1.21 | 1.12 | 1.05 | 0.97 |
| Shots | 3 | 3 | 3 | 4 | 4 |
| Damage a second to one enemy | 30 | 45 | 62 | 109 | 139 |

**Rank 5, Seekers:** Each kill sends out another, and burning enemies take double.

In the data: a kill sends out another shot; a burning enemy takes double damage.

### Blizzard

`blizzard`. Ice rains on the thickest crowd and slows it. Aims at the thickest crowd. Taught by the boss of [Bat Roost](../dungeons/roost.md).

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a tick (2 a second) | 11 | 15.4 | 19.8 | 24.2 | 28.6 |
| Seconds between casts | 4.5 | 4.18 | 3.89 | 3.62 | 3.37 |
| Radius | 66 | 70.62 | 75.24 | 79.86 | 84.48 |
| Slows by (%) | 30 | 30 | 30 | 30 | 30 |
| Lasts (s) | 3 | 3 | 3 | 3 | 3 |
| Damage a second to one enemy | 14.7 | 22 | 31 | 40 | 51 |

**Rank 5, Whiteout:** Now and then freezes enemies inside it.

In the data: leaves enemies frozen (20% of hits).

### Cone of Cold

`coneofcold`. Hurts everything in the way you move, and slows it to a crawl. Aims at the way the player moves. Taught by the boss of [Bone Crypt](../dungeons/crypt.md).

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a hit | 50 | 70 | 90 | 110 | 130 |
| Seconds between casts | 2 | 1.86 | 1.73 | 1.61 | 1.5 |
| Reach | 130 | 139.1 | 148.2 | 157.3 | 199.68 |
| Slows by (%) | 75 | 75 | 75 | 75 | 75 |
| Slows for (s) | 3 | 3 | 3 | 3 | 3 |
| Damage a second to one enemy | 25 | 38 | 52 | 68 | 87 |

**Rank 5, Flash Freeze:** Reaches farther, and freezes enemies that are already slowed.

In the data: size x1.2; a slowed enemy can't move for a moment.

### Pyroblast

`pyroblast`. A huge fireball at the toughest enemy, through all in its way. Aims at the toughest enemy. Taught by the boss of [Ember Pit](../dungeons/pit.md).

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a hit | 130 | 182 | 234 | 286 | 338 |
| Seconds between casts | 4 | 3.72 | 3.46 | 3.22 | 2.99 |
| Its own radius | 15 | 16.05 | 17.1 | 18.15 | 19.2 |
| Damage a second to one enemy | 32 | 49 | 68 | 89 | 113 |

**Rank 5, Wildfire:** Sets fire to all it hits, and frozen enemies explode.

In the data: leaves enemies burning; a frozen enemy explodes and hurts all around.

## Always there

### Frost Armor (health)

A shield that comes back, and slows what touches you.

| Rank | 1 | 2 | 3 | 4 |
|---|---|---|---|---|
| Shield | 20 | 30 | 40 | 50 |
| Back after (s) | 8 | 8 | 8 | 8 |
| Slows by (%) | 45 | 45 | 45 | 45 |

### Blink (speed)

You move faster, and stay safe a second longer after a hit.

| Rank | 1 | 2 | 3 |
|---|---|---|---|
| Speed (+%) | 10 | 20 | 30 |
| Safe after a hit (+s) | 1 | 1 | 1 |

## Synergies

A spell or option leaves a state on enemies, and spells at rank 5 react to it. Every state has more than one source, so no pick is required.

| State | Left by | Rank 5 spells that react |
|---|---|---|
| Frozen | Frost Nova, Blizzard (rank 5), Cone of Cold (rank 5) | Fireball: explodes and hurts all around<br>Pyroblast: explodes and hurts all around |
| Slowed | Blizzard, Cone of Cold, Frost Armor | Cone of Cold: can't move for a moment |
| Burning | Fireball (rank 5), Pyroblast (rank 5) | Frost Nova: takes double damage<br>Arcane Missiles: takes double damage |
