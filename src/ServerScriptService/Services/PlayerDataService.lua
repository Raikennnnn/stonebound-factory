local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local PlayerDataService = {}
local profiles = {}

local function copyTraits(traits)
	local result = {}
	for _, trait in ipairs(traits or {}) do
		table.insert(result, {
			Name = trait.Name,
			DisplayName = trait.DisplayName,
			Value = trait.Value,
			Text = trait.Text,
			Class = trait.Class,
			PriceFactor = trait.PriceFactor,
			Assignment = trait.Assignment,
			IsUnique = trait.IsUnique == true,
		})
	end
	return result
end

local function copyStone(stone)
	if not stone then
		return nil
	end
	return {
		Uid = stone.Uid,
		Id = stone.Id,
		Name = stone.Name,
		DisplayName = stone.DisplayName or stone.Name,
		Rarity = stone.Rarity,
		Mutation = stone.Mutation or "None",
		Traits = copyTraits(stone.Traits),
		Price = stone.Price,
		BasePrice = stone.BasePrice,
		Assignment = stone.Assignment,
		PreferredAssignment = stone.PreferredAssignment,
		PlatformNumber = stone.PlatformNumber,
	}
end

function PlayerDataService.Initialize(player)
	local unlocked = {}
	for index = 1, Config.MaxRollPlatforms do
		unlocked["Platform" .. index] = index == 1
	end
	profiles[player] = {
		Credits = Config.StartingCredits,
		BaseLuck = Config.StartingLuck,
		Ore = Config.StartingOre,
		Shards = Config.StartingShards,
		CarriedStones = 0,
		CarriedBasic = 0,
		CarriedGold = 0,
		RefineryQueue = 0,
		RefinedReady = 0,
		CarriedRefined = 0,
		Inventory = {},
		DiscoveredStones = {},
		Equipped = { nil, nil, nil },
		FactoryLevel = 1,
		LotIndex = nil,
		PlatformCount = 1,
		UnlockedPlatforms = unlocked,
		NextStoneUid = 0,
		TutorialStage = 1,
		TutorialComplete = false,
		StarterStonePurchased = false,
		StarterStoneEquipped = false,
		TutorialGoldProduced = false,
	}
	return profiles[player]
end

function PlayerDataService.Remove(player)
	profiles[player] = nil
end

function PlayerDataService.Get(player)
	return profiles[player]
end

function PlayerDataService.Profiles()
	return profiles
end

function PlayerDataService.SetLotIndex(player, lotIndex)
	local profile = profiles[player]
	if profile then
		profile.LotIndex = lotIndex
	end
end

function PlayerDataService.SetTutorialStage(player, stage)
	local profile = profiles[player]
	if not profile then
		return false
	end
	stage = math.max(1, math.floor(tonumber(stage) or 1))
	if not profile.TutorialComplete and stage > (profile.TutorialStage or 1) then
		profile.TutorialStage = stage
	end
	if stage >= 10 then
		profile.TutorialStage = 10
		profile.TutorialComplete = true
	end
	return true
end

function PlayerDataService.MarkStarterPurchased(player)
	local profile = profiles[player]
	if profile then
		profile.StarterStonePurchased = true
		PlayerDataService.SetTutorialStage(player, 4)
	end
end

function PlayerDataService.IsPlatformUnlocked(player, platformId)
	local profile = profiles[player]
	return profile ~= nil and profile.UnlockedPlatforms[platformId] == true
end

function PlayerDataService.UnlockPlatform(player, platformId)
	local profile = profiles[player]
	if not profile then
		return false
	end
	local platform = Config.GetPlatform(platformId)
	if not platform then
		return false
	end
	local index = table.find(Config.Platforms, platform)
	if not index or index ~= profile.PlatformCount + 1 then
		return false
	end
	profile.PlatformCount = index
	profile.UnlockedPlatforms[platform.Id] = true
	return true
end

function PlayerDataService.AddCredits(player, amount)
	local profile = profiles[player]
	if profile then
		profile.Credits += math.max(0, math.floor(tonumber(amount) or 0))
		return true
	end
	return false
end

