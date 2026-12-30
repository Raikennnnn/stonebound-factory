local StoneThemes = require(script.Parent.StoneThemes)

local Config = {}

Config.MaxLots = 6 -- the map has six; set the server size of the game to the same number
Config.LotSpacing = 220
Config.RollCooldown = 3
Config.StartingCredits = 300
Config.StartingLuck = 1
Config.StartingOre = 0
Config.StartingShards = 0
-- Each machine has its own places for stones: 1 to 3 are the Extractor's, 4 to
-- 6 the Refinery's.
Config.SlotsPerMachine = 3
Config.MaxEquipmentSlots = 6
Config.SlotMachines = { "Extractor", "Refinery" }
Config.MaxRollPlatforms = 6

-- Baseline full-pool weights at exactly 1% starting Luck.
Config.Rarities = {
	{ Name = "Common", Tier = 1, Weight = 69.790628116, Color = Color3.fromRGB(190, 190, 190) },
	{ Name = "Rare", Tier = 2, Weight = 20.139581256, Color = Color3.fromRGB(80, 155, 255) },
	{ Name = "Epic", Tier = 3, Weight = 7.048853440, Color = Color3.fromRGB(190, 90, 255) },
	{ Name = "Legendary", Tier = 4, Weight = 2.013958126, Color = Color3.fromRGB(255, 170, 35) },
	{ Name = "Mythical", Tier = 5, Weight = 0.604187438, Color = Color3.fromRGB(255, 70, 160) },
	{ Name = "Secret", Tier = 6, Weight = 0.201395813, Color = Color3.fromRGB(85, 35, 120) },
	{ Name = "Godly", Tier = 7, Weight = 0.100697906, Color = Color3.fromRGB(255, 240, 120) },
	{ Name = "Arcane", Tier = 8, Weight = 0.060418744, Color = Color3.fromRGB(80, 255, 220) },
	{ Name = "Clockwork", Tier = 9, Weight = 0.025174477, Color = Color3.fromRGB(205, 125, 45) },
	{ Name = "Runeforged", Tier = 10, Weight = 0.010069791, Color = Color3.fromRGB(255, 65, 45) },
	{ Name = "Aetherbound", Tier = 11, Weight = 0.005034895, Color = Color3.fromRGB(145, 225, 255) },
}

