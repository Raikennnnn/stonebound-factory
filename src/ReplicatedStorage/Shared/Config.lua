local Config = {}

Config.MaxLots = 1
Config.LotSpacing = 220
Config.RollCooldown = 3
Config.StartingCredits = 300
Config.StartingLuck = 1
Config.StartingOre = 0
Config.StartingShards = 0
Config.MaxEquipmentSlots = 3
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

Config.Stones = {
	{ Id = "CobbleStone", Name = "Cobble Stone", Rarity = "Common", Chance = 16.749750748, BasePrice = 150 },
	{ Id = "RiverPebble", Name = "River Pebble", Rarity = "Common", Chance = 14.656031904, BasePrice = 200 },
	{ Id = "CoalChunk", Name = "Coal Chunk", Rarity = "Common", Chance = 12.562313061, BasePrice = 250 },
	{ Id = "CopperNodule", Name = "Copper Nodule", Rarity = "Common", Chance = 10.468594217, BasePrice = 300 },
	{ Id = "SlateShard", Name = "Slate Shard", Rarity = "Common", Chance = 8.374875374, BasePrice = 400 },
	{ Id = "Ironstone", Name = "Ironstone", Rarity = "Common", Chance = 6.979062812, BasePrice = 500 },

	{ Id = "BlueQuartz", Name = "Blue Quartz", Rarity = "Rare", Chance = 4.833499501, BasePrice = 900 },
	{ Id = "MossAgate", Name = "Moss Agate", Rarity = "Rare", Chance = 4.229312064, BasePrice = 1200 },
	{ Id = "AmberGearstone", Name = "Amber Gearstone", Rarity = "Rare", Chance = 3.625124626, BasePrice = 1600 },
	{ Id = "SilverGeode", Name = "Silver Geode", Rarity = "Rare", Chance = 3.020937188, BasePrice = 2100 },
	{ Id = "SteamOpal", Name = "Steam Opal", Rarity = "Rare", Chance = 2.416749751, BasePrice = 2800 },
	{ Id = "CobaltCrystal", Name = "Cobalt Crystal", Rarity = "Rare", Chance = 2.013958126, BasePrice = 3600 },

	{ Id = "EmberGeode", Name = "Ember Geode", Rarity = "Epic", Chance = 1.691724826, BasePrice = 7500 },
	{ Id = "FrostCrystal", Name = "Frost Crystal", Rarity = "Epic", Chance = 1.480259222, BasePrice = 10000 },
	{ Id = "Stormglass", Name = "Stormglass", Rarity = "Epic", Chance = 1.268793619, BasePrice = 14000 },
	{ Id = "RunedGranite", Name = "Runed Granite", Rarity = "Epic", Chance = 1.057328016, BasePrice = 19000 },
	{ Id = "ManaOre", Name = "Mana Ore", Rarity = "Epic", Chance = 0.845862413, BasePrice = 26000 },
	{ Id = "BrassheartQuartz", Name = "Brassheart Quartz", Rarity = "Epic", Chance = 0.704885344, BasePrice = 35000 },

	{ Id = "Sunstone", Name = "Sunstone", Rarity = "Legendary", Chance = 0.483349950, BasePrice = 80000 },
	{ Id = "Moonstone", Name = "Moonstone", Rarity = "Legendary", Chance = 0.422931206, BasePrice = 110000 },
	{ Id = "DragonforgeOre", Name = "Dragonforge Ore", Rarity = "Legendary", Chance = 0.362512463, BasePrice = 150000 },
	{ Id = "PhoenixGeode", Name = "Phoenix Geode", Rarity = "Legendary", Chance = 0.302093719, BasePrice = 210000 },
	{ Id = "Titanstone", Name = "Titanstone", Rarity = "Legendary", Chance = 0.241674975, BasePrice = 290000 },
	{ Id = "RoyalAetherite", Name = "Royal Aetherite", Rarity = "Legendary", Chance = 0.201395813, BasePrice = 400000 },

	{ Id = "LeviathanPearlstone", Name = "Leviathan Pearlstone", Rarity = "Mythical", Chance = 0.145004985, BasePrice = 1000000 },
	{ Id = "WorldrootEmerald", Name = "Worldroot Emerald", Rarity = "Mythical", Chance = 0.126879362, BasePrice = 1400000 },
	{ Id = "OracleOpal", Name = "Oracle Opal", Rarity = "Mythical", Chance = 0.108753739, BasePrice = 2000000 },
	{ Id = "AstralAdamant", Name = "Astral Adamant", Rarity = "Mythical", Chance = 0.090628116, BasePrice = 2800000 },
	{ Id = "ChimeraCore", Name = "Chimera Core", Rarity = "Mythical", Chance = 0.072502493, BasePrice = 4000000 },
	{ Id = "CelestialLodestone", Name = "Celestial Lodestone", Rarity = "Mythical", Chance = 0.060418744, BasePrice = 5600000 },

	{ Id = "WhisperingVoidstone", Name = "Whispering Voidstone", Rarity = "Secret", Chance = 0.048334995, BasePrice = 15000000 },
	{ Id = "HiddenGearheart", Name = "Hidden Gearheart", Rarity = "Secret", Chance = 0.042293121, BasePrice = 22000000 },
	{ Id = "PhantomPrism", Name = "Phantom Prism", Rarity = "Secret", Chance = 0.036251246, BasePrice = 32000000 },
	{ Id = "EclipseFragment", Name = "Eclipse Fragment", Rarity = "Secret", Chance = 0.030209372, BasePrice = 46000000 },
	{ Id = "ForbiddenLodestone", Name = "Forbidden Lodestone", Rarity = "Secret", Chance = 0.024167498, BasePrice = 68000000 },
	{ Id = "SilentSingularity", Name = "Silent Singularity", Rarity = "Secret", Chance = 0.020139581, BasePrice = 100000000 },

	{ Id = "SeraphicSunCore", Name = "Seraphic Sun Core", Rarity = "Godly", Chance = 0.024167498, BasePrice = 300000000 },
	{ Id = "DivineGearstone", Name = "Divine Gearstone", Rarity = "Godly", Chance = 0.021146560, BasePrice = 450000000 },
	{ Id = "HeavenforgedCrystal", Name = "Heavenforged Crystal", Rarity = "Godly", Chance = 0.018125623, BasePrice = 675000000 },
	{ Id = "CreatorKeystone", Name = "Creator Keystone", Rarity = "Godly", Chance = 0.015104686, BasePrice = 1000000000 },
	{ Id = "OmniscientOpal", Name = "Omniscient Opal", Rarity = "Godly", Chance = 0.012083749, BasePrice = 1500000000 },
	{ Id = "ThroneheartAetherite", Name = "Throneheart Aetherite", Rarity = "Godly", Chance = 0.010069791, BasePrice = 2250000000 },

	{ Id = "ChronomancerQuartz", Name = "Chronomancer Quartz", Rarity = "Arcane", Chance = 0.014500499, BasePrice = 7500000000 },
	{ Id = "SpellboundCogstone", Name = "Spellbound Cogstone", Rarity = "Arcane", Chance = 0.012687936, BasePrice = 11000000000 },
	{ Id = "MysticAetherite", Name = "Mystic Aetherite", Rarity = "Arcane", Chance = 0.010875374, BasePrice = 16500000000 },
	{ Id = "AlchemistStarstone", Name = "Alchemist Starstone", Rarity = "Arcane", Chance = 0.009062812, BasePrice = 25000000000 },
	{ Id = "EnchantedBrassCore", Name = "Enchanted Brass Core", Rarity = "Arcane", Chance = 0.007250249, BasePrice = 37500000000 },
	{ Id = "SorcererSteamglass", Name = "Sorcerer Steamglass", Rarity = "Arcane", Chance = 0.006041874, BasePrice = 56000000000 },

	{ Id = "SovereignCogstone", Name = "Sovereign Cogstone", Rarity = "Clockwork", Chance = 0.006041874, BasePrice = 200000000000 },
	{ Id = "BrassTimecore", Name = "Brass Timecore", Rarity = "Clockwork", Chance = 0.005286640, BasePrice = 300000000000 },
	{ Id = "PendulumPrism", Name = "Pendulum Prism", Rarity = "Clockwork", Chance = 0.004531406, BasePrice = 450000000000 },
	{ Id = "SteamheartOre", Name = "Steamheart Ore", Rarity = "Clockwork", Chance = 0.003776171, BasePrice = 675000000000 },
	{ Id = "AutomatonSoulstone", Name = "Automaton Soulstone", Rarity = "Clockwork", Chance = 0.003020937, BasePrice = 1000000000000 },
	{ Id = "GrandmasterGeargem", Name = "Grandmaster Geargem", Rarity = "Clockwork", Chance = 0.002517448, BasePrice = 1500000000000 },

	{ Id = "EmberRuneCore", Name = "Ember Rune Core", Rarity = "Runeforged", Chance = 0.002416750, BasePrice = 6000000000000 },
	{ Id = "FrostRuneCrystal", Name = "Frost Rune Crystal", Rarity = "Runeforged", Chance = 0.002114656, BasePrice = 9000000000000 },
	{ Id = "StormScribedStone", Name = "Storm-Scribed Stone", Rarity = "Runeforged", Chance = 0.001812562, BasePrice = 14000000000000 },
	{ Id = "BloodironGlyphstone", Name = "Bloodiron Glyphstone", Rarity = "Runeforged", Chance = 0.001510469, BasePrice = 21000000000000 },
	{ Id = "ElderRuneheart", Name = "Elder Runeheart", Rarity = "Runeforged", Chance = 0.001208375, BasePrice = 32000000000000 },
	{ Id = "RuneforgeNexus", Name = "Runeforge Nexus", Rarity = "Runeforged", Chance = 0.001006979, BasePrice = 48000000000000 },

	{ Id = "AetherCrownstone", Name = "Aether Crownstone", Rarity = "Aetherbound", Chance = 0.001208375, BasePrice = 200000000000000 },
	{ Id = "InfiniteSkycore", Name = "Infinite Skycore", Rarity = "Aetherbound", Chance = 0.001057328, BasePrice = 320000000000000 },
	{ Id = "CelestialEngineHeart", Name = "Celestial Engine Heart", Rarity = "Aetherbound", Chance = 0.000906281, BasePrice = 500000000000000 },
	{ Id = "StarfurnaceCrystal", Name = "Starfurnace Crystal", Rarity = "Aetherbound", Chance = 0.000755234, BasePrice = 800000000000000 },
	{ Id = "EternityGearstone", Name = "Eternity Gearstone", Rarity = "Aetherbound", Chance = 0.000604187, BasePrice = 1250000000000000 },
	{ Id = "StoneboundPrime", Name = "Stonebound Prime", Rarity = "Aetherbound", Chance = 0.000503490, BasePrice = 2000000000000000 },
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

Config.MaxLuck = 150 -- percent, after every bonus; beyond this only the rarest stones would roll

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

Config.MaterialStones = {
	Basic = { Id = "Basic", Name = "Basic Stone", Value = 3, Color = Color3.fromRGB(115, 120, 130), Material = Enum.Material.Slate },
	Gold = { Id = "Gold", Name = "Gold Material Stone", Value = 9, Color = Color3.fromRGB(235, 185, 55), Material = Enum.Material.Metal },
}
Config.Extractor = {
	Interval = 10,
	MinInterval = 3,
	StonesPerCycle = 1,
	ConveyorCapacity = 18,
	BeltTravelSeconds = 3, -- chute, belt and drop, as shown by FactoryVisuals
}
Config.RefineryQueue = {
	SecondsPerStone = 2,
	MaxQueue = 24,
	OutputCapacity = 24,
	BeltTravelSeconds = 3.85,
}
-- Studs per second. Stones and belt slats both use these, so they move together.
Config.BeltSpeed = { Raw = 4.2, Refined = 8.1 }
Config.FactoryUpgrade = {
	BaseCost = 100,
	ProductionMultiplier = 0.25,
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
	}
end

-- Adds an equipped stone's traits. With a machine, only what works there: the
-- traits of stones assigned to it, plus Luck and special traits from any slot.
function Config.AddStoneTraits(totals, stone, machine)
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
function Config.GetExtractorStats(level, totals)
	local levelMultiplier = 1 + math.max(0, level - 1) * Config.FactoryUpgrade.ProductionMultiplier
	local interval = math.max(
		Config.Extractor.MinInterval,
		Config.Extractor.Interval / levelMultiplier / (1 + totals.ProductionSpeed / 100) / totals.SpeedMultiplier
	)
	local stonesPerCycle = math.max(1, Config.Extractor.StonesPerCycle * (1 + totals.Yield / 100) * totals.StoneMultiplier)
	local goldChance = math.clamp(totals.MutationChance, 0, 100)
	local basic, gold = Config.MaterialStones.Basic.Value, Config.MaterialStones.Gold.Value
	return {
		Interval = interval,
		StonesPerCycle = stonesPerCycle,
		GoldChance = goldChance,
		-- Base stone value, before Refinery profit and sale bonuses.
		ValuePerMinute = 60 / interval * stonesPerCycle * (basic + (gold - basic) * goldChance / 100),
	}
end

-- Refinery speed and sale prices, shared the same way.
function Config.GetRefineryStats(level, totals)
	local levelMultiplier = 1 + math.max(0, level - 1) * Config.FactoryUpgrade.ProductionMultiplier
	local saleMultiplier = (1 + totals.Profit / 100) * levelMultiplier * totals.ValueMultiplier
	local function salePrice(id)
		return math.floor(Config.MaterialStones[id].Value * saleMultiplier + 0.5)
	end
	return {
		SecondsPerStone = Config.RefineryQueue.SecondsPerStone / levelMultiplier / (1 + totals.ProductionSpeed / 100) / totals.SpeedMultiplier,
		StonesPerStone = totals.RefineMultiplier,
		JackpotChance = totals.JackpotChance,
		BasicPrice = salePrice("Basic"),
		GoldPrice = salePrice("Gold"),
	}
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