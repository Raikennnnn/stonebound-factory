local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local RollingService = {}
local PlayerDataService
local pending = {}
local lastRollAt = {}
local forced = {} -- [player] = results for the next pull, see AdminService
local rng = Random.new()

function RollingService.Init(dataService)
	PlayerDataService = dataService
end

-- Returns the chosen entry and the exact chance it had.
local function weightedChoice(entries, getWeight)
	local total = 0
	for index, entry in ipairs(entries) do
		local weight = math.max(0, getWeight(entry, index) or 0)
		total += weight
	end
	if total <= 0 then
		return entries[1], 1
	end
	local roll = rng:NextNumber(0, total)
	local cursor = 0
	for index, entry in ipairs(entries) do
		local weight = math.max(0, getWeight(entry, index) or 0)
		cursor += weight
		if weight > 0 and roll <= cursor then
			return entry, weight / total
		end
	end
	return entries[#entries], math.max(0, getWeight(entries[#entries], #entries) or 0) / total
end

local function luckRatio(luck)
	return (1 + math.max(0, luck) / 100) / (1 + Config.StartingLuck / 100)
end

local function chooseStone(luck, platform)
	local maxTier = Config.GetRarity(platform.MaxRarity or "Aetherbound").Tier
	local choices = {}
	for _, stone in ipairs(Config.Stones) do
		if Config.GetRarity(stone.Rarity).Tier <= maxTier then
			table.insert(choices, stone)
		end
	end
	local ratio = luckRatio(luck)
	return weightedChoice(choices, function(stone)
		local tier = Config.GetRarity(stone.Rarity).Tier
		return stone.Chance * (ratio ^ math.max(0, tier - 1))
	end)
end

local function chooseMutation(luck)
	local ratio = luckRatio(luck)
	return weightedChoice(Config.Mutations, function(mutation, index)
		return mutation.Weight * (ratio ^ math.max(0, index - 1))
	end)
end

local function chooseTraitClass(luck)
	local ratio = luckRatio(luck)
	return weightedChoice(Config.TraitClasses, function(class, index)
		return class.Weight * (ratio ^ math.max(0, index - 1))
	end)
end

local function happens(rule, luck)
	return rng:NextNumber() < math.min(rule.Max, rule.Chance * luckRatio(luck) ^ rule.Power)
end

local function chooseTraitCount(luck)
	local rules = Config.TraitRolls
	if not happens(rules.Any, luck) then
		return 0
	elseif not happens(rules.Second, luck) then
		return 1
	elseif not happens(rules.Third, luck) then
		return 2
	end
	return 3
end

local function makeSpecial(special)
	return {
		Name = special.Id,
		DisplayName = special.Name,
		Value = 1,
		Text = special.Text,
		Class = special.Class,
		PriceFactor = Config.SpecialClasses[special.Class].PriceFactor,
		Assignment = "Global",
		IsUnique = true,
	}
end

-- A special trait and the exact chance of getting it, or nil.
local function rollSpecialTrait(luck)
	local rule = Config.TraitRolls.Special
	local ratio = luckRatio(luck)
	local chance = math.min(rule.Max, rule.Chance * ratio ^ rule.Power)
	if rng:NextNumber() >= chance then
		return nil
	end
	local special, share = weightedChoice(Config.SpecialTraits, function(entry)
		return Config.SpecialClasses[entry.Class].Weight * (entry.Class == "Godlike" and ratio ^ 2 or 1)
	end)
	return makeSpecial(special), chance * share
end

local function formatTraitValue(traitId, value)
	if traitId == "Luck" then
		return string.format("%.2fx Luck", value)
	end
	return string.format("+%g%s", value, Config.Traits[traitId].Suffix)
end

local function makeTrait(traitId, class, mutation)
	local definition = Config.Traits[traitId]
	local classIndex = table.find(Config.TraitClasses, class) or 1
	local baseValue = definition.Values[classIndex]
	local effectFactor = mutation.EffectFactor or 1
	local value
	if traitId == "Luck" then
		value = 1 + (baseValue - 1) * effectFactor
		value = math.floor(value * 100 + 0.5) / 100
	else
		value = math.floor(baseValue * effectFactor * 10 + 0.5) / 10
	end
	return {
		Name = traitId,
		DisplayName = definition.Name,
		Value = value,
		Text = string.format("%s • %s", class.Name, formatTraitValue(traitId, value)),
		Class = class.Name,
		PriceFactor = class.PriceFactor,
		Assignment = definition.Assignment,
		IsUnique = false,
	}
end

-- A trait of a chosen class, with the strength this mutation gives it.
function RollingService.BuildTrait(traitId, classIndex, mutationName)
	return makeTrait(traitId, Config.TraitClasses[classIndex], Config.GetMutation(mutationName))
end

local function preferredAssignment(traits)
	for _, trait in ipairs(traits) do
		if trait.Assignment == "Refinery" then
			return "Refinery"
		elseif trait.Assignment == "Extractor" then
			return "Extractor"
		end
	end
	return "Global"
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

local function calculatePrice(basePrice, mutation, traits)
	local enhancement = 1 + ((mutation.PriceFactor or 1) - 1)
	local hasUnique = false
	for _, trait in ipairs(traits) do
		enhancement += (trait.PriceFactor or 1) - 1
		hasUnique = hasUnique or trait.IsUnique == true
	end
	local raw = basePrice * enhancement
	if mutation.Name ~= "None" and #traits > 0 then
		raw *= 1.10
	end
	if #traits >= 3 then
		raw *= 1.35
	elseif #traits == 2 then
		raw *= 1.15
	end
	if hasUnique then
		raw *= 1.25
	end
	return roundClean(raw)
end

local function tutorialResult(platformNumber)
	local mutation = Config.Mutations[1]
	local class = Config.TraitClasses[1]
	local trait = {
		Name = "MutationChance",
		DisplayName = "Gold Mutation Chance",
		Value = 5,
		Text = "Basic • +5% Gold Chance",
		Class = "Basic",
		PriceFactor = 1.5,
		Assignment = "Extractor",
		IsUnique = false,
	}
	return {
		Id = "CobbleStone",
		Name = "Cobble Stone",
		DisplayName = "Cobble Stone",
		Rarity = "Common",
		Mutation = "None",
		MutationEffectFactor = mutation.EffectFactor,
		Traits = { trait },
		BasePrice = 150,
		Price = 250,
		PreferredAssignment = "Extractor",
		PlatformNumber = platformNumber,
		IsTutorial = true,
	}
end

-- odds: "1 in N" for this stone, mutation and special trait, at the luck it was
-- rolled with. Normal traits are not counted.
local function makeResult(base, mutation, traits, odds)
	local displayName = mutation.Name == "None" and base.Name or string.format("%s %s", mutation.Name, base.Name)
	return {
		Id = base.Id,
		Name = base.Name,
		DisplayName = displayName,
		Rarity = base.Rarity,
		Mutation = mutation.Name,
		MutationEffectFactor = mutation.EffectFactor,
		Traits = traits,
		BasePrice = base.BasePrice,
		Price = calculatePrice(base.BasePrice, mutation, traits),
		PreferredAssignment = preferredAssignment(traits),
		Odds = odds,
		IsTutorial = false,
	}
end

-- A chosen stone, for tests. traitIds: up to three, normal ones at their best.
function RollingService.Build(stoneId, mutationName, traitIds)
	local base, mutation = Config.GetStone(stoneId), Config.GetMutation(mutationName)
	local traits = {}
	for index = 1, math.min(3, #traitIds) do
		local special = Config.GetSpecialTrait(traitIds[index])
		table.insert(traits, special and makeSpecial(special) or makeTrait(traitIds[index], Config.TraitClasses[#Config.TraitClasses], mutation))
	end
	return makeResult(base, mutation, traits, 1e4 / (base.Chance * mutation.Weight))
end

-- The next pull shows these results, one on each platform.
function RollingService.ForceNext(player, results)
	forced[player] = results
end

local function randomResult(player, platformNumber)
	local luck = PlayerDataService.GetPlayerLuck(player)
	local platform = Config.GetPlatform(platformNumber) or Config.Platforms[1]
	local base, stoneChance = chooseStone(luck, platform)
	local mutation, mutationChance = chooseMutation(luck)
	local traits = {}
	local special, specialChance = rollSpecialTrait(luck)
	if special then
		table.insert(traits, special)
	end
	local available = table.clone(Config.TraitOrder)
	-- Three trait rows fit everywhere, so a special trait takes one of them.
	for _ = 1, math.min(chooseTraitCount(luck), 3 - #traits) do
		local pickIndex = rng:NextInteger(1, #available)
		local traitId = table.remove(available, pickIndex)
		local class = chooseTraitClass(luck)
		table.insert(traits, makeTrait(traitId, class, mutation))
	end
	local result = makeResult(base, mutation, traits, 1 / math.max(stoneChance * mutationChance * (specialChance or 1), 1e-15))
	result.PlatformNumber = platformNumber
	return result
end

function RollingService.RollAll(player)
	local profile = PlayerDataService.Get(player)
	if not profile then
		return { Ok = false, Message = "Player data is not ready." }
	end
	local now = os.clock()
	local remaining = Config.RollCooldown - (now - (lastRollAt[player] or -math.huge))
	if remaining > 0 then
		return { Ok = false, Message = string.format("Lever recharging: %.1fs", remaining) }
	end
	lastRollAt[player] = now
	pending[player] = {}

	local chosen = forced[player] or {}
	forced[player] = nil
	local results = {}
	local platformCount = math.clamp(profile.PlatformCount or 1, 1, Config.MaxRollPlatforms)
	for platformNumber = 1, platformCount do
		local result
		if chosen[platformNumber] then
			result = chosen[platformNumber]
			result.PlatformNumber = platformNumber
		elseif platformNumber == 1 and not profile.StarterStonePurchased then
			result = tutorialResult(platformNumber)
		else
			result = randomResult(player, platformNumber)
		end
		-- True once per stone, so the client can animate a first roll.
		result.IsNew = not profile.RolledStones[result.Id]
		profile.RolledStones[result.Id] = true
		pending[player][platformNumber] = result
		table.insert(results, result)
	end
	if not profile.StarterStonePurchased then
		PlayerDataService.SetTutorialStage(player, 3)
	end
	PlayerDataService.Event(player, "Roll", 1)
	return {
		Ok = true,
		Result = results[1],
		Results = results,
		Message = string.format("%d stone%s surfaced.", #results, #results == 1 and "" or "s"),
	}
end

function RollingService.Roll(player)
	return RollingService.RollAll(player)
end

local function firstPendingIndex(player)
	for index = 1, Config.MaxRollPlatforms do
		if pending[player] and pending[player][index] then
			return index
		end
	end
	return nil
end

function RollingService.Purchase(player, platformNumber)
	platformNumber = math.floor(tonumber(platformNumber) or (firstPendingIndex(player) or 0))
	local result = pending[player] and pending[player][platformNumber]
	if not result then
		return { Ok = false, Message = "That platform has no pending stone." }
	end
	if not PlayerDataService.TrySpendCredits(player, result.Price) then
		return { Ok = false, Message = string.format("Need %s Credits.", tostring(result.Price)) }
	end
	local purchased = table.clone(result)
	purchased.Traits = {}
	for _, trait in ipairs(result.Traits or {}) do
		table.insert(purchased.Traits, table.clone(trait))
	end
	purchased.IsTutorial = nil
	purchased.IsNew = nil
	purchased.PlatformNumber = nil
	purchased = PlayerDataService.AddStone(player, purchased)
	pending[player][platformNumber] = nil
	if result.IsTutorial then
		PlayerDataService.MarkStarterPurchased(player)
	end
	PlayerDataService.Event(player, "Buy", 1, purchased)
	return {
		Ok = true,
		Stone = purchased,
		PlatformNumber = platformNumber,
		Message = string.format("%s purchased. Open INVENTORY to equip it.", purchased.DisplayName or purchased.Name),
	}
end

function RollingService.Skip(player, platformNumber)
	local index = math.floor(tonumber(platformNumber) or (firstPendingIndex(player) or 0))
	if not pending[player] or not pending[player][index] then
		return { Ok = false, Message = "There is no revealed stone to skip." }
	end
	pending[player][index] = nil
	return { Ok = true, Message = "Stone skipped.", PlatformNumber = index }
end

function RollingService.SkipAll(player)
	local hadPending = pending[player] ~= nil
	pending[player] = {}
	return { Ok = hadPending, Message = hadPending and "Previous results expired." or "No pending results." }
end

function RollingService.GetPending(player)
	return pending[player]
end

function RollingService.Clear(player)
	pending[player] = nil
	lastRollAt[player] = nil
	forced[player] = nil
end

return RollingService