-- Power: how much more every stone is worth when this ore is in the machine that
-- makes or refines it. Tuned with studio-tools/economy-ores.js.
-- Saved stones refer to ores by their place in this list: only add at the end.
Config.Stones = {
	{ Id = "CobbleStone", Name = "Cobble Stone", Rarity = "Common", Chance = 16.749750748, BasePrice = 150, Power = 1.25 },
	{ Id = "RiverPebble", Name = "River Pebble", Rarity = "Common", Chance = 14.656031904, BasePrice = 200, Power = 1.3 },
	{ Id = "CoalChunk", Name = "Coal Chunk", Rarity = "Common", Chance = 12.562313061, BasePrice = 250, Power = 1.35 },
	{ Id = "CopperNodule", Name = "Copper Nodule", Rarity = "Common", Chance = 10.468594217, BasePrice = 300, Power = 1.4 },
	{ Id = "SlateShard", Name = "Slate Shard", Rarity = "Common", Chance = 8.374875374, BasePrice = 400, Power = 1.45 },
	{ Id = "Ironstone", Name = "Ironstone", Rarity = "Common", Chance = 6.979062812, BasePrice = 500, Power = 1.5 },

	{ Id = "BlueQuartz", Name = "Blue Quartz", Rarity = "Rare", Chance = 4.833499501, BasePrice = 900, Power = 1.6 },
	{ Id = "MossAgate", Name = "Moss Agate", Rarity = "Rare", Chance = 4.229312064, BasePrice = 1200, Power = 1.7 },
	{ Id = "AmberGearstone", Name = "Amber Gearstone", Rarity = "Rare", Chance = 3.625124626, BasePrice = 1600, Power = 1.8 },
	{ Id = "SilverGeode", Name = "Silver Geode", Rarity = "Rare", Chance = 3.020937188, BasePrice = 2100, Power = 1.9 },
	{ Id = "SteamOpal", Name = "Steam Opal", Rarity = "Rare", Chance = 2.416749751, BasePrice = 2800, Power = 2 },
	{ Id = "CobaltCrystal", Name = "Cobalt Crystal", Rarity = "Rare", Chance = 2.013958126, BasePrice = 3600, Power = 2.2 },

	{ Id = "EmberGeode", Name = "Ember Geode", Rarity = "Epic", Chance = 1.691724826, BasePrice = 7500, Power = 2.25 },
	{ Id = "FrostCrystal", Name = "Frost Crystal", Rarity = "Epic", Chance = 1.480259222, BasePrice = 10000, Power = 2.4 },
	{ Id = "Stormglass", Name = "Stormglass", Rarity = "Epic", Chance = 1.268793619, BasePrice = 14000, Power = 2.55 },
	{ Id = "RunedGranite", Name = "Runed Granite", Rarity = "Epic", Chance = 1.057328016, BasePrice = 19000, Power = 2.7 },
	{ Id = "ManaOre", Name = "Mana Ore", Rarity = "Epic", Chance = 0.845862413, BasePrice = 26000, Power = 2.85 },
	{ Id = "BrassheartQuartz", Name = "Brassheart Quartz", Rarity = "Epic", Chance = 0.704885344, BasePrice = 35000, Power = 3 },

	{ Id = "Sunstone", Name = "Sunstone", Rarity = "Legendary", Chance = 0.483349950, BasePrice = 80000, Power = 3.2 },
	{ Id = "Moonstone", Name = "Moonstone", Rarity = "Legendary", Chance = 0.422931206, BasePrice = 110000, Power = 3.4 },
	{ Id = "DragonforgeOre", Name = "Dragonforge Ore", Rarity = "Legendary", Chance = 0.362512463, BasePrice = 150000, Power = 3.6 },
	{ Id = "PhoenixGeode", Name = "Phoenix Geode", Rarity = "Legendary", Chance = 0.302093719, BasePrice = 210000, Power = 3.8 },
	{ Id = "Titanstone", Name = "Titanstone", Rarity = "Legendary", Chance = 0.241674975, BasePrice = 290000, Power = 4 },
	{ Id = "RoyalAetherite", Name = "Royal Aetherite", Rarity = "Legendary", Chance = 0.201395813, BasePrice = 400000, Power = 4.3 },

	{ Id = "LeviathanPearlstone", Name = "Leviathan Pearlstone", Rarity = "Mythical", Chance = 0.145004985, BasePrice = 1000000, Power = 4.6 },
	{ Id = "WorldrootEmerald", Name = "Worldroot Emerald", Rarity = "Mythical", Chance = 0.126879362, BasePrice = 1400000, Power = 5 },
	{ Id = "OracleOpal", Name = "Oracle Opal", Rarity = "Mythical", Chance = 0.108753739, BasePrice = 2000000, Power = 5.4 },
	{ Id = "AstralAdamant", Name = "Astral Adamant", Rarity = "Mythical", Chance = 0.090628116, BasePrice = 2800000, Power = 5.8 },
	{ Id = "ChimeraCore", Name = "Chimera Core", Rarity = "Mythical", Chance = 0.072502493, BasePrice = 4000000, Power = 6.3 },
	{ Id = "CelestialLodestone", Name = "Celestial Lodestone", Rarity = "Mythical", Chance = 0.060418744, BasePrice = 5600000, Power = 6.8 },

	{ Id = "WhisperingVoidstone", Name = "Whispering Voidstone", Rarity = "Secret", Chance = 0.048334995, BasePrice = 15000000, Power = 9 },
	{ Id = "HiddenGearheart", Name = "Hidden Gearheart", Rarity = "Secret", Chance = 0.042293121, BasePrice = 22000000, Power = 10.5 },
	{ Id = "PhantomPrism", Name = "Phantom Prism", Rarity = "Secret", Chance = 0.036251246, BasePrice = 32000000, Power = 12 },
	{ Id = "EclipseFragment", Name = "Eclipse Fragment", Rarity = "Secret", Chance = 0.030209372, BasePrice = 46000000, Power = 15 },
	{ Id = "ForbiddenLodestone", Name = "Forbidden Lodestone", Rarity = "Secret", Chance = 0.024167498, BasePrice = 68000000, Power = 18 },
	{ Id = "SilentSingularity", Name = "Silent Singularity", Rarity = "Secret", Chance = 0.020139581, BasePrice = 100000000, Power = 22 },

	{ Id = "SeraphicSunCore", Name = "Seraphic Sun Core", Rarity = "Godly", Chance = 0.024167498, BasePrice = 300000000, Power = 28 },
	{ Id = "DivineGearstone", Name = "Divine Gearstone", Rarity = "Godly", Chance = 0.021146560, BasePrice = 450000000, Power = 34 },
	{ Id = "HeavenforgedCrystal", Name = "Heavenforged Crystal", Rarity = "Godly", Chance = 0.018125623, BasePrice = 675000000, Power = 42 },
	{ Id = "CreatorKeystone", Name = "Creator Keystone", Rarity = "Godly", Chance = 0.015104686, BasePrice = 1000000000, Power = 52 },
	{ Id = "OmniscientOpal", Name = "Omniscient Opal", Rarity = "Godly", Chance = 0.012083749, BasePrice = 1500000000, Power = 64 },
	{ Id = "ThroneheartAetherite", Name = "Throneheart Aetherite", Rarity = "Godly", Chance = 0.010069791, BasePrice = 2250000000, Power = 75 },

	{ Id = "ChronomancerQuartz", Name = "Chronomancer Quartz", Rarity = "Arcane", Chance = 0.014500499, BasePrice = 7500000000, Power = 88 },
	{ Id = "SpellboundCogstone", Name = "Spellbound Cogstone", Rarity = "Arcane", Chance = 0.012687936, BasePrice = 11000000000, Power = 115 },
	{ Id = "MysticAetherite", Name = "Mystic Aetherite", Rarity = "Arcane", Chance = 0.010875374, BasePrice = 16500000000, Power = 150 },
	{ Id = "AlchemistStarstone", Name = "Alchemist Starstone", Rarity = "Arcane", Chance = 0.009062812, BasePrice = 25000000000, Power = 200 },
	{ Id = "EnchantedBrassCore", Name = "Enchanted Brass Core", Rarity = "Arcane", Chance = 0.007250249, BasePrice = 37500000000, Power = 260 },
	{ Id = "SorcererSteamglass", Name = "Sorcerer Steamglass", Rarity = "Arcane", Chance = 0.006041874, BasePrice = 56000000000, Power = 350 },

	{ Id = "SovereignCogstone", Name = "Sovereign Cogstone", Rarity = "Clockwork", Chance = 0.006041874, BasePrice = 200000000000, Power = 500 },
	{ Id = "BrassTimecore", Name = "Brass Timecore", Rarity = "Clockwork", Chance = 0.005286640, BasePrice = 300000000000, Power = 650 },
	{ Id = "PendulumPrism", Name = "Pendulum Prism", Rarity = "Clockwork", Chance = 0.004531406, BasePrice = 450000000000, Power = 850 },
	{ Id = "SteamheartOre", Name = "Steamheart Ore", Rarity = "Clockwork", Chance = 0.003776171, BasePrice = 675000000000, Power = 1100 },
	{ Id = "AutomatonSoulstone", Name = "Automaton Soulstone", Rarity = "Clockwork", Chance = 0.003020937, BasePrice = 1000000000000, Power = 1500 },
	{ Id = "GrandmasterGeargem", Name = "Grandmaster Geargem", Rarity = "Clockwork", Chance = 0.002517448, BasePrice = 1500000000000, Power = 2000 },

	{ Id = "EmberRuneCore", Name = "Ember Rune Core", Rarity = "Runeforged", Chance = 0.002416750, BasePrice = 6000000000000, Power = 3000 },
	{ Id = "FrostRuneCrystal", Name = "Frost Rune Crystal", Rarity = "Runeforged", Chance = 0.002114656, BasePrice = 9000000000000, Power = 4000 },
	{ Id = "StormScribedStone", Name = "Storm-Scribed Stone", Rarity = "Runeforged", Chance = 0.001812562, BasePrice = 14000000000000, Power = 5500 },
	{ Id = "BloodironGlyphstone", Name = "Bloodiron Glyphstone", Rarity = "Runeforged", Chance = 0.001510469, BasePrice = 21000000000000, Power = 7500 },
	{ Id = "ElderRuneheart", Name = "Elder Runeheart", Rarity = "Runeforged", Chance = 0.001208375, BasePrice = 32000000000000, Power = 10000 },
	{ Id = "RuneforgeNexus", Name = "Runeforge Nexus", Rarity = "Runeforged", Chance = 0.001006979, BasePrice = 48000000000000, Power = 14000 },

	{ Id = "AetherCrownstone", Name = "Aether Crownstone", Rarity = "Aetherbound", Chance = 0.001208375, BasePrice = 200000000000000, Power = 25000 },
	{ Id = "InfiniteSkycore", Name = "Infinite Skycore", Rarity = "Aetherbound", Chance = 0.001057328, BasePrice = 320000000000000, Power = 35000 },
	{ Id = "CelestialEngineHeart", Name = "Celestial Engine Heart", Rarity = "Aetherbound", Chance = 0.000906281, BasePrice = 500000000000000, Power = 50000 },
	{ Id = "StarfurnaceCrystal", Name = "Starfurnace Crystal", Rarity = "Aetherbound", Chance = 0.000755234, BasePrice = 800000000000000, Power = 70000 },
	{ Id = "EternityGearstone", Name = "Eternity Gearstone", Rarity = "Aetherbound", Chance = 0.000604187, BasePrice = 1250000000000000, Power = 100000 },
	{ Id = "StoneboundPrime", Name = "Stonebound Prime", Rarity = "Aetherbound", Chance = 0.000503490, BasePrice = 2000000000000000, Power = 150000 },
}

