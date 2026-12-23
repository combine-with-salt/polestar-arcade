# Every mob and boss

Any dungeon can use these as they are, or copy one with `from` and change what differs.

| Mob | Id | Sprite, size | Health | Speed | Touch damage | XP | Shoots |
|---|---|---|---|---|---|---|---|
| Bat | `bat` | `bat`, 30 | 10 | 88 | 8 | 1 |  |
| Brute | `brute` | `brute`, 48 | 160 | 40 | 22 | 8 |  |
| Ember Watcher | `emberwatcher`, from `watcher` | `eye`, 34 | 34 | 52 | 8 | 4 | 14 damage every 2.8 s, from 210 away, after a 0.8 s warning |
| Ghoul | `ghoul` | `ghoul`, 32 | 30 | 58 | 12 | 2 |  |
| Grave Watcher | `gravewatcher`, from `watcher` | `eye`, 34 | 32 | 52 | 8 | 4 | 12 damage every 3.2 s, from 210 away, after a 0.8 s warning |
| Imp | `imp`, from `brute` | `brute`, 28 | 24 | 82 | 11 | 2 |  |
| Skull | `skull` | `skull`, 28 | 18 | 94 | 9 | 2 |  |
| Watcher | `watcher` | `eye`, 34 | 26 | 52 | 8 | 4 | 10 damage every 3.2 s, from 210 away, after a 0.8 s warning |

| Boss | Id | Sprite, size | Health | Speed | Touch damage | Moves |
|---|---|---|---|---|---|---|
| Bone Lord | `bonelord` | `giantskull`, 120 | 4800 | 40 | 22 | call, slam |
| Giant Bat | `giantbat` | `giantbat`, 150 | 2600 | 46 | 20 | swoop |
| Pit Lord | `pitlord` | `giantbrute`, 136 | 7500 | 50 | 26 | slam, swoop, call |
