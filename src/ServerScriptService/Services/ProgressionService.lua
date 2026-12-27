local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local ProgressionService = {}
local PlayerDataService

function ProgressionService.Init(dataService)
	PlayerDataService = dataService
end

function ProgressionService.GetPlatformStates(player)
	local profile = PlayerDataService.Get(player)
	local count = profile and profile.PlatformCount or 1
	local states = {}
	for index, platform in ipairs(Config.Platforms) do
		table.insert(states, {
			Id = platform.Id,
			Name = platform.Name,
			Description = platform.Description,
			UnlockCost = platform.UnlockCost,
			RequiredLevel = platform.RequiredLevel,
			Unlocked = index <= count,
			IsNext = index == count + 1,
			PlatformNumber = index,
		})
	end
	return states
end

function ProgressionService.UnlockPlatform(player, platformId)
	local profile = PlayerDataService.Get(player)
	if not profile or type(platformId) ~= "string" then
		return { Ok = false, Message = "Invalid platform request." }
	end
	local platform = Config.GetPlatform(platformId)
	if not platform then
		return { Ok = false, Message = "That roll platform does not exist." }
	end
	local index = table.find(Config.Platforms, platform)
	if index <= profile.PlatformCount then
		return { Ok = false, Message = "That platform is already active." }
	end
	if index ~= profile.PlatformCount + 1 then
		return { Ok = false, Message = "Unlock the next platform first." }
	end
	if not PlayerDataService.TrySpendCredits(player, platform.UnlockCost) then
		return { Ok = false, Message = string.format("Need %s Credits for platform %d.", tostring(platform.UnlockCost), index) }
	end
	if not PlayerDataService.UnlockPlatform(player, platform.Id) then
		PlayerDataService.AddCredits(player, platform.UnlockCost)
		return { Ok = false, Message = "Could not activate that platform." }
	end
	return {
		Ok = true,
		Message = string.format("Roll Platform %d activated. Every lever pull now reveals %d independent stones.", index, profile.PlatformCount),
		PlatformCount = profile.PlatformCount,
	}
end

function ProgressionService.UpgradePart(player, partId)
	local profile = PlayerDataService.Get(player)
	local part = type(partId) == "string" and Config.GetPart(partId)
	if not profile or not part then
		return { Ok = false, Message = "That machine part does not exist." }
	end
	-- The Extractor stays off until the starter stone is equipped, so spending
	-- the starting Credits here first would leave a new player with no income.
	if not profile.StarterStonePurchased then
		return { Ok = false, Message = "Pull the lever and buy your Cobble Stone first." }
	end
	local cost = Config.GetPartCost(partId, profile.Parts[partId])
	if not cost then
		return { Ok = false, Message = part.Name .. " is already at its best." }
	end
	if not PlayerDataService.TrySpendCredits(player, cost) then
		return { Ok = false, Message = string.format("Need %d Credits for the %s.", cost, part.Name) }
	end
	profile.Parts[partId] += 1
	PlayerDataService.Event(player, "Upgrade", 1)
	return { Ok = true, Message = string.format("%s is now level %d.", part.Name, profile.Parts[partId]) }
end

-- Starts the factory over for a permanent bonus. Stones, Index, Shards and
-- quests stay.
function ProgressionService.Refit(player)
	local profile = PlayerDataService.Get(player)
	if not profile then
		return { Ok = false, Message = "Player data is not ready." }
	end
	local need = Config.GetRefitNeed(profile.Refits)
	if Config.GetPartTotal(profile.Parts) < need then
		return { Ok = false, Message = string.format("The Great Refit needs %d machine levels.", need) }
	end
	profile.Refits += 1
	for id in pairs(profile.Parts) do
		profile.Parts[id] = 0
	end
	profile.Credits = Config.StartingCredits
	profile.LuckLevel = 0
	PlayerDataService.RefreshBaseLuck(player)
	profile.PlatformCount = 1
	for index = 1, Config.MaxRollPlatforms do
		profile.UnlockedPlatforms["Platform" .. index] = index == 1
	end
	return { Ok = true, Message = string.format("The Great Refit is done! Stones now sell for %d%% more, forever.", profile.Refits * Config.Refit.ValueBonus * 100) }
end

function ProgressionService.UpgradeLuck(player)
	local profile = PlayerDataService.Get(player)
	if not profile then
		return { Ok = false, Message = "Player data is not ready." }
	end
	-- Same reason as UpgradeFactory: the starting Credits must buy the stone.
	if not profile.StarterStonePurchased then
		return { Ok = false, Message = "Pull the lever and buy your Cobble Stone first." }
	end
	local cost = Config.GetLuckUpgradeCost(profile.LuckLevel)
	if not cost then
		return { Ok = false, Message = "Your Luck is already at the maximum level." }
	end
	if not PlayerDataService.TrySpendCredits(player, cost) then
		return { Ok = false, Message = string.format("Need %d Credits to upgrade Luck.", cost) }
	end
	profile.LuckLevel += 1
	PlayerDataService.RefreshBaseLuck(player)
	PlayerDataService.Event(player, "Upgrade", 1)
	return { Ok = true, Message = string.format("Luck upgraded to %d%%. Rare stones appear more often.", profile.BaseLuck) }
end

return ProgressionService