-- Compatibility alias for the existing Index screen.
Config.PebbleStones = Config.Stones

Config.Platforms = {
	{ Id = "Platform1", Name = "Roll Platform 1", Description = "Rolls from all 66 stones", UnlockCost = 0, RequiredLevel = 1, MaxRarity = "Aetherbound" },
	{ Id = "Platform2", Name = "Roll Platform 2", Description = "Additional independent result", UnlockCost = 2500, RequiredLevel = 1, MaxRarity = "Aetherbound" },
	{ Id = "Platform3", Name = "Roll Platform 3", Description = "Additional independent result", UnlockCost = 100000, RequiredLevel = 1, MaxRarity = "Aetherbound" },
	{ Id = "Platform4", Name = "Roll Platform 4", Description = "Additional independent result", UnlockCost = 10000000, RequiredLevel = 1, MaxRarity = "Aetherbound" },
	{ Id = "Platform5", Name = "Roll Platform 5", Description = "Additional independent result", UnlockCost = 2000000000, RequiredLevel = 1, MaxRarity = "Aetherbound" },
	{ Id = "Platform6", Name = "Roll Platform 6", Description = "Additional independent result", UnlockCost = 1000000000000, RequiredLevel = 1, MaxRarity = "Aetherbound" },
}

Config.MaxLuck = 150 -- percent, after every bonus
-- Rolls count Luck in full up to From; every percent above it counts as Share,
-- so the best ores stay rare late in the game (Aetherbound: 1 in 99 at MaxLuck).
Config.HighLuck = { From = 50, Share = 0.3 }

