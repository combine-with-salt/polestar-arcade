# Shaman

Made from [`games/starswarm/classes/Shaman.lua`](../../../games/starswarm/classes/Shaman.lua). Change the numbers there, then run `lua5.1 tools/starswarm_docs.lua` to make this page again.

Fights around totems. 95 health. At most 4 spells at once, each to rank 5.

## At a glance

| Spell | Learned | Damage a second, rank 1 | Rank 5 | Rank 5 becomes |
|---|---|---|---|---|
| [Lightning Bolt](#lightning-bolt) | Start | 32 | 111 | **Overload**: Throws two bolts, and wet enemies take double |
| [Chain Lightning](#chain-lightning) | Start | 13.1 | 46 | **Conduction**: Jumps to two more, and stuns wet enemies |
| [Searing Totem](#searing-totem) | Start | 29 | 152 | **Totemic Fury**: Stands half as long again, and sets fire to what it hits |
| [Water Shield](#water-shield) | Bat Roost | 15.9 | 89 | **Steam**: One more globe, and burning enemies burst into steam |
| [Flame Shock](#flame-shock) | Bone Crypt | 22 | 57 | **Eruption**: Burns two at once, and enemies that die of it erupt |
| [Fire Nova Totem](#fire-nova-totem) | Ember Pit | 18.4 | 64 | **Aftershocks**: Goes off twice, and burning enemies take double |

The damage is to one enemy that takes all of it, before reactions. A spell that hits many is meant to show less.

## Spells

### Lightning Bolt

`lightningbolt`. Flies at the nearest enemy, through all in its way. Aims at the nearest enemy. There from the start.

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a hit | 24 | 33.6 | 43.2 | 52.8 | 62.4 |
| Seconds between casts | 0.75 | 0.7 | 0.65 | 0.6 | 0.56 |
| Shots | 1 | 1 | 1 | 1 | 2 |
| Its own radius | 7 | 7.49 | 7.98 | 8.47 | 8.96 |
| Damage a second to one enemy | 32 | 48 | 67 | 88 | 111 |

**Rank 5, Overload:** Throws two bolts, and wet enemies take double.

In the data: +1 at once; a wet enemy takes double damage.

### Chain Lightning

`chainlightning`. Strikes the nearest enemy and jumps to others. Aims at the nearest enemy. There from the start.

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a hit | 21 | 29.4 | 37.8 | 46.2 | 54.6 |
| Seconds between casts | 1.6 | 1.49 | 1.38 | 1.29 | 1.2 |
| Enemies at once | 3 | 3 | 4 | 4 | 7 |
| Reach | 130 | 139.1 | 148.2 | 157.3 | 166.4 |
| Damage a second to one enemy | 13.1 | 19.8 | 27 | 36 | 46 |

**Rank 5, Conduction:** Jumps to two more, and stuns wet enemies.

In the data: +2 at once; a wet enemy can't move for a moment.

### Searing Totem

`searingtotem`. Stands where you were and shoots the nearest enemy. Aims at the nearest enemy. There from the start.

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a hit | 16 | 22.4 | 28.8 | 35.2 | 41.6 |
| Seconds between casts | 6 | 5.58 | 5.19 | 4.83 | 4.49 |
| Seconds between its shots | 0.55 | 0.55 | 0.55 | 0.55 | 0.55 |
| Reach | 170 | 181.9 | 193.8 | 205.7 | 217.6 |
| Lasts (s) | 6 | 6 | 6 | 6 | 9 |
| Damage a second to one enemy | 29 | 44 | 61 | 80 | 152 |

**Rank 5, Totemic Fury:** Stands half as long again, and sets fire to what it hits.

In the data: lasts x1.5; leaves enemies burning.

### Water Shield

`watershield`. Globes of water circle you, and make enemies wet. Hits all around the player. Taught by the boss of [Bat Roost](../dungeons/roost.md).

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a hit | 13 | 18.2 | 23.4 | 28.6 | 33.8 |
| Seconds between casts | 4.4 | 4.09 | 3.81 | 3.54 | 3.29 |
| Blades | 2 | 2 | 3 | 3 | 5 |
| Lasts (s) | 2.6 | 2.6 | 2.6 | 2.6 | 2.6 |
| Damage a second to one enemy | 15.9 | 24 | 50 | 65 | 89 |

**Rank 5, Steam:** One more globe, and burning enemies burst into steam.

In the data: +1 at once; a burning enemy explodes and hurts all around.

### Flame Shock

`flameshock`. Sets fire to the toughest enemy near you. The fire jumps to others. Aims at the toughest enemy. Taught by the boss of [Bone Crypt](../dungeons/crypt.md).

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a tick (2 a second) | 11 | 15.4 | 19.8 | 24.2 | 28.6 |
| Seconds between casts | 2.5 | 2.32 | 2.16 | 2.01 | 1.87 |
| Enemies at once | 1 | 1 | 1 | 1 | 2 |
| Reach | 160 | 171.2 | 182.4 | 193.6 | 204.8 |
| Lasts (s) | 4 | 4 | 4 | 4 | 4 |
| Damage a second to one enemy | 22 | 31 | 40 | 48 | 57 |

**Rank 5, Eruption:** Burns two at once, and enemies that die of it erupt.

In the data: +1 at once; who dies of it bursts.

### Fire Nova Totem

`firenovatotem`. Stands where you were for a moment, then goes off. Hits all around the player. Taught by the boss of [Ember Pit](../dungeons/pit.md).

| Rank | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Damage a hit | 70 | 98 | 126 | 154 | 182 |
| Seconds between casts | 3.8 | 3.53 | 3.29 | 3.06 | 2.84 |
| Radius | 95 | 101.65 | 108.3 | 114.95 | 121.6 |
| Goes off after (s) | 1 | 1 | 1 | 1 | 1 |
| Damage a second to one enemy | 18.4 | 28 | 38 | 50 | 64 |

**Rank 5, Aftershocks:** Goes off twice, and burning enemies take double.

In the data: goes off twice; a burning enemy takes double damage.

## Always there

### Healing Stream (health)

Stay near the totem to heal. Enemies near it get wet.

| Rank | 1 | 2 | 3 | 4 |
|---|---|---|---|---|
| Heals a second, near it | 2 | 3 | 4 | 5 |
| Radius | 85 | 85 | 85 | 85 |
| Lasts (s) | 9 | 9 | 9 | 9 |
| Back after (s) | 11 | 11 | 11 | 11 |

### Ghost Wolf (speed)

You move faster, and faster still when nothing is close.

| Rank | 1 | 2 | 3 |
|---|---|---|---|
| Speed (+%) | 10 | 20 | 30 |
| With none close (+%) | 8 | 16 | 24 |

## Synergies

A spell or option leaves a state on enemies, and spells at rank 5 react to it. Every state has more than one source, so no pick is required.

| State | Left by | Rank 5 spells that react |
|---|---|---|
| Frozen | Chain Lightning (rank 5) |  |
| Burning | Searing Totem (rank 5), Flame Shock | Water Shield: explodes and hurts all around<br>Fire Nova Totem: takes double damage |
| Wet | Water Shield, Healing Stream | Lightning Bolt: takes double damage<br>Chain Lightning: can't move for a moment |
