# Bat Roost

Made from [`games/starswarm/dungeons/BatRoost.lua`](../../../games/starswarm/dungeons/BatRoost.lua). Change the numbers there, then run `lua5.1 tools/starswarm_docs.lua` to make this page again.

Dungeon level 1. 3 floors, then the Giant Bat.

## What it teaches

- Mage: [Blizzard](../classes/mage.md#blizzard)
- Warrior: [Rend](../classes/warrior.md#rend)
- Shaman: [Water Shield](../classes/shaman.md#water-shield)

## Floors

| Floor | Seconds | Mob health | Seconds between mobs | Mobs (share once all have come) |
|---|---|---|---|---|
| 1 | 60 | x1 to x1.5 | 0.64 to 0.29 | Bat 75%, Ghoul 25% (from 25 s) |
| 2 | 60 | x1.5 to x2 | 0.44 to 0.21 | Bat 60%, Ghoul 40% |
| 3 | 60 | x2 to x2.6 | 0.34 to 0.16 | Bat 49%, Ghoul 49%, Watcher 1.5% (from 10 s) |

## Mobs

| Mob | Id | Sprite, size | Health | In this dungeon | Speed | Touch damage | XP | Shoots |
|---|---|---|---|---|---|---|---|---|
| Bat | `bat` | `bat`, 30 | 10 | 10 to 26 | 88 | 8 | 1 |  |
| Ghoul | `ghoul` | `ghoul`, 32 | 30 | 30 to 78 | 58 | 12 | 2 |  |
| Watcher | `watcher` | `eye`, 34 | 26 | 52 to 68 | 52 | 8 | 4 | 10 damage every 3.2 s, from 210 away, after a 0.8 s warning |

The player moves at 150.

## Boss: Giant Bat

`giantbat`, sprite `giantbat` at 150.

| Health | Speed | Touch damage | Seconds between moves |
|---|---|---|---|
| 2600 | 46 | 20 | 2.2 |

Its moves, in this order:

| Move | Warning (s) | What it does |
|---|---|---|
| swoop | 0.9 | Flies in a line to the wall at speed 470 |