-- How often a rolled stone has traits. Rarity plays no part: a Common can have
-- the best traits and an Aetherbound none. Chances grow with (Luck ratio ^ Power).
Config.TraitRolls = {
	Any = { Chance = 0.35, Power = 1.5, Max = 0.85 }, -- at least one normal trait
	Second = { Chance = 0.2, Power = 2, Max = 0.6 }, -- another one, given the first
	Third = { Chance = 0.12, Power = 2, Max = 0.5 }, -- and a third, given the second
	Special = { Chance = 0.015, Power = 2.5, Max = 0.2 }, -- a special trait, rolled separately
}
-- TraitCopyChance exists below but does nothing yet, so it is not rolled.
Config.TraitOrder = { "Profit", "Luck", "ProductionSpeed", "Yield", "MutationChance" }
Config.Traits = {
	Profit = { Name = "Profit", Assignment = "Refinery", Suffix = "% Profit", Values = { 5, 8, 12, 18 } },
	Luck = { Name = "Luck", Assignment = "Global", Suffix = "x Luck", Values = { 1.10, 1.25, 1.50, 2.00 } },
	ProductionSpeed = { Name = "Production Speed", Assignment = "Extractor", Suffix = "% Speed", Values = { 5, 8, 12, 18 } },
	Yield = { Name = "Ore Yield", Assignment = "Extractor", Suffix = "% Yield", Values = { 5, 8, 12, 18 } },
	MutationChance = { Name = "Gold Mutation Chance", Assignment = "Extractor", Suffix = "% Gold Chance", Values = { 5, 8, 12, 18 } },
	TraitCopyChance = { Name = "Trait-Copy Chance", Assignment = "Global", Suffix = "% Copy Chance", Values = { 3, 5, 8, 12 } },
}
-- PriceFactor: what one trait of this kind makes of the price. Several add up,
-- and a mutation then multiplies the result (GetPriceFactors).
Config.TraitClasses = {
	{ Name = "Basic", Weight = 45, PriceFactor = 1.5 },
	{ Name = "Standard", Weight = 27, PriceFactor = 2 },
	{ Name = "Good", Weight = 15, PriceFactor = 3 },
	{ Name = "Exceptional", Weight = 8, PriceFactor = 5 },
}
-- Named traits with big effects. They work in any slot for the whole factory,
-- and two stones with the same one count once.
Config.SpecialClasses = {
	Unique = { Weight = 10, PriceFactor = 8 },
	Godlike = { Weight = 1, PriceFactor = 15 },
}
Config.SpecialTraits = {
	{ Id = "FortunesFavor", Name = "Fortune's Favor", Class = "Unique", Text = "+100% Luck", Effects = { LuckMultiplier = 2 }, Color = Color3.fromRGB(110, 255, 130) },
	{ Id = "MidasTouch", Name = "Midas Touch", Class = "Unique", Text = "x3 Value", Effects = { ValueMultiplier = 3 }, Color = Color3.fromRGB(255, 211, 70) },
	{ Id = "TwinVein", Name = "Twin Vein", Class = "Unique", Text = "x2 Stones", Effects = { StoneMultiplier = 2 }, Color = Color3.fromRGB(120, 200, 255) },
	{ Id = "Overdrive", Name = "Overdrive", Class = "Unique", Text = "x2 Speed", Effects = { SpeedMultiplier = 2 }, Color = Color3.fromRGB(255, 130, 80) },
	{ Id = "GoldenHeart", Name = "Golden Heart", Class = "Unique", Text = "+40% Gold Chance", Effects = { MutationChance = 40 }, Color = Color3.fromRGB(255, 180, 60) },
	{ Id = "EchoForge", Name = "Echo Forge", Class = "Unique", Text = "x2 Refined Stones", Effects = { RefineMultiplier = 2 }, Color = Color3.fromRGB(200, 140, 255) },
	{ Id = "LuckyStrike", Name = "Lucky Strike", Class = "Unique", Text = "10% to sell for x10", Effects = { JackpotChance = 10 }, Color = Color3.fromRGB(255, 120, 200) },
	{ Id = "Starblessed", Name = "Starblessed", Class = "Godlike", Text = "+300% Luck", Effects = { LuckMultiplier = 4 }, Color = Color3.fromRGB(150, 255, 235) },
	{ Id = "DragonsHoard", Name = "Dragon's Hoard", Class = "Godlike", Text = "x8 Value", Effects = { ValueMultiplier = 8 }, Color = Color3.fromRGB(255, 90, 70) },
	{ Id = "Motherlode", Name = "Motherlode", Class = "Godlike", Text = "x5 Stones", Effects = { StoneMultiplier = 5 }, Color = Color3.fromRGB(90, 170, 255) },
	{ Id = "PhilosophersStone", Name = "Philosopher's Stone", Class = "Godlike", Text = "Every stone is gold", Effects = { MutationChance = 100 }, Color = Color3.fromRGB(255, 225, 110) },
	{ Id = "Worldforged", Name = "Worldforged", Class = "Godlike", Text = "x2 Everything", Effects = { LuckMultiplier = 2, ValueMultiplier = 2, StoneMultiplier = 2, SpeedMultiplier = 2 }, Color = Color3.fromRGB(255, 255, 255) },
}
Config.JackpotMultiplier = 10
Config.Mutations = {
	{ Name = "None", Weight = 84, PriceFactor = 1, EffectFactor = 1 },
	{ Name = "Polished", Weight = 8, PriceFactor = 1.5, EffectFactor = 1.10 },
	{ Name = "Steam-Charged", Weight = 4.5, PriceFactor = 2, EffectFactor = 1.20, Color = Color3.fromRGB(100, 220, 255) },
	{ Name = "Gold", Weight = 2.5, PriceFactor = 4, EffectFactor = 1.50, Color = Color3.fromRGB(255, 194, 45) },
	{ Name = "Arcane", Weight = 0.6, PriceFactor = 7, EffectFactor = 1.85, Color = Color3.fromRGB(155, 75, 255) },
	{ Name = "Clockwork", Weight = 0.25, PriceFactor = 12, EffectFactor = 2.25, Color = Color3.fromRGB(205, 125, 45) },
	{ Name = "Runeforged", Weight = 0.1, PriceFactor = 20, EffectFactor = 3, Color = Color3.fromRGB(255, 65, 35) },
	{ Name = "Aetherbound", Weight = 0.05, PriceFactor = 35, EffectFactor = 4, Color = Color3.fromRGB(120, 235, 255) },
}

