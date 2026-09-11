local Config = {}

Config.MaxLots = 1
Config.LotSpacing = 110
Config.RollCooldown = 3
Config.StartingCredits = 100
Config.StartingOre = 0
Config.StartingShards = 0

Config.Rarities = {
	{ Name = "Common", Weight = 600, Color = Color3.fromRGB(190, 190, 190), Price = 15 },
	{ Name = "Uncommon", Weight = 260, Color = Color3.fromRGB(95, 220, 125), Price = 35 },
	{ Name = "Rare", Weight = 110, Color = Color3.fromRGB(85, 160, 255), Price = 75 },
	{ Name = "Epic", Weight = 30, Color = Color3.fromRGB(190, 100, 255), Price = 150 },
}

Config.Traits = {
	Profit = { Min = 1, Max = 8, Suffix = "% Profit" },
	Luck = { Min = 1, Max = 6, Suffix = "% Luck" },
	Yield = { Min = 1, Max = 10, Suffix = "% Yield" },
}

Config.Platforms = {
	{ Id = "Pebble", Name = "Pebble Platform", Description = "Common to Rare stones", MinRarity = "Common", MaxRarity = "Rare", UnlockCost = 0, RequiredLevel = 1 },
	{ Id = "Crystal", Name = "Crystal Platform", Description = "Rare to Epic stones", MinRarity = "Rare", MaxRarity = "Epic", UnlockCost = 250, RequiredLevel = 2 },
	{ Id = "Ancient", Name = "Ancient Platform", Description = "Epic discoveries", MinRarity = "Epic", MaxRarity = "Epic", UnlockCost = 600, RequiredLevel = 3 },
	{ Id = "Magma", Name = "Magma Platform", Description = "Volcanic stone discoveries", UnlockCost = 1200, RequiredLevel = 4 },
	{ Id = "Celestial", Name = "Celestial Platform", Description = "Stones from the upper sky", UnlockCost = 2500, RequiredLevel = 5 },
	{ Id = "Void", Name = "Void Platform", Description = "The rarest discoveries", UnlockCost = 5000, RequiredLevel = 6 },
}

Config.PebbleStones = {
	{ Id = "RiverPebble", Name = "River Pebble", Rarity = "Common", TraitBias = "Yield" },
	{ Id = "IronNodule", Name = "Iron Nodule", Rarity = "Common", TraitBias = "Profit" },
	{ Id = "Glowstone", Name = "Glowstone", Rarity = "Uncommon", TraitBias = "Luck" },
	{ Id = "MossAgate", Name = "Moss Agate", Rarity = "Uncommon", TraitBias = "Yield" },
	{ Id = "BlueQuartz", Name = "Blue Quartz", Rarity = "Rare", TraitBias = "Profit" },
	{ Id = "StarShard", Name = "Star Shard", Rarity = "Epic", TraitBias = "Luck" },
}

Config.Machines = {
	Extractor = { OrePerTick = 2, TickSeconds = 4 },
	Refinery = { OrePerTick = 2, CreditsPerTick = 12, TickSeconds = 4 },
}

Config.FactoryUpgrade = {
	BaseCost = 125,
	ProductionMultiplier = 0.25,
}

function Config.GetRarity(name)
	for _, rarity in ipairs(Config.Rarities) do
		if rarity.Name == name then
			return rarity
		end
	end
	return Config.Rarities[1]
end

return Config
