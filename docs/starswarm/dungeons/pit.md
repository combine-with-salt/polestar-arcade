# Ember Pit

Made from [`games/starswarm/dungeons/EmberPit.lua`](../../../games/starswarm/dungeons/EmberPit.lua). Change the numbers there, then run `lua5.1 tools/starswarm_docs.lua` to make this page again.

Dungeon level 3. 3 floors, then the Pit Lord.

## What it teaches

- Mage: [Pyroblast](../classes/mage.md#pyroblast)
- Warrior: [Mortal Strike](../classes/warrior.md#mortal-strike)
- Shaman: [Fire Nova Totem](../classes/shaman.md#fire-nova-totem)

## Floors

| Floor | Seconds | Mob health | Seconds between mobs | Mobs (share once all have come) |
|---|---|---|---|---|
| 1 | 60 | x1 to x1.5 | 0.56 to 0.26 | Bat 65%, Imp 33% (from 10 s), Ember Watcher 2% (from 25 s) |
| 2 | 60 | x1.5 to x2.1 | 0.38 to 0.18 | Imp 68%, Bat 23%, Brute 6.8% (from 20 s), Ember Watcher 2.3% |
| 3 | 60 | x2.1 to x2.9 | 0.3 to 0.13 | Imp 60%, Ghoul 30%, Brute 7.5%, Ember Watcher 2.4% |

## Mobs

| Mob | Id | Sprite, size | Health | In this dungeon | Speed | Touch damage | XP | Shoots |
|---|---|---|---|---|---|---|---|---|
| Bat | `bat` | `bat`, 30 | 10 | 10 to 21 | 88 | 8 | 1 |  |
| Imp | `imp`, from `brute` | `brute`, 28 | 24 | 24 to 70 | 82 | 11 | 2 |  |
| Ember Watcher | `emberwatcher`, from `watcher` | `eye`, 34 | 34 | 34 to 99 | 52 | 8 | 4 | 14 damage every 2.8 s, from 210 away, after a 0.8 s warning |
| Brute | `brute` | `brute`, 48 | 160 | 240 to 464 | 40 | 22 | 8 |  |
| Ghoul | `ghoul` | `ghoul`, 32 | 30 | 63 to 87 | 58 | 12 | 2 |  |

The player moves at 150.

## Boss: Pit Lord

`pitlord`, sprite `giantbrute` at 136.

| Health | Speed | Touch damage | Seconds between moves |
|---|---|---|---|
| 7500 | 50 | 26 | 2 |

Its moves, in this order:

| Move | Warning (s) | What it does |
|---|---|---|
| slam | 1 | 34 damage within 140 |
| swoop | 0.8 | Flies in a line to the wall at speed 500 |
| call | 0.8 | Brings 5 x Imp |
