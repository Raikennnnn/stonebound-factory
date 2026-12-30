-- Crushing stones into Shards, and spending Shards on better traits.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local ShardService = {}
local PlayerDataService
local RollingService
local random = Random.new()

function ShardService.Init(dataService, rollingService)
	PlayerDataService = dataService
	RollingService = rollingService
end

local function isEquipped(profile, uid)
	for slot = 1, Config.MaxEquipmentSlots do
		if profile.Equipped[slot] == uid then
			return true
		end
	end
	return false
end

local function plural(count, word)
	return string.format("%d %s%s", count, word, count == 1 and "" or "s")
end

function ShardService.Crush(player, uid)
	local profile = PlayerDataService.Get(player)
	local stone = profile and type(uid) == "string" and PlayerDataService.FindStone(player, uid)
	if not stone then
		return { Ok = false, Message = "You do not own that stone." }
	end
	if isEquipped(profile, uid) then
		return { Ok = false, Message = "Take the stone out of its machine first." }
	end
	if #profile.Inventory <= 1 then
		return { Ok = false, Message = "This is your last stone. Keep it!" }
	end
	PlayerDataService.RemoveStone(player, uid)
	local shards = Config.GetShardYield(stone)
	profile.Shards += shards
	return { Ok = true, Shards = shards, Message = string.format("%s crushed into %s.", stone.DisplayName or stone.Name, plural(shards, "Shard")) }
end

-- Keeps the most valuable stone of each kind, everything in a slot, and every
-- stone with a special trait.
function ShardService.CrushDuplicates(player)
	local profile = PlayerDataService.Get(player)
	if not profile then
		return { Ok = false, Message = "Player data is not ready." }
	end
	local list = Config.GetDuplicates(profile.Inventory, profile.Equipped)
	if #list == 0 then
		return { Ok = false, Message = "You have no spare duplicates." }
	end
	local total = 0
	for _, stone in ipairs(list) do
		PlayerDataService.RemoveStone(player, stone.Uid)
		total += Config.GetShardYield(stone)
	end
	profile.Shards += total
	return { Ok = true, Shards = total, Message = string.format("%s crushed into %s.", plural(#list, "stone"), plural(total, "Shard")) }
end

-- index: a trait to improve, or nil to add a new one.
function ShardService.Improve(player, uid, index)
	local profile = PlayerDataService.Get(player)
	local stone = profile and type(uid) == "string" and PlayerDataService.FindStone(player, uid)
	if not stone then
		return { Ok = false, Message = "You do not own that stone." }
	end
	index = type(index) == "number" and index or nil
	stone.Traits = stone.Traits or {}
	local cost = Config.GetTraitCost(stone, index)
	if not cost then
		return { Ok = false, Message = "That trait cannot get better." }
	end
	if profile.Shards < cost then
		return { Ok = false, Message = string.format("Need %d Shards.", cost) }
	end
	profile.Shards -= cost
	local result
	if index then
		local trait = stone.Traits[index]
		result = RollingService.BuildTrait(trait.Name, Config.GetTraitClass(trait) + 1, stone.Mutation)
		stone.Traits[index] = result
	else
		local free = {}
		for _, name in ipairs(Config.TraitOrder) do
			local taken = false
			for _, trait in ipairs(stone.Traits) do
				taken = taken or trait.Name == name
			end
			if not taken then
				table.insert(free, name)
			end
		end
		result = RollingService.BuildTrait(free[random:NextInteger(1, #free)], 1, stone.Mutation)
		table.insert(stone.Traits, result)
	end
	stone.Price = Config.GetOrePrice(stone.Id, stone.Mutation, stone.Traits)
	return { Ok = true, Message = string.format("%s: %s", result.DisplayName, result.Text) }
end

return ShardService
