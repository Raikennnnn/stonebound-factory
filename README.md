<p align="center">
  <img src="assets/StoneboundFactoryLogo.png" alt="Stonebound Factory logo" width="420">
</p>

# Stonebound Factory

A steampunk factory game for Roblox built around rolling for rare ores. Pull the lever, put your ores in the machines, haul the stones they make, and spend the money on better odds.

**Status:** in development and not released yet. The core loop is playable from start to finish.

## How it plays

1. **Roll.** Pull the lever in your lot. Rolls are free, and each platform shows an ore you can buy or skip.
2. **Equip.** The Extractor and the Refinery each hold three ores. They change what the machines make, what it is worth, and how the machines look.
3. **Haul.** Stones ride the belt and stack up in a bin. Pick them up in a crate and pour them into the Refinery.
4. **Sell.** Carry the refined stones to the booth for Credits.
5. **Upgrade.** Improve six machine parts, raise your Luck, and open up to six roll platforms. When the factory is big enough, start it over with the Great Refit for a permanent bonus.

## What's in it

- **66 ores in 11 rarities**, from Cobble Stone (about 1 in 6) to Stonebound Prime (about 1 in 200,000 before Luck). Each roll shows how rare it is before Luck, with its mutation and traits counted.
- **Ten 3D roll cutscenes**, including a meteor strike, a dig, a geyser and a storm. They play for new stones, Epic or better, and special traits. Players can change this in the settings.
- **A fixed power for every ore**, from x1.25 stone value (Cobble Stone) to x150,000 (Stonebound Prime). Some elements combine: fire and ice make Steamstorm Stones, which are worth more. Every stone keeps the ores that made it, with its own name, color and surface.
- **Machines that take on their ores.** Each of the 66 changes the material, shape and aura of its part of the machine.
- **Traits that ignore rarity.** A Common can have a great trait and a top-tier stone can have none. Luck raises the chance. There are 12 special traits, such as Midas Touch (x3 Value) and Motherlode (x5 Stones).
- **Seven mutations** that strengthen an ore's traits. Each kind of trait raises the price, and the mutation multiplies it.
- **Reasons to come back:** saved progress, night shift earnings, daily tasks, customer orders, and Shards from crushed ores to improve traits.
- **A factory you can watch working**, with moving belts, gears and buckets, stacking bins, and a crate your character holds with both hands.
- **A steampunk plaza at night** with moving belts, a clock arch, a stone gallery, a market stand, and three shops that will open later. Lights, smoke and shadows follow the graphics quality.
- **A full interface:** hotbar, inventory, stone index, machine windows, quests, upgrade menu, and boards in the world.

## How it's built

The server decides every roll, price, purchase and sale. Clients only send requests and draw the result, so changing the client can't create stones or Credits.

| Path | What it holds |
| --- | --- |
| `src/ReplicatedStorage/Shared/Config.lua` | Stones, odds, traits, prices, and the production formulas shared by the server and the UI |
| `src/ReplicatedStorage/Shared/StoneRecipe.lua` | What a stone is made of, and its value, name and look |
| `src/ServerScriptService/Services` | Rolling, saving, quests, upgrades, the stone pipeline, lots, and world building |
| `src/StarterPlayer/StarterPlayerScripts/UI` | Screens, hotbar, roll reveals, and cutscenes |
| `src/StarterPlayer/StarterPlayerScripts/FactoryVisuals.client.lua` | Stones on the belts, the bins, and the carried crate |
| `src/StarterPlayer/StarterPlayerScripts/MachineMotion.client.lua`, `MachineLooks.client.lua` | Machine animation, and how ores change the machines |

The 66 ore models, the shapes of the produced stones, the machines with their upgrades, the three shops, the Event Forge, the factories on the skyline, the landmarks (spawn circle, gallery, Hall of Fame, market stand, signs, steam engines, belts) and the smaller map pieces (lamps, benches, planters, walls, storage bins, lot boards, roll pedestals, rails, bridges, floor vents, steps, minerals, pines, cliffs) were modeled in Blender and are stored in the place (`ServerStorage.Models`, `ReplicatedStorage.StoneShapes`, `ReplicatedStorage.MachineKits`). `MachineModels.lua` puts the machines on each lot, `PlazaModels.lua` puts the other buildings on the map (`Shops.lua`, `Skyline.lua`, `Landmarks.lua`), and `MapPieces.lua` places the smaller pieces.

Progress is saved with a lock for each server, so two servers can't overwrite each other. Studio uses its own storage.

For testing, the owner of the game can type `/admin` in the chat to see a list of commands.

## Working on it

This repo holds the scripts. The map, the machine models and a few stone models live in the Roblox place file, which isn't included, so the repo doesn't run as a full game by itself.

With access to the place:

1. Install [Rokit](https://github.com/rojo-rbx/rokit) and run `rokit install` to get Rojo.
2. Run `rojo serve`.
3. Open the place in Roblox Studio and connect the Rojo plugin. Read its change list before accepting. It shouldn't delete anything.

## Known limits

- A server holds six players, one for each lot (`Config.MaxLots`). The server size of the game has to be set to the same number.
- Phones haven't been tested yet.
- The Hall of Fame, eggs, potions and the Stone Exchange are not open yet.
- The pace of the later rarities is simulated, not played through.
