# Warrior

Made from [`games/starswarm/classes/Warrior.lua`](../../../games/starswarm/classes/Warrior.lua). Change the numbers there, then run `lua5.1 tools/starswarm_docs.lua` to make this page again.

Fights up close. Tough. 120 health. At most 4 spells at once, each to rank 5.

## At a glance

| Spell | Learned | Damage a second, rank 1 | Rank 5 | Rank 5 becomes |
|---|---|---|---|---|
| [Cleave](#cleave) | Start | 23 | 79 | **Full Swing**: Makes enemies bleed, and every third swing goes all the way round |
| [Thunder Clap](#thunder-clap) | Start | 5.6 | 19.6 | **Aftershock**: Slows for longer, and spreads bleeding |
| [Whirlwind](#whirlwind) | Start | 14.1 | 79 | **Bloodstorm**: Its cuts slow, and cutting a bleeding enemy heals you |
| [Rend](#rend) | Bat Roost | 22 | 57 | **Rupture**: Enemies that die of it burst and hurt the others |
| [Execute](#execute) | Bone Crypt | 25 | 87 | **Sudden Death**: Strikes again at once after a kill, and bleeding enemies take double |
| [Mortal Strike](#mortal-strike) | Ember Pit | 42 | 147 | **Colossus**: Strikes two at once, and slowed enemies take double |

The damage is to one enemy that takes all of it, before reactions. A spell that hits many is meant to show less.

## Spells

### Cleave

`cleave`. A wide swing at the nearest enemies. Aims at the nearest enemy. There from the start.

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a hit | 17 | 23.8 | 30.6 | 37.4 | 44.2 |
| Seconds between casts | 0.75 | 0.7 | 0.65 | 0.6 | 0.56 |
| Reach | 74 | 79.18 | 84.36 | 89.54 | 94.72 |
| Damage a second to one enemy | 23 | 34 | 47 | 62 | 79 |

**Rank 5, Full Swing:** Makes enemies bleed, and every third swing goes all the way round.

In the data: every third is a full circle; leaves enemies bleeding.

### Thunder Clap

`thunderclap`. Hurts and slows everything around you. Hits all around the player. There from the start.

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a hit | 18 | 25.2 | 32.4 | 39.6 | 46.8 |
| Seconds between casts | 3.2 | 2.98 | 2.77 | 2.57 | 2.39 |
| Radius | 90 | 96.3 | 102.6 | 108.9 | 115.2 |
| Slows by (%) | 45 | 45 | 45 | 45 | 45 |
| Slows for (s) | 2 | 2 | 2 | 2 | 3 |
| Damage a second to one enemy | 5.6 | 8.5 | 11.7 | 15.4 | 19.6 |

**Rank 5, Aftershock:** Slows for longer, and spreads bleeding.

In the data: lasts x1.5; a bleeding enemy passes it on to all around.

### Whirlwind

`whirlwind`. Blades spin around you for a moment. Hits all around the player. There from the start.

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a hit | 13 | 18.2 | 23.4 | 28.6 | 33.8 |
| Seconds between casts | 4.2 | 3.91 | 3.63 | 3.38 | 3.14 |
| Blades | 2 | 2 | 3 | 3 | 4 |
| Slows by (%) | 0 | 0 | 0 | 0 | 30 |
| Lasts (s) | 2.2 | 2.2 | 2.2 | 2.2 | 2.2 |
| Damage a second to one enemy | 14.1 | 21 | 44 | 58 | 79 |

**Rank 5, Bloodstorm:** Its cuts slow, and cutting a bleeding enemy heals you.

In the data: leaves enemies slowed by 30%; a bleeding enemy heals the player.

### Rend

`rend`. Enemies near you keep bleeding. Aims at the nearest enemy. Taught by the boss of [Bat Roost](../dungeons/roost.md).

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a tick (2 a second) | 11 | 15.4 | 19.8 | 24.2 | 28.6 |
| Seconds between casts | 1.6 | 1.49 | 1.38 | 1.29 | 1.2 |
| Enemies at once | 2 | 2 | 3 | 3 | 4 |
| Reach | 115 | 123.05 | 131.1 | 139.15 | 147.2 |
| Lasts (s) | 4 | 4 | 4 | 4 | 4 |
| Damage a second to one enemy | 22 | 31 | 40 | 48 | 57 |

**Rank 5, Rupture:** Enemies that die of it burst and hurt the others.

In the data: who dies bleeding bursts.

### Execute

`execute`. Strikes the weakest enemy near you, and kills it if it is nearly dead. Aims at the weakest enemy. Taught by the boss of [Bone Crypt](../dungeons/crypt.md).

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a hit | 45 | 63 | 81 | 99 | 117 |
| Seconds between casts | 1.8 | 1.67 | 1.56 | 1.45 | 1.35 |
| Reach | 110 | 117.7 | 125.4 | 133.1 | 140.8 |
| Kills below this % of health | 30 | 30 | 30 | 30 | 30 |
| Damage a second to one enemy | 25 | 38 | 52 | 68 | 87 |

**Rank 5, Sudden Death:** Strikes again at once after a kill, and bleeding enemies take double.

In the data: strikes again at once after a kill; a bleeding enemy takes double damage.

### Mortal Strike

`mortalstrike`. One heavy blow to the toughest enemy near you. Aims at the toughest enemy. Taught by the boss of [Ember Pit](../dungeons/pit.md).

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a hit | 110 | 154 | 198 | 242 | 286 |
| Seconds between casts | 2.6 | 2.42 | 2.25 | 2.09 | 1.94 |
| Enemies at once | 1 | 1 | 1 | 1 | 2 |
| Reach | 105 | 112.35 | 119.7 | 127.05 | 134.4 |
| Damage a second to one enemy | 42 | 64 | 88 | 116 | 147 |

**Rank 5, Colossus:** Strikes two at once, and slowed enemies take double.

In the data: +1 at once; a slowed enemy takes double damage.

## Always there

### Bloodthirst (health)

More health, and each kill heals you a little.

| Rank | 1 | 2 | 3 | 4 |
|---|---|---|---|---|
| Full health | 145 | 170 | 195 | 220 |
| Health a kill | 0.25 | 0.5 | 0.75 | 1 |

### Berserker Rage (speed)

You move faster, and faster still with enemies close by.

| Rank | 1 | 2 | 3 |
|---|---|---|---|
| Speed (+%) | 10 | 20 | 30 |
| More in a crowd, up to (+%) | 6 | 12 | 18 |

## Synergies

A spell or option leaves a state on enemies, and spells at rank 5 react to it. Every state has more than one source, so no pick is required.

| State | Left by | Rank 5 spells that react |
|---|---|---|
| Slowed | Thunder Clap, Whirlwind (rank 5) | Mortal Strike: takes double damage |
| Bleeding | Cleave (rank 5), Rend | Thunder Clap: spreads it to all around<br>Whirlwind: heals the player<br>Execute: takes double damage |
