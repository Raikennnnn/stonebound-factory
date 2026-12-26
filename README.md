<p align="center">
  <img src="assets/StoneboundFactoryLogo.png" alt="Stonebound Factory logo" width="420">
</p>

# Stonebound Factory

A factory game for Roblox built around rolling for rare stones. Pull the lever, put your stones in the machines, haul what they make, and spend the money on better odds.

**Status:** in development and not released yet. The core loop is playable from start to finish.

## How it plays

1. **Roll.** Pull the lever in your lot. Rolls are free, and each platform shows a stone you can buy or skip.
2. **Equip.** Put up to three stones in the Extractor. Their traits change how the factory runs.
3. **Haul.** Stones ride the belt and stack up in a bin. Pick them up in a crate and pour them into the Refinery.
4. **Sell.** Carry the refined stones to the booth for Credits.
5. **Upgrade.** Buy more production, more Luck, and up to six roll platforms.

## What's in it

- **66 stones in 11 rarities**, from Cobble Stone (about 1 in 6) to Stonebound Prime (about 1 in 200,000 before Luck). Each roll shows its real odds.
- **Ten 3D roll cutscenes**, including a meteor strike, a dig, a geyser and a storm. They play for new stones, Epic or better, and special traits. Players can change this in the settings.
- **Traits that ignore rarity.** A Common can have a great trait and a top-tier stone can have none. Luck raises the chance. There are 12 special traits, such as Midas Touch (x3 Value) and Motherlode (x5 Stones).
- **Eight mutation types** that raise a stone's price and its effects.
- **A factory you can watch working**, with moving belts, gears and buckets, stacking bins, and a crate your character holds with both hands.
- **A full interface:** stone hotbar, inventory, stone index, Extractor window, upgrade menu, and an upgrade board in the world.

## How it's built

The server decides every roll, price, purchase and sale. Clients only send requests and draw the result, so changing the client can't create stones or Credits.

| Path | What it holds |
| --- | --- |
| `src/ReplicatedStorage/Shared/Config.lua` | Stones, odds, traits, prices, and the production formulas shared by the server and the UI |
| `src/ServerScriptService/Services` | Rolling, player data, upgrades, the stone pipeline, lots, and world building |
| `src/StarterPlayer/StarterPlayerScripts/UI` | Screens, hotbar, roll reveals, and cutscenes |
| `src/StarterPlayer/StarterPlayerScripts/FactoryVisuals.client.lua` | Stones on the belts, the bins, and the carried crate |
| `src/StarterPlayer/StarterPlayerScripts/MachineMotion.client.lua` | Machine animation |

Most stone models are built in code when the server starts (`StoneModelBuilder.lua`).

## Working on it

This repo holds the scripts. The map, the machine models and a few stone models live in the Roblox place file, which isn't included, so the repo doesn't run as a full game by itself.

With access to the place:

1. Install [Rokit](https://github.com/rojo-rbx/rokit) and run `rokit install` to get Rojo.
2. Run `rojo serve`.
3. Open the place in Roblox Studio and connect the Rojo plugin. Read its change list before accepting. It shouldn't delete anything.

## Known limits

- Progress isn't saved yet. It resets when you leave.
- Each server has one lot (`Config.MaxLots`).
- Phones haven't been tested yet.
- Prices and earnings for the higher rarities still need balancing.
