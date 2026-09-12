# Stonebound Factory

First playable vertical slice for **Stonebound Factory** — roll stones, power machines, and build your fortune.

## Prerequisites

- Roblox Studio with a blank Baseplate experience.
- Rojo CLI and the Rojo Studio plugin.

## Run

```text
rojo serve
```

In Roblox Studio, connect the Rojo plugin to the running server and press Play. The server creates one owned colorful placeholder lot with a Pebble Platform and wheel, a physical red roll lever, blue production machines, and an Upgrade Board.

The current test build supports one owned lot per server. The lot allocator is reusable for a later expansion to seven lots; raise `Config.MaxLots` only after this loop is proven.

## Assets

- `assets/StoneboundFactoryLogo.png` — transparent game logo for thumbnails, title cards, and the in-game HUD. Upload it through Roblox Studio's Asset Manager before assigning it an image asset ID.

## Current slice

- Free server-authoritative Pebble rolls with a short cooldown.
- Roll result preview with name, rarity, traits, and purchase price.
- Rolling is triggered by pulling the in-world lever; there is no client roll button.
- Credits purchase or skip.
- Three equipped-stone slots.
- Extractor produces Ore; Refinery converts Ore into Credits.
- Profit, Luck, and Yield traits affect the loop.
- One factory production upgrade.
- Upgrade GUI with the factory upgrade and five future platform slots.
- Compact button-only navigation rail; Roll, Stones, Factory, Upgrades, and Index open as small overlays so the lot remains visible.
- No DataStore yet; progress resets between server sessions until the loop is proven.

## Studio test checklist

1. Join a test server.
2. Walk to the red lever in your lot and hold the prompt to pull it.
3. Buy the result, then equip it from the inventory list.
4. Watch Ore and Credits change as the Extractor and Refinery run.
5. Press **Upgrade Factory** once the upgrade cost is affordable.
6. Attempt rapid or invalid requests; the server owns all rolls, prices, inventory, and currency.
