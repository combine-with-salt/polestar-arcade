# Bone Crypt

Made from [`games/starswarm/dungeons/BoneCrypt.lua`](../../../games/starswarm/dungeons/BoneCrypt.lua). Change the numbers there, then run `lua5.1 tools/starswarm_docs.lua` to make this page again.

Dungeon level 2. 3 floors, then the Bone Lord.

## What it teaches

- Mage: [Cone of Cold](../classes/mage.md#cone-of-cold)
- Warrior: [Execute](../classes/warrior.md#execute)
- Shaman: [Flame Shock](../classes/shaman.md#flame-shock)

## Floors

| Floor | Seconds | Mob health | Seconds between mobs | Mobs (share once all have come) |
|---|---|---|---|---|
| 1 | 60 | x1 to x1.4 | 0.6 to 0.27 | Ghoul 67%, Skull 33% (from 15 s) |
| 2 | 60 | x1.4 to x1.9 | 0.4 to 0.2 | Ghoul 49%, Skull 49%, Grave Watcher 2% (from 10 s) |
| 3 | 60 | x1.9 to x2.5 | 0.32 to 0.14 | Skull 47%, Ghoul 47%, Brute 4.7% (from 20 s), Grave Watcher 1.9% |

## Mobs

| Mob | Id | Sprite, size | Health | In this dungeon | Speed | Touch damage | XP | Shoots |
|---|---|---|---|---|---|---|---|---|
| Ghoul | `ghoul` | `ghoul`, 32 | 30 | 30 to 75 | 58 | 12 | 2 |  |
| Skull | `skull` | `skull`, 28 | 18 | 18 to 45 | 94 | 9 | 2 |  |
| Grave Watcher | `gravewatcher`, from `watcher` | `eye`, 34 | 32 | 45 to 80 | 52 | 8 | 4 | 12 damage every 3.2 s, from 210 away, after a 0.8 s warning |
| Brute | `brute` | `brute`, 48 | 160 | 304 to 400 | 40 | 22 | 8 |  |

The player moves at 150.

## Boss: Bone Lord

`bonelord`, sprite `giantskull` at 120.

| Health | Speed | Touch damage | Seconds between moves |
|---|---|---|---|
| 4800 | 40 | 22 | 2.4 |

Its moves, in this order:

| Move | Warning (s) | What it does |
|---|---|---|
| call | 0.9 | Brings 6 x Skull |
| slam | 1.1 | 30 damage within 125 |