-- Two ores that combine, or three of one element, make every stone worth more.
Config.ComboBonus = { Pair = 1.25, Pure = 1.5 }

-- What the drill brings up. Letter is how the server tells clients about them.
Config.MaterialStones = {
	Basic = { Id = "Basic", Name = "Basic Stone", Letter = "B", Value = 15, Color = Color3.fromRGB(115, 120, 130), Material = Enum.Material.Slate },
	Gold = { Id = "Gold", Name = "Gold Stone", Letter = "G", Value = 45, Color = Color3.fromRGB(235, 185, 55), Material = Enum.Material.Foil },
	Crystal = { Id = "Crystal", Name = "Crystal Stone", Letter = "C", Value = 180, Color = Color3.fromRGB(92, 214, 255), Material = Enum.Material.Glass },
	Star = { Id = "Star", Name = "Star Stone", Letter = "S", Value = 1200, Color = Color3.fromRGB(255, 130, 235), Material = Enum.Material.Neon },
}
Config.MaterialOrder = { "Basic", "Gold", "Crystal", "Star" }
Config.MaterialByLetter = {}
for _, material in pairs(Config.MaterialStones) do
	Config.MaterialByLetter[material.Letter] = material
end

Config.Extractor = {
	Interval = 5,
	MinInterval = 1,
	StonesPerCycle = 1,
	BeltTravelSeconds = 3, -- chute, belt and drop, as shown by FactoryVisuals
}
Config.RefineryQueue = {
	SecondsPerStone = 2,
	BeltTravelSeconds = 3.85,
}
-- Studs per second. Stones and belt slats both use these, so they move together.
Config.BeltSpeed = { Raw = 4.2, Refined = 8.1 }
-- The machine parts players improve one by one. Prices were balanced with
-- studio-tools/economy-pace.js: seconds each at first, about half an hour for
-- all of them. After that the long game is better ores and better traits.
Config.MaxPartLevel = 10
Config.MachineParts = {
	{ Id = "Drill", Name = "Drill Head", Machine = "Extractor", BaseCost = 60, Growth = 2.5, About = "Digs faster" },
	{ Id = "Elevator", Name = "Bucket Lift", Machine = "Extractor", BaseCost = 150, Growth = 2.5, About = "More stones each time" },
	{ Id = "Scanner", Name = "Ore Scanner", Machine = "Extractor", BaseCost = 220, Growth = 2.5, About = "Finds rarer stones" },
	{ Id = "Press", Name = "Stone Press", Machine = "Refinery", BaseCost = 110, Growth = 2.5, About = "Refined stones sell for more" },
	{ Id = "Boiler", Name = "Steam Boiler", Machine = "Refinery", BaseCost = 260, Growth = 2.5, About = "Refines faster, sometimes twice" },
	{ Id = "Bins", Name = "Storage Bins", Machine = "Factory", BaseCost = 90, Growth = 2.4, About = "Hold more, longer night shifts" },
}
Config.PartEffect = {
	DrillSpeed = 0.25,
	ElevatorYield = 0.1,
	PressValue = 0.25,
	BoilerSpeed = 0.25,
	BoilerDouble = 6, -- percent per level, like the scanner numbers
	ScannerGold = 3,
	ScannerCrystal = 0.8,
	ScannerCrystalFrom = 3,
	ScannerStar = 0.2,
	ScannerStarFrom = 6,
	BinBase = 36,
	BinPerLevel = 6,
}
-- While the player is away. Hours grow with the bins.
Config.NightShift = { Share = 0.5, BaseHours = 2, HoursPerBinLevel = 0.6, MinSeconds = 300 }
-- Starting the factory over for a permanent bonus.
Config.Refit = { FirstNeeds = 36, MorePerRefit = 6, ValueBonus = 0.5, Luck = 2 }
-- Shards from crushing a stone, by rarity tier, and what they buy.
Config.Shards = {
	Yield = { 1, 3, 8, 20, 50, 120, 300, 700, 1500, 3500, 8000 },
	ImproveCost = { 6, 18, 50 }, -- to the 2nd, 3rd and best class
	AddTraitCost = { 10, 30, 90 }, -- the 1st, 2nd and 3rd trait
}
Config.LuckUpgrade = {
	BaseCost = 500,
	CostMultiplier = 3,
	LuckPerLevel = 5, -- added to the player's base Luck, in percent
	MaxLevel = 10,
}
-- Legacy display values retained for the existing UI modules.
Config.Machines = {
	Extractor = { OrePerTick = 0.1, TickSeconds = 1 },
	Refinery = { OrePerTick = 1, CreditsPerTick = 3, TickSeconds = 2 },
}

local rarityByName = {}
for _, rarity in ipairs(Config.Rarities) do
	rarityByName[rarity.Name] = rarity
end
local mutationByName = {}
for _, mutation in ipairs(Config.Mutations) do
	mutationByName[mutation.Name] = mutation
end
local specialById = {}
for _, special in ipairs(Config.SpecialTraits) do
	specialById[special.Id] = special
end
local stoneById = {}
for _, stone in ipairs(Config.Stones) do
	stoneById[stone.Id] = stone
end

function Config.GetRarity(name)
	return rarityByName[name] or Config.Rarities[1]
end

