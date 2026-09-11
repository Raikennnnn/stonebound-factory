local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local RollingService = {}
local PlayerDataService
local pending = {}
local lastRollAt = {}
local rng = Random.new()

function RollingService.Init(dataService)
	PlayerDataService = dataService
end

	local function chooseRarity(luck, minRarity, maxRarity)
	local minIndex = 1
	local maxIndex = #Config.Rarities
	for index, rarity in ipairs(Config.Rarities) do
		if rarity.Name == minRarity then
			minIndex = index
		end
		if rarity.Name == maxRarity then
			maxIndex = index
		end
	end
	local total = 0
	for index, rarity in ipairs(Config.Rarities) do
		if index >= minIndex and index <= maxIndex then
			local weight = rarity.Weight
			if rarity.Name == "Rare" or rarity.Name == "Epic" then
				weight *= 1 + luck / 100
			end
			total += weight
		end
	end
	local roll = rng:NextNumber(0, total)
	local cursor = 0
	for index, rarity in ipairs(Config.Rarities) do
		if index < minIndex or index > maxIndex then
			continue
		end
		local weight = rarity.Weight
		if rarity.Name == "Rare" or rarity.Name == "Epic" then
			weight *= 1 + luck / 100
		end
		cursor += weight
		if roll <= cursor then
			return rarity
		end
	end
	return Config.Rarities[1]
end

local function chooseStone(rarity)
	local choices = {}
	for _, stone in ipairs(Config.PebbleStones) do
		if stone.Rarity == rarity.Name then
			table.insert(choices, stone)
		end
	end
	if #choices == 0 then
		for _, stone in ipairs(Config.PebbleStones) do
			if stone.Rarity == "Common" then
				table.insert(choices, stone)
			end
		end
	end
	return choices[rng:NextInteger(1, #choices)]
end

local function makeTrait(name, value)
	local definition = Config.Traits[name]
	return { Name = name, Value = value, Text = string.format("+%d%s", value, definition.Suffix) }
end

function RollingService.Roll(player)
	if not PlayerDataService.Get(player) then
		return { Ok = false, Message = "Player data is not ready." }
	end
	local now = os.clock()
	local remaining = Config.RollCooldown - (now - (lastRollAt[player] or 0))
	if remaining > 0 then
		return { Ok = false, Message = string.format("Wait %.1fs before rolling again.", remaining) }
	end
	lastRollAt[player] = now
	local totals = PlayerDataService.GetTraitTotals(player)
	local platform = Config.Platforms[1]
	local rarity = chooseRarity(totals.Luck, platform.MinRarity, platform.MaxRarity)
	local base = chooseStone(rarity)
	local traits = {}
	local primary = base.TraitBias
	local primaryDef = Config.Traits[primary]
	local primaryValue = rng:NextInteger(primaryDef.Min, primaryDef.Max)
	table.insert(traits, makeTrait(primary, primaryValue))
	if rng:NextNumber() < 0.28 then
		local secondary = primary == "Profit" and "Yield" or "Profit"
		local secondaryDef = Config.Traits[secondary]
		table.insert(traits, makeTrait(secondary, rng:NextInteger(secondaryDef.Min, secondaryDef.Max)))
	end
	local result = {
		Id = base.Id,
		Name = base.Name,
		Rarity = rarity.Name,
		Traits = traits,
		Price = rarity.Price,
	}
	pending[player] = result
	return { Ok = true, Result = result, Message = "A stone has surfaced." }
end

function RollingService.Purchase(player)
	local result = pending[player]
	if not result then
		return { Ok = false, Message = "Roll a stone first." }
	end
	if not PlayerDataService.TrySpendCredits(player, result.Price) then
		return { Ok = false, Message = "Not enough Credits." }
	end
	local purchased = PlayerDataService.AddStone(player, table.clone(result))
	pending[player] = nil
	return { Ok = true, Stone = purchased, Message = "Stone purchased. Equip it from your inventory." }
end

function RollingService.Skip(player)
	if not pending[player] then
		return { Ok = false, Message = "There is no revealed stone to skip." }
	end
	pending[player] = nil
	return { Ok = true, Message = "Stone skipped." }
end

function RollingService.Clear(player)
	pending[player] = nil
	lastRollAt[player] = nil
end

return RollingService