function PlayerDataService.TrySpendCredits(player, amount)
	local profile = profiles[player]
	amount = math.max(0, math.floor(tonumber(amount) or 0))
	if not profile or profile.Credits < amount then
		return false
	end
	profile.Credits -= amount
	return true
end

function PlayerDataService.AddOre(player, amount)
	local profile = profiles[player]
	if profile then
		profile.Ore += math.max(0, math.floor(tonumber(amount) or 0))
	end
end

function PlayerDataService.TrySpendOre(player, amount)
	local profile = profiles[player]
	amount = math.max(0, math.floor(tonumber(amount) or 0))
	if not profile or amount <= 0 or profile.Ore < amount then
		return false
	end
	profile.Ore -= amount
	return true
end

function PlayerDataService.AddStone(player, stone)
	local profile = profiles[player]
	if not profile then
		return nil
	end
	profile.NextStoneUid += 1
	stone.Uid = string.format("%d-%d", player.UserId, profile.NextStoneUid)
	stone.Assignment = stone.Assignment or stone.PreferredAssignment
	profile.DiscoveredStones = profile.DiscoveredStones or {}
	if stone.Id then
		profile.DiscoveredStones[stone.Id] = true
	end
	table.insert(profile.Inventory, stone)
	return stone
end

function PlayerDataService.FindStone(player, uid)
	local profile = profiles[player]
	if not profile then
		return nil
	end
	for _, stone in ipairs(profile.Inventory) do
		if stone.Uid == uid then
			return stone
		end
	end
	return nil
end

local function preferredAssignment(stone)
	if stone.PreferredAssignment then
		return stone.PreferredAssignment
	end
	for _, trait in ipairs(stone.Traits or {}) do
		if trait.Assignment and trait.Assignment ~= "Global" then
			return trait.Assignment
		end
	end
	return "Global"
end

function PlayerDataService.EquipStone(player, uid, slot, requestedAssignment)
	local profile = profiles[player]
	slot = math.floor(tonumber(slot) or 0)
	if not profile or slot < 1 or slot > Config.MaxEquipmentSlots then
		return false, "Invalid equipment slot."
	end
	if uid == nil then
		profile.Equipped[slot] = nil
		return true, "Stone unequipped."
	end
	local stone = PlayerDataService.FindStone(player, uid)
	if not stone then
		return false, "You do not own that stone."
	end

	for otherSlot = 1, Config.MaxEquipmentSlots do
		if profile.Equipped[otherSlot] == uid then
			profile.Equipped[otherSlot] = nil
		end
	end

	local assignment = requestedAssignment or preferredAssignment(stone)
	if assignment ~= "Extractor" and assignment ~= "Refinery" and assignment ~= "Global" then
		assignment = preferredAssignment(stone)
	end
	stone.Assignment = assignment
	profile.Equipped[slot] = uid

	if stone.Id == "CobbleStone" and assignment == "Extractor" then
		for _, trait in ipairs(stone.Traits or {}) do
			if trait.Name == "MutationChance" then
				profile.StarterStoneEquipped = true
				PlayerDataService.SetTutorialStage(player, 5)
				break
			end
		end
	end
	return true, string.format("%s equipped to %s.", stone.Name, assignment)
end

local function blankTotals()
	return {
		Profit = 0,
		Luck = 0,
		LuckMultiplier = 1,
		ProductionSpeed = 0,
		Yield = 0,
		MutationChance = 0,
		TraitCopyChance = 0,
	}
end

function PlayerDataService.GetMachineTraitTotals(player, machine)
	local profile = profiles[player]
	local totals = blankTotals()
	if not profile then
		return totals
	end
	for slot = 1, Config.MaxEquipmentSlots do
		local stone = PlayerDataService.FindStone(player, profile.Equipped[slot])
		if stone then
			for _, trait in ipairs(stone.Traits or {}) do
				local applies = trait.Assignment == "Global"
					or stone.Assignment == machine
					or (machine == "Global" and trait.Name == "Luck")
				if applies then
					if trait.Name == "Luck" then
						totals.LuckMultiplier *= math.max(1, trait.Value or 1)
					elseif totals[trait.Name] ~= nil then
						totals[trait.Name] += trait.Value or 0
					end
				end
			end
		end
	end
	totals.Luck = (profile.BaseLuck or Config.StartingLuck) * totals.LuckMultiplier
	return totals