-- Price of the next Luck level, or nil at the maximum.
function Config.GetLuckUpgradeCost(level)
	local upgrade = Config.LuckUpgrade
	if level >= upgrade.MaxLevel then
		return nil
	end
	return upgrade.BaseCost * upgrade.CostMultiplier ^ level
end

function Config.GetMutation(name)
	return mutationByName[name] or Config.Mutations[1]
end

function Config.GetStone(id)
	return stoneById[id]
end

-- The definition of a special trait, or nil for a normal one.
function Config.GetSpecialTrait(id)
	return specialById[id]
end

function Config.NewTraitTotals()
	return {
		Profit = 0, ProductionSpeed = 0, Yield = 0, MutationChance = 0, JackpotChance = 0,
		LuckMultiplier = 1, ValueMultiplier = 1, StoneMultiplier = 1, SpeedMultiplier = 1, RefineMultiplier = 1,
		Specials = {},
		Ores = {}, -- Ids of the ores in this machine
	}
end

-- The machine a slot belongs to, and its place there (1 to 3).
function Config.GetSlotMachine(slot)
	local index = math.floor((slot - 1) / Config.SlotsPerMachine)
	return Config.SlotMachines[index + 1], slot - index * Config.SlotsPerMachine
end

-- The one machine a stone's traits work in, or "Global" when it is not just one.
function Config.GetBestMachine(stone)
	local best
	for _, trait in ipairs(stone.Traits or {}) do
		if trait.Assignment and trait.Assignment ~= "Global" then
			if best and best ~= trait.Assignment then
				return "Global"
			end
			best = trait.Assignment
		end
	end
	return best or "Global"
end

-- The first slot of a machine.
function Config.GetFirstSlot(machine)
	return machine == "Refinery" and Config.SlotsPerMachine + 1 or 1
end

-- What the ores in one machine do to the value of its stones. Their extra value
-- adds up, then a combination multiplies it. Returns the power and the combo.
function Config.GetOrePower(ids)
	local power, elements = 1, {}
	for _, id in ipairs(ids) do
		local ore = stoneById[id]
		if ore then
			power += ore.Power - 1
			table.insert(elements, StoneThemes.Get(id).Element)
		end
	end
	local combo = StoneThemes.FindCombo(elements)
	if combo then
		power *= Config.GetComboBonus(combo)
	end
	return power, combo
end

function Config.GetComboBonus(combo)
	return combo.Effect == "Resonance" and Config.ComboBonus.Pure or Config.ComboBonus.Pair
end

-- How rare a roll is: "1 in N", always at the starting Luck, so the same ore
-- shows the same number to everybody. Counts the ore, its mutation, its special
-- trait, and the chance of normal traits this good or better: a plain ore keeps
-- its own number, and every extra or better trait makes it grow.
local function share(list, key, wanted)
	local total, own = 0, 0
	for _, entry in ipairs(list) do
		total += entry[key]
		if entry == wanted then
			own = entry[key]
		end
	end
	return own / total
end

-- ranks: the classes of the normal traits as numbers, best first.
local function normalTraitChance(ranks, room)
	if #ranks == 0 then
		return 1
	end
	local rules = Config.TraitRolls
	local any, second, third = rules.Any.Chance, rules.Second.Chance, rules.Third.Chance
	local counts = { any * (1 - second), any * second * (1 - third), any * second * third }
	if room == 2 then
		counts[2] += counts[3] -- a special trait has taken the third row
	end
	-- All ways to get a number of traits; those as good in every place count.
	local function asGood(left, got, chance)
		if left == 0 then
			local sorted = table.clone(got)
			table.sort(sorted, function(a, b)
				return a > b
			end)
			for place, rank in ipairs(ranks) do
				if sorted[place] < rank then
					return 0
				end
			end
			return chance
		end
		local sum = 0
		for rank, class in ipairs(Config.TraitClasses) do
			got[left] = rank
			sum += asGood(left - 1, got, chance * share(Config.TraitClasses, "Weight", class))
		end
		return sum
	end
	local result = 0
	for count = #ranks, room do
		result += counts[count] * asGood(count, {}, 1)
	end
	return result
end

function Config.GetRollOdds(id, mutationName, traits)
	local ore = stoneById[id]
	if not ore then
		return nil
	end
	local chance = share(Config.Stones, "Chance", ore) * share(Config.Mutations, "Weight", Config.GetMutation(mutationName))
	local ranks, room = {}, 3
	for _, trait in ipairs(traits or {}) do
		local special = specialById[trait.Name]
		if special then
			local total = 0
			for _, entry in ipairs(Config.SpecialTraits) do
				total += Config.SpecialClasses[entry.Class].Weight
			end
			chance *= Config.TraitRolls.Special.Chance * Config.SpecialClasses[special.Class].Weight / total
			room = 2
		else
			table.insert(ranks, Config.GetTraitClass(trait) or 1)
		end
	end
	while #ranks > room do
		table.remove(ranks)
	end
	table.sort(ranks, function(a, b)
		return a > b
	end)
	return 1 / (chance * normalTraitChance(ranks, room))
end

-- How much the traits and the mutation multiply an ore's price: two numbers.
-- Every trait adds by its kind; having two or three, or a special one, adds more.
function Config.GetPriceFactors(mutationName, traits)
	local factor, count, special = 1, 0, false
	for _, trait in ipairs(traits or {}) do
		local named = specialById[trait.Name]
		local class = named and Config.SpecialClasses[named.Class] or Config.TraitClasses[Config.GetTraitClass(trait) or 1]
		factor += class.PriceFactor - 1
		count += 1
		special = special or named ~= nil
	end
	factor *= (count >= 3 and 1.35 or count == 2 and 1.15 or 1) * (special and 1.25 or 1)
	return factor, Config.GetMutation(mutationName).PriceFactor
