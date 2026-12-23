# Starswarm test build 7

A test build of Polestar Arcade with **Starswarm**, a survivors game in dungeons. It is not an official Polestar Arcade release.

## Install

1. Install [Polestar](https://github.com/Polestar-Guides/polestar) first.
2. Download `Polestar_Arcade-starswarm-test-7.zip` below (not "Source code").
3. Unzip it into `World of Warcraft/_forever_/Interface/AddOns/`, replacing `Polestar_Arcade` if it is there, so that `AddOns/Polestar_Arcade/Polestar_Arcade.toc` exists.
4. Start the game, or type `/reload`, then type this in chat:

```
/run C_AddOns.LoadAddOn("Polestar_Arcade") SlashCmdList.POLESTARSTARSWARM("")
```

After that, `/starswarm` opens it until you log out or reload.

## New in build 7

The **Shaman**, the third class. It fights around totems.

- **Healing Stream:** a totem that heals you while you stay near it, and makes enemies near it wet.
- **Ghost Wolf:** you move faster, and faster still when nothing is close.
- **Six spells:** Lightning Bolt, Chain Lightning, Searing Totem, Water Shield, Flame Shock and Fire Nova Totem.
- **New state, wet:** at rank 5, Lightning Bolt does double damage to wet enemies, and Chain Lightning stuns them.

[Classes, dungeons, and how to change them](https://github.com/combine-with-salt/polestar-arcade/blob/starswarm-test-7/docs/starswarm/README.md)
