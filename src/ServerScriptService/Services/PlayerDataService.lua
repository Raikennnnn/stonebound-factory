local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local PlayerDataService = {}
local profiles = {}

local function copyTraits(traits)
	local result = {}
	for _, trait in ipairs(traits or {}) do
		 table.insert(result, { Name = trait.Name, Value = trait.Value, Text = trait.Text })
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
		Rarity = stone.Rarity,
		Traits = copyTraits(stone.Traits),
		Price = stone.Price,
	}
end

function PlayerDataService.Initialize(player)
	profiles[player] = {
		Credits = Config.StartingCredits,
		Ore = Config.StartingOre,
		Shards = Config.StartingShards,
		Inventory = {},
		Equipped = { nil, nil, nil },
		FactoryLevel = 1,
		LotIndex = nil,
		UnlockedPlatforms = { Pebble = true },
		NextStoneUid = 0,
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

function PlayerDataService.IsPlatformUnlocked(player, platformId)
	local profile = profiles[player]
	return profile ~= nil and profile.UnlockedPlatforms[platformId] == true
end

function PlayerDataService.UnlockPlatform(player, platformId)
	local profile = profiles[player]
	if not profile then
		return false
	end
	profile.UnlockedPlatforms[platformId] = true
	return true
end

function PlayerDataService.AddCredits(player, amount)
	local profile = profiles[player]
	if profile then
		profile.Credits += math.max(0, math.floor(amount))
	end
end

function PlayerDataService.TrySpendCredits(player, amount)
	local profile = profiles[player]
	amount = math.max(0, math.floor(amount))
	if not profile or profile.Credits < amount then
		return false
	end
	profile.Credits -= amount
	return true
end

function PlayerDataService.AddOre(player, amount)
	local profile = profiles[player]
	if profile then
		profile.Ore += math.max(0, math.floor(amount))
	end
end

function PlayerDataService.TrySpendOre(player, amount)
	local profile = profiles[player]
	amount = math.max(0, math.floor(amount))
	if not profile or profile.Ore < amount then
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

function PlayerDataService.EquipStone(player, uid, slot)
	local profile = profiles[player]
	local stone = PlayerDataService.FindStone(player, uid)
	slot = math.floor(tonumber(slot) or 0)
	if not profile or not stone or slot < 1 or slot > 3 then
		return false, "Invalid stone or slot."
	end
	profile.Equipped[slot] = uid
	return true
end

function PlayerDataService.GetTraitTotals(player)
	local profile = profiles[player]
	local totals = { Profit = 0, Luck = 0, Yield = 0 }
	if not profile then
		return totals
	end
	for _, uid in ipairs(profile.Equipped) do
		local stone = PlayerDataService.FindStone(player, uid)
		if stone then
			for _, trait in ipairs(stone.Traits) do
				if totals[trait.Name] then
					totals[trait.Name] += trait.Value
				end
			end
		end
	end
	return totals
end

function PlayerDataService.Snapshot(player)
	local profile = profiles[player]
	if not profile then
		return nil
	end
	local snapshot = {
		Credits = profile.Credits,
		Ore = profile.Ore,
		Shards = profile.Shards,
		FactoryLevel = profile.FactoryLevel,
		LotIndex = profile.LotIndex,
		UnlockedPlatforms = table.clone(profile.UnlockedPlatforms),
		Inventory = {},
		Equipped = table.clone(profile.Equipped),
	}
	for _, stone in ipairs(profile.Inventory) do
		table.insert(snapshot.Inventory, copyStone(stone))
	end
	return snapshot
end

return PlayerDataService
