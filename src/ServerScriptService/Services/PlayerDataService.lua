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
		Odds = stone.Odds,
		Assignment = stone.Assignment,
		PreferredAssignment = stone.PreferredAssignment,
		PlatformNumber = stone.PlatformNumber,
	}
end

-- Roll animation choices, with the values the client may ask for.
local DEFAULT_SETTINGS = { Animations = true, Mode = "Rarity", MinRarity = "Epic", NewStones = true, SpecialTraits = true, MinOdds = 500000 }

local function cleanSettings(settings)
	local clean = table.clone(DEFAULT_SETTINGS)
	if type(settings) ~= "table" then
		return clean
	end
	for _, name in ipairs({ "Animations", "NewStones", "SpecialTraits" }) do
		if type(settings[name]) == "boolean" then
			clean[name] = settings[name]
		end
	end
	if settings.Mode == "Odds" then
		clean.Mode = "Odds"
	end
	if type(settings.MinRarity) == "string" and Config.GetRarity(settings.MinRarity).Name == settings.MinRarity then
		clean.MinRarity = settings.MinRarity
	end
	if type(settings.MinOdds) == "number" and settings.MinOdds >= 1 and settings.MinOdds <= 1e12 then
		clean.MinOdds = settings.MinOdds
	end
	return clean
end

