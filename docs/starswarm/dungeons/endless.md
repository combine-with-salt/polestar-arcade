# Endless

Made from [`games/starswarm/dungeons/Endless.lua`](../../../games/starswarm/dungeons/Endless.lua). Change the numbers there, then run `lua5.1 tools/starswarm_docs.lua` to make this page again.

Dungeon level 4. One floor that never ends, and no boss.

## Floors

| Floor | Seconds | Mob health | Seconds between mobs | Mobs (share once all have come) |
|---|---|---|---|---|
| 1 | 240 | x1 to x5 | 0.65 to 0.13 | Bat 30%, Ghoul 20% (from 15 s), Skull 20% (from 45 s), Brute 9.9% (from 75 s), Imp 20% (from 90 s), Watcher 1.5% (from 60 s) |

## Mobs

| Mob | Id | Sprite, size | Health | In this dungeon | Speed | Touch damage | XP | Shoots |
|---|---|---|---|---|---|---|---|---|
| Bat | `bat` | `bat`, 30 | 10 | 10 to 50 | 88 | 8 | 1 |  |
| Ghoul | `ghoul` | `ghoul`, 32 | 30 | 30 to 150 | 58 | 12 | 2 |  |
| Skull | `skull` | `skull`, 28 | 18 | 18 to 90 | 94 | 9 | 2 |  |
| Brute | `brute` | `brute`, 48 | 160 | 160 to 800 | 40 | 22 | 8 |  |
| Imp | `imp`, from `brute` | `brute`, 28 | 24 | 24 to 120 | 82 | 11 | 2 |  |
| Watcher | `watcher` | `eye`, 34 | 26 | 26 to 130 | 52 | 8 | 4 | 10 damage every 3.2 s, from 210 away, after a 0.8 s warning |

The player moves at 150.