end

local function roundClean(value)
	local step
	if value <= 1000 then
		step = 50
	elseif value <= 10000 then
		step = 100
	elseif value <= 100000 then
		step = 500
	elseif value <= 1000000 then
		step = 5000
	elseif value <= 100000000 then
		step = 50000
	elseif value <= 10000000000 then
		step = 1000000
	else
		local magnitude = 10 ^ math.max(1, math.floor(math.log10(value)) - 3)
		step = magnitude
	end
	return math.ceil(value / step) * step
end

function Config.GetOrePrice(id, mutationName, traits)
	local fromTraits, fromMutation = Config.GetPriceFactors(mutationName, traits)
	return roundClean(stoneById[id].BasePrice * fromTraits * fromMutation)
end

-- "x3 traits, x4 Gold": why the price is higher, nil when it is not.
function Config.PriceReason(mutationName, traits)
	local fromTraits, fromMutation = Config.GetPriceFactors(mutationName, traits)
	local reasons = {}
	if fromTraits > 1 then
		table.insert(reasons, Config.PowerText(fromTraits) .. (#traits == 1 and " trait" or " traits"))
	end
	if fromMutation > 1 then
		table.insert(reasons, Config.PowerText(fromMutation) .. " " .. mutationName)
	end
	return #reasons > 0 and table.concat(reasons, ", ") or nil
end

-- "Good + Basic traits": the kinds of the normal traits, nil without any.
function Config.TraitKindsText(traits)
	local kinds = {}
	for _, trait in ipairs(traits or {}) do
		if Config.GetTraitClass(trait) then
			table.insert(kinds, trait.Class)
		end
	end
	return #kinds > 0 and table.concat(kinds, " + ") .. (#kinds == 1 and " trait" or " traits") or nil
end

-- "1 in 2,300", from a billion on "1 in 4.52B".
function Config.OddsText(odds)
	for _, unit in ipairs({ { 1e15, "Qa" }, { 1e12, "T" }, { 1e9, "B" } }) do
		if odds >= unit[1] then
			return string.format("1 in %.4g%s", odds / unit[1], unit[2])
		end
	end
	return "1 in " .. string.sub(Config.PowerText(math.max(1, math.floor(odds + 0.5))), 2)
end

-- 1.25 -> "x1.25", 25000 -> "x25,000"
function Config.PowerText(power)
	local text = power < 100 and string.format("%g", math.floor(power * 100 + 0.5) / 100) or string.format("%.0f", power)
	local count
	repeat
		text, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return "x" .. text
end

-- Adds an equipped stone's traits. With a machine, only what works there: the
-- traits of stones assigned to it, plus Luck and special traits from any slot.
function Config.AddStoneTraits(totals, stone, machine)
	if machine and stone.Assignment == machine then
		table.insert(totals.Ores, stone.Id)
	end
	for _, trait in ipairs(stone.Traits or {}) do
		local special = specialById[trait.Name]
		if special then
			if not totals.Specials[special.Id] then
				totals.Specials[special.Id] = true
				for key, value in pairs(special.Effects) do
					if string.find(key, "Multiplier$") then
						totals[key] *= value
					else
						totals[key] += value
					end
				end
			end
		elseif not machine or trait.Assignment == "Global" or stone.Assignment == machine then
			if trait.Name == "Luck" then
				totals.LuckMultiplier *= math.max(1, trait.Value or 1)
			elseif totals[trait.Name] then
				totals[trait.Name] += trait.Value or 0
			end
		end
	end
end

-- Extractor output for a factory level and its summed trait percentages.
-- Used by the server to produce stones and by the inspection UI to show them.
local partById = {}
for _, part in ipairs(Config.MachineParts) do
	partById[part.Id] = part
end

function Config.GetPart(id)
	return partById[id]
end

-- Price of a part's next level, or nil when it is finished.
function Config.GetPartCost(id, level)
	local part = partById[id]
	if not part or level >= Config.MaxPartLevel then
		return nil
	end
	return math.floor(part.BaseCost * part.Growth ^ level + 0.5)
end

function Config.GetPartTotal(parts)
	local total = 0
	for _, part in ipairs(Config.MachineParts) do
		total += parts[part.Id] or 0
	end
	return total
end

function Config.GetBinCapacity(parts)
	return Config.PartEffect.BinBase + Config.PartEffect.BinPerLevel * (parts.Bins or 0)
end

function Config.GetNightHours(parts)
	return Config.NightShift.BaseHours + Config.NightShift.HoursPerBinLevel * (parts.Bins or 0)
end

function Config.GetRefitNeed(refits)
	return math.min(#Config.MachineParts * Config.MaxPartLevel, Config.Refit.FirstNeeds + Config.Refit.MorePerRefit * refits)
end

-- Extractor numbers, used by the server and by every window that shows them.
function Config.GetExtractorStats(parts, totals)
	local effect = Config.PartEffect
	local scanner = parts.Scanner or 0
	local interval = math.max(
		Config.Extractor.MinInterval,
		Config.Extractor.Interval / (1 + effect.DrillSpeed * (parts.Drill or 0)) / (1 + totals.ProductionSpeed / 100) / totals.SpeedMultiplier
	)
	local stonesPerCycle = math.max(1, Config.Extractor.StonesPerCycle
		* (1 + effect.ElevatorYield * (parts.Elevator or 0)) * (1 + totals.Yield / 100) * totals.StoneMultiplier)
	-- The rarest are decided first; what is left can still be gold.
	local star = scanner >= effect.ScannerStarFrom and effect.ScannerStar * (scanner - effect.ScannerStarFrom + 1) or 0
	local crystal = scanner >= effect.ScannerCrystalFrom and effect.ScannerCrystal * (scanner - effect.ScannerCrystalFrom + 1) or 0
	local gold = math.clamp(totals.MutationChance + effect.ScannerGold * scanner, 0, 100 - star - crystal)
	local power = Config.GetOrePower(totals.Ores)
	local values = Config.MaterialStones
	local average = values.Basic.Value
		+ (values.Gold.Value - values.Basic.Value) * gold / 100
		+ (values.Crystal.Value - values.Basic.Value) * crystal / 100
		+ (values.Star.Value - values.Basic.Value) * star / 100
	return {
		Interval = interval,
		StonesPerCycle = stonesPerCycle,
		GoldChance = gold,
		CrystalChance = crystal,
		StarChance = star,
		OrePower = power,
		Ores = totals.Ores,
		-- Raw stone value, before Refinery and sale bonuses.
		ValuePerMinute = 60 / interval * stonesPerCycle * average * power,
	}
end

-- Refinery speed and sale prices, shared the same way.
function Config.GetRefineryStats(parts, totals, refits)
	local effect = Config.PartEffect
	local boiler = parts.Boiler or 0
	local saleMultiplier = (1 + totals.Profit / 100) * (1 + effect.PressValue * (parts.Press or 0))
		* totals.ValueMultiplier * (1 + Config.Refit.ValueBonus * (refits or 0))
	local power = Config.GetOrePower(totals.Ores)
	local prices = {}
	for id, material in pairs(Config.MaterialStones) do
		prices[id] = math.floor(material.Value * saleMultiplier * power + 0.5)
	end
	return {
		SecondsPerStone = Config.RefineryQueue.SecondsPerStone / (1 + effect.BoilerSpeed * boiler) / (1 + totals.ProductionSpeed / 100) / totals.SpeedMultiplier,
		StonesPerStone = totals.RefineMultiplier * (1 + effect.BoilerDouble * boiler / 100),
		DoubleChance = effect.BoilerDouble * boiler,
		JackpotChance = totals.JackpotChance,
		OrePower = power,
		Ores = totals.Ores,
		SaleMultiplier = saleMultiplier, -- without the ores
		Prices = prices, -- with this machine's ores, for stones made without any
	}
end

-- Credits a minute if every stone is carried on without waiting.
function Config.GetIncome(parts, extractorTotals, refineryTotals, refits)
	local dig = Config.GetExtractorStats(parts, extractorTotals)
	local refine = Config.GetRefineryStats(parts, refineryTotals, refits)
	local dug = 60 / dig.Interval * dig.StonesPerCycle
	local flow = math.min(1, 60 / refine.SecondsPerStone / dug)
	return dig.ValuePerMinute * flow * refine.StonesPerStone * refine.SaleMultiplier * refine.OrePower
		* (1 + refine.JackpotChance / 100 * (Config.JackpotMultiplier - 1))
end

-- Shards for crushing a stone. Mutations are worth more.
function Config.GetShardYield(stone)
	local base = Config.Shards.Yield[Config.GetRarity(stone.Rarity).Tier] or 1
	return math.floor(base * (Config.GetMutation(stone.Mutation).EffectFactor or 1) + 0.5)
end

-- 1 to 4 for a normal trait, nil for a special one.
function Config.GetTraitClass(trait)
	for index, class in ipairs(Config.TraitClasses) do
		if class.Name == trait.Class then
			return index
		end
	end
	return nil
end

-- Shards to improve trait number `index`, or to add one when it is nil.
-- Returns nil when that is not possible.
function Config.GetTraitCost(stone, index)
	local traits = stone.Traits or {}
	if index then
		local class = traits[index] and Config.Traits[traits[index].Name] and Config.GetTraitClass(traits[index])
		return class and Config.Shards.ImproveCost[class] or nil
	end
	return Config.Shards.AddTraitCost[#traits + 1]
end

-- Stones that "crush duplicates" takes: not the best of their kind, not in a
-- slot, and without a special trait.
function Config.GetDuplicates(inventory, equipped)
	local used, best = {}, {}
	for slot = 1, Config.MaxEquipmentSlots do
		if equipped[slot] then
			used[equipped[slot]] = true
		end
	end
	for _, stone in ipairs(inventory) do
		local current = best[stone.Id]
		if not current or (stone.Price or 0) > (current.Price or 0) then
			best[stone.Id] = stone
		end
	end
	local list = {}
	for _, stone in ipairs(inventory) do
		local special = false
		for _, trait in ipairs(stone.Traits or {}) do
			special = special or Config.GetSpecialTrait(trait.Name) ~= nil
		end
		if best[stone.Id] ~= stone and not used[stone.Uid] and not special then
			table.insert(list, stone)
		end
	end
	return list
end

function Config.GetMaterialStone(id)
	return Config.MaterialStones[id] or Config.MaterialStones.Basic
end

function Config.GetPlatform(indexOrId)
	if type(indexOrId) == "number" then
		return Config.Platforms[indexOrId]
	end
	for _, platform in ipairs(Config.Platforms) do
		if platform.Id == indexOrId then
			return platform
		end
	end
	return nil
end

return Config