local function copyPlain(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in pairs(value) do
		copy[key] = copyPlain(item)
	end
	return copy
end

local function newParts()
	local parts = {}
	for _, part in ipairs(Config.MachineParts) do
		parts[part.Id] = 0
	end
	return parts
end

function PlayerDataService.Initialize(player)
	local unlocked = {}
	for index = 1, Config.MaxRollPlatforms do
		unlocked["Platform" .. index] = index == 1
	end
	profiles[player] = {
		Credits = Config.StartingCredits,
		BaseLuck = Config.StartingLuck,
		LuckLevel = 0,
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
		RolledStones = {},
		Equipped = {}, -- [slot] = Uid, see Config.GetSlotMachine
		Parts = newParts(),
		Refits = 0,
		Quests = {},
		NightShift = nil, -- { Credits, Minutes } waiting to be collected
		LotIndex = nil,
		PlatformCount = 1,
		UnlockedPlatforms = unlocked,
		NextStoneUid = 0,
		TutorialStage = 1,
		TutorialComplete = false,
		StarterStonePurchased = false,
		StarterStoneEquipped = false,
		TutorialGoldProduced = false,
		Settings = cleanSettings(nil),
	}
	return profiles[player]
end

---------------------------------------------------------------------------
-- Saving. Only plain numbers, strings and tables leave this section.
---------------------------------------------------------------------------

local SAVE_VERSION = 3 -- 2: separate slots for each machine, 3: odds of ores at the starting Luck
local SAVED_FIELDS = {
	"Credits", "LuckLevel", "Ore", "Shards", "Refits", "PlatformCount", "NextStoneUid",
	"TutorialStage", "TutorialComplete", "StarterStonePurchased", "StarterStoneEquipped", "TutorialGoldProduced",
}

function PlayerDataService.Export(player)
	local profile = profiles[player]
	if not profile then
		return nil
	end
	local data = { Version = SAVE_VERSION }
	for _, name in ipairs(SAVED_FIELDS) do
		data[name] = profile[name]
	end
	data.LastSeen = os.time()
	data.Parts = table.clone(profile.Parts)
	data.Quests = copyPlain(profile.Quests)
	data.NightShift = copyPlain(profile.NightShift)
	data.Inventory = copyPlain(profile.Inventory)
	-- Stones this version does not know are kept for a later one.
	data.UnknownStones = copyPlain(profile.UnknownStones)
	data.DiscoveredStones = table.clone(profile.DiscoveredStones)
	data.RolledStones = table.clone(profile.RolledStones)
	data.Settings = table.clone(profile.Settings)
	-- Text keys: storage cannot hold a list with empty places in it.
	data.Equipped = {}
	for slot = 1, Config.MaxEquipmentSlots do
		if profile.Equipped[slot] then
			data.Equipped[tostring(slot)] = profile.Equipped[slot]
		end
	end
	return data
end

-- Fills a fresh profile with saved progress.
function PlayerDataService.Import(player, data)
	local profile = profiles[player]
	if not profile or type(data) ~= "table" then
		return
	end
	for _, name in ipairs(SAVED_FIELDS) do
		if type(data[name]) == type(profile[name]) then
			profile[name] = data[name]
		end
	end
	for _, part in ipairs(Config.MachineParts) do
		local level = type(data.Parts) == "table" and data.Parts[part.Id]
		-- Before the parts there was one Factory level for speed and value.
		if data.FactoryLevel and not data.Parts and (part.Id == "Drill" or part.Id == "Press") then
			level = data.FactoryLevel - 1
		end
		profile.Parts[part.Id] = math.clamp(math.floor(tonumber(level) or 0), 0, Config.MaxPartLevel)
	end
	profile.Quests = copyPlain(data.Quests) or {}
	profile.NightShift = copyPlain(data.NightShift)
	profile.LuckLevel = math.clamp(profile.LuckLevel, 0, Config.LuckUpgrade.MaxLevel)
	PlayerDataService.RefreshBaseLuck(player)
	profile.PlatformCount = math.clamp(profile.PlatformCount, 1, Config.MaxRollPlatforms)
	for index = 1, Config.MaxRollPlatforms do
		profile.UnlockedPlatforms["Platform" .. index] = index <= profile.PlatformCount
	end
	profile.DiscoveredStones = table.clone(data.DiscoveredStones or {})
	profile.RolledStones = table.clone(data.RolledStones or {})
	profile.Settings = cleanSettings(data.Settings)

	local owned = {}
	for _, list in ipairs({ data.Inventory or {}, data.UnknownStones or {} }) do
		for _, saved in ipairs(list) do
			local stone = copyPlain(saved)
			if Config.GetStone(stone.Id) then
				if stone.Odds and (tonumber(data.Version) or 1) < 3 then
					stone.Odds = Config.GetRollOdds(stone.Id, stone.Mutation, stone.Traits)
				end
				stone.Price = Config.GetOrePrice(stone.Id, stone.Mutation, stone.Traits)
				table.insert(profile.Inventory, stone)
				owned[stone.Uid] = true
			else
				profile.UnknownStones = profile.UnknownStones or {}
				table.insert(profile.UnknownStones, stone)
			end
		end
	end
	local before = (tonumber(data.Version) or 1) < 2
	for slot = 1, Config.MaxEquipmentSlots do
		local uid = (data.Equipped or {})[tostring(slot)]
		if uid and owned[uid] then
			local place = slot
			local stone = PlayerDataService.FindStone(player, uid)
			-- Both machines used to share three slots.
			if before and slot <= Config.SlotsPerMachine and stone.Assignment == "Refinery" then
				place += Config.SlotsPerMachine
			end
			profile.Equipped[place] = uid
			stone.Assignment = Config.GetSlotMachine(place)
		end
	end
	PlayerDataService.AddNightShift(player, os.time() - (tonumber(data.LastSeen) or os.time()))
	-- A stone that was on the platform is gone, so the lever comes first again.
	if not profile.StarterStonePurchased then
		profile.TutorialStage = math.min(profile.TutorialStage, 2)
	end
end

-- What the factory earned at reduced speed while nobody was there.
function PlayerDataService.AddNightShift(player, seconds)
	local profile = profiles[player]
	if not profile or not profile.StarterStoneEquipped or seconds < Config.NightShift.MinSeconds then
		return
	end
	local minutes = math.floor(math.min(seconds / 60, Config.GetNightHours(profile.Parts) * 60))
	local credits = math.floor(PlayerDataService.GetIncome(player) * Config.NightShift.Share * minutes)
	local before = profile.NightShift or { Credits = 0, Minutes = 0 }
	profile.NightShift = { Credits = before.Credits + credits, Minutes = before.Minutes + minutes }
end

function PlayerDataService.RefreshBaseLuck(player)
	local profile = profiles[player]
	profile.BaseLuck = Config.StartingLuck + profile.LuckLevel * Config.LuckUpgrade.LuckPerLevel + profile.Refits * Config.Refit.Luck
end

function PlayerDataService.SetSettings(player, settings)
	local profile = profiles[player]
	if profile then
		profile.Settings = cleanSettings(settings)
	end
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

-- Puts a stone in a slot, or empties the slot when uid is nil. Without a slot,
-- the stone goes to the first free place of `machine` (or of the machine its
-- traits work in), replacing the first stone there when all are taken.
function PlayerDataService.EquipStone(player, uid, slot, machine)
	local profile = profiles[player]
	if not profile then
		return false, "Player data is not ready."
	end
	slot = tonumber(slot) or 0
	slot = slot == slot and math.floor(slot) or 0 -- NaN is no slot
	if uid == nil then
		if slot < 1 or slot > Config.MaxEquipmentSlots then
			return false, "Invalid equipment slot."
		end
		profile.Equipped[slot] = nil
		return true, "Stone taken out."
	end
	local stone = PlayerDataService.FindStone(player, uid)
	if not stone then
		return false, "You do not own that stone."
	end
	if slot < 1 or slot > Config.MaxEquipmentSlots then
		if machine ~= "Extractor" and machine ~= "Refinery" then
			machine = Config.GetBestMachine(stone) == "Refinery" and "Refinery" or "Extractor"
		end
		local first = Config.GetFirstSlot(machine)
		slot = first
		for place = first, first + Config.SlotsPerMachine - 1 do
			if not profile.Equipped[place] then
				slot = place
				break
			end
		end
	end
	for other = 1, Config.MaxEquipmentSlots do
		if profile.Equipped[other] == uid then
			profile.Equipped[other] = nil
		end
	end
	stone.Assignment = Config.GetSlotMachine(slot)
	profile.Equipped[slot] = uid

	if stone.Id == "CobbleStone" and stone.Assignment == "Extractor" then
		for _, trait in ipairs(stone.Traits or {}) do
			if trait.Name == "MutationChance" then
				profile.StarterStoneEquipped = true
				PlayerDataService.SetTutorialStage(player, 5)
				break
			end
		end
	end
	return true, string.format("%s placed in the %s.", stone.DisplayName or stone.Name, stone.Assignment)
end

-- Trait totals from the equipped stones, for one machine or (nil) everything.
function PlayerDataService.GetMachineTraitTotals(player, machine)
	local totals = Config.NewTraitTotals()
	local profile = profiles[player]
	if profile then
		for slot = 1, Config.MaxEquipmentSlots do
			local stone = PlayerDataService.FindStone(player, profile.Equipped[slot])
			if stone then
				Config.AddStoneTraits(totals, stone, machine)
			end
		end
	end
	return totals
end

function PlayerDataService.GetIncome(player)
	local profile = profiles[player]
	return Config.GetIncome(
		profile.Parts,
		PlayerDataService.GetMachineTraitTotals(player, "Extractor"),
		PlayerDataService.GetMachineTraitTotals(player, "Refinery"),
		profile.Refits
	)
end

-- Things that happened, for quests: Event(player, "Sell", 1, details).
local listeners = {}
function PlayerDataService.OnEvent(callback)
	table.insert(listeners, callback)
end

function PlayerDataService.Event(player, kind, amount, details)
	for _, callback in ipairs(listeners) do
		callback(player, kind, amount or 1, details)
	end
end

function PlayerDataService.RemoveStone(player, uid)
	local profile = profiles[player]
	for index, stone in ipairs(profile and profile.Inventory or {}) do
		if stone.Uid == uid then
			table.remove(profile.Inventory, index)
			return stone
		end
	end
	return nil
end

function PlayerDataService.GetPlayerLuck(player)
	local profile = profiles[player]
	local base = profile and profile.BaseLuck or Config.StartingLuck
	return math.min(Config.MaxLuck, base * PlayerDataService.GetMachineTraitTotals(player).LuckMultiplier)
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

-- What changes while the factory runs. The inventory is left out: sending every
-- ore again for each finished stone made the game stutter.
function PlayerDataService.SmallSnapshot(player)
	local profile = profiles[player]
	return profile and {
		Small = true,
		Credits = profile.Credits,
		Shards = profile.Shards,
		CarriedStones = profile.CarriedStones or 0,
		CarriedBasic = profile.CarriedBasic or 0,
		CarriedGold = profile.CarriedGold or 0,
		RefineryQueue = profile.RefineryQueue or 0,
		RefinedReady = profile.RefinedReady or 0,
		CarriedRefined = profile.CarriedRefined or 0,
		Quests = copyPlain(profile.Quests),
		Income = PlayerDataService.GetIncome(player),
		TutorialStage = profile.TutorialStage or 1,
		TutorialComplete = profile.TutorialComplete == true,
	}
end

function PlayerDataService.Snapshot(player)
	local profile = profiles[player]
	if not profile then
		return nil
	end
	-- Empty slots are false: a list with holes loses its end on the way to a client.
	local equipped = {}
	for slot = 1, Config.MaxEquipmentSlots do
		equipped[slot] = profile.Equipped[slot] or false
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
		LuckLevel = profile.LuckLevel or 0,
		Luck = PlayerDataService.GetPlayerLuck(player),
		Ore = profile.Ore,
		Shards = profile.Shards,
		CarriedStones = profile.CarriedStones or 0,
		CarriedBasic = profile.CarriedBasic or 0,
		CarriedGold = profile.CarriedGold or 0,
		RefineryQueue = profile.RefineryQueue or 0,
		RefinedReady = profile.RefinedReady or 0,
		CarriedRefined = profile.CarriedRefined or 0,
		Parts = table.clone(profile.Parts),
		Refits = profile.Refits,
		Quests = copyPlain(profile.Quests),
		NightShift = copyPlain(profile.NightShift),
		Income = PlayerDataService.GetIncome(player),
		LotIndex = profile.LotIndex,
		PlatformCount = profile.PlatformCount or 1,
		UnlockedPlatforms = table.clone(profile.UnlockedPlatforms),
		Inventory = {},
		DiscoveredStones = discoveredStones,
		Equipped = equipped,
		TutorialStage = profile.TutorialStage or 1,
		TutorialComplete = profile.TutorialComplete == true,
		StarterStonePurchased = profile.StarterStonePurchased == true,
		StarterStoneEquipped = profile.StarterStoneEquipped == true,
		Settings = table.clone(profile.Settings),
	}
	for _, stone in ipairs(profile.Inventory) do
		table.insert(snapshot.Inventory, copyStone(stone))
	end
	return snapshot
end

return PlayerDataService