end

function PlayerDataService.GetTraitTotals(player)
	local profile = profiles[player]
	local totals = blankTotals()
	if not profile then
		return totals
	end
	for slot = 1, Config.MaxEquipmentSlots do
		local stone = PlayerDataService.FindStone(player, profile.Equipped[slot])
		if stone then
			for _, trait in ipairs(stone.Traits or {}) do
				if trait.Name == "Luck" then
					totals.LuckMultiplier *= math.max(1, trait.Value or 1)
				elseif totals[trait.Name] ~= nil then
					totals[trait.Name] += trait.Value or 0
				end
			end
		end
	end
	totals.Luck = (profile.BaseLuck or Config.StartingLuck) * totals.LuckMultiplier
	return totals
end

function PlayerDataService.GetPlayerLuck(player)
	return PlayerDataService.GetTraitTotals(player).Luck
end

function PlayerDataService.SetMaterialCounts(player, carriedBasic, carriedGold, queueCount, readyCount, carriedRefined)
	local profile = profiles[player]
	if not profile then
		return
	end
	if carriedBasic ~= nil then profile.CarriedBasic = math.max(0, carriedBasic) end
	if carriedGold ~= nil then profile.CarriedGold = math.max(0, carriedGold) end
	profile.CarriedStones = (profile.CarriedBasic or 0) + (profile.CarriedGold or 0)
	if queueCount ~= nil then profile.RefineryQueue = math.max(0, queueCount) end
	if readyCount ~= nil then profile.RefinedReady = math.max(0, readyCount) end
	if carriedRefined ~= nil then profile.CarriedRefined = math.max(0, carriedRefined) end
end

-- Compatibility helpers retained for the existing UI and older calls.
function PlayerDataService.AddCarriedStones(player, count)
	local profile = profiles[player]
	if not profile or count <= 0 then return false end
	profile.CarriedBasic += count
	profile.CarriedStones += count
	return true
end

function PlayerDataService.TakeCarriedStones(player)
	local profile = profiles[player]
	if not profile then return 0 end
	local count = profile.CarriedStones or 0
	profile.CarriedBasic = 0
	profile.CarriedGold = 0
	profile.CarriedStones = 0
	return count
end

function PlayerDataService.SetRefineryQueue(player, count)
	local profile = profiles[player]
	if profile then profile.RefineryQueue = math.max(0, count) end
end

function PlayerDataService.GetRefineryQueue(player)
	local profile = profiles[player]
	return profile and (profile.RefineryQueue or 0) or 0
end

function PlayerDataService.Snapshot(player)
	local profile = profiles[player]
	if not profile then
		return nil
	end
	local discoveredStones = table.clone(profile.DiscoveredStones or {})
	for _, stone in ipairs(profile.Inventory or {}) do
		if stone.Id then
			discoveredStones[stone.Id] = true
		end
	end
	local snapshot = {
		Credits = profile.Credits,
		BaseLuck = profile.BaseLuck,
		Luck = PlayerDataService.GetPlayerLuck(player),
		Ore = profile.Ore,
		Shards = profile.Shards,
		CarriedStones = profile.CarriedStones or 0,
		CarriedBasic = profile.CarriedBasic or 0,
		CarriedGold = profile.CarriedGold or 0,
		RefineryQueue = profile.RefineryQueue or 0,
		RefinedReady = profile.RefinedReady or 0,
		CarriedRefined = profile.CarriedRefined or 0,
		FactoryLevel = profile.FactoryLevel,
		LotIndex = profile.LotIndex,
		PlatformCount = profile.PlatformCount or 1,
		UnlockedPlatforms = table.clone(profile.UnlockedPlatforms),
		Inventory = {},
		DiscoveredStones = discoveredStones,
		Equipped = table.clone(profile.Equipped),
		TutorialStage = profile.TutorialStage or 1,
		TutorialComplete = profile.TutorialComplete == true,
		StarterStonePurchased = profile.StarterStonePurchased == true,
		StarterStoneEquipped = profile.StarterStoneEquipped == true,
	}
	for _, stone in ipairs(profile.Inventory) do
		table.insert(snapshot.Inventory, copyStone(stone))
	end
	return snapshot
end

return PlayerDataService