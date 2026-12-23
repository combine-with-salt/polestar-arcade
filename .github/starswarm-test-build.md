# Starswarm test build 6

A test build of Polestar Arcade with **Starswarm**, a survivors game in dungeons. It is not an official Polestar Arcade release.

## Install

1. Install [Polestar](https://github.com/Polestar-Guides/polestar) first.
2. Download `Polestar_Arcade-starswarm-test-6.zip` below (not "Source code").
3. Unzip it into `World of Warcraft/_forever_/Interface/AddOns/`, replacing `Polestar_Arcade` if it is there, so that `AddOns/Polestar_Arcade/Polestar_Arcade.toc` exists.
4. Start the game, or type `/reload`, then type this in chat:

```
/run C_AddOns.LoadAddOn("Polestar_Arcade") SlashCmdList.POLESTARSTARSWARM("")
```

After that, `/starswarm` opens it until you log out or reload.

## New in build 6

- A grid of all nine classes. Mage and Warrior can be played, and the others are coming soon.
- A death puts you back at the start of the floor, as you were then.
- The number of upgrades you have, out of the most you can have, is on screen.
- Watchers: rare enemies that keep their distance and shoot.
- Cone of Cold slows by 75%, hits harder, and waits until an enemy is in front of you.
- Every spell has a synergy with at least one other.

[Classes, dungeons, and how to change them](https://github.com/combine-with-salt/polestar-arcade/blob/starswarm-test-6/docs/starswarm/README.md)
