-- Holds the latest state received from the server and lets any screen
-- subscribe to changes. Nothing here generates or approves anything --
-- it only mirrors what StateUpdated / RollResult / GetState already sent.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local StateStore = {}

StateStore.Snapshot = {
	Credits = 0,
	Ore = 0,
	Shards = 0,
	Parts = {},
	Refits = 0,
	Quests = {},
	LotIndex = nil,
	UnlockedPlatforms = {},
	Inventory = {},
	DiscoveredStones = {},
	Equipped = {},
}
StateStore.Platforms = {}
StateStore.PendingRoll = nil
StateStore.Ready = false

-- Client-only, session-scoped memory of which stone Ids have been seen.
-- There is no server-side discovery tracking yet.
StateStore.Discovered = {}

local changedEvent = Instance.new("BindableEvent")
StateStore.Changed = changedEvent.Event

function StateStore.SetSnapshot(snapshot)
	if not snapshot then
		return
	end
	if snapshot.Small then
		-- Only what changed; the rest stays as it is.
		if StateStore.Ready then
			for key, value in pairs(snapshot) do
				StateStore.Snapshot[key] = value
			end
			changedEvent:Fire("Small")
		end
		return
	end
	StateStore.Snapshot = snapshot
	StateStore.Ready = true
	StateStore.Discovered = {}
	for stoneId, discovered in pairs(snapshot.DiscoveredStones or {}) do
		if discovered then
			StateStore.Discovered[stoneId] = true
		end
	end
	for _, stone in ipairs(snapshot.Inventory or {}) do
		if stone.Id then
			StateStore.Discovered[stone.Id] = true
		end
	end
	changedEvent:Fire("Snapshot")
end

function StateStore.SetPlatforms(platforms)
	if platforms then
		StateStore.Platforms = platforms
		changedEvent:Fire("Platforms")
	end
end

function StateStore.SetPendingRoll(result)
	StateStore.PendingRoll = result
	changedEvent:Fire("PendingRoll")
end

function StateStore.GetEquippedStones()
	local list = {}
	local equipped = StateStore.Snapshot.Equipped or {}
	local inventory = StateStore.Snapshot.Inventory or {}
	for slot = 1, Config.MaxEquipmentSlots do
		local uid = equipped[slot]
		local found
		if uid then
			for _, stone in ipairs(inventory) do
				if stone.Uid == uid then
					found = stone
					break
				end
			end
		end
		table.insert(list, found)
	end
	return list
end

function StateStore.FindStone(uid)
	for _, stone in ipairs(StateStore.Snapshot.Inventory or {}) do
		if stone.Uid == uid then
			return stone
		end
	end
	return nil
end

-- The machine a stone is in, or nil.
function StateStore.GetMachineOf(uid)
	for slot = 1, Config.MaxEquipmentSlots do
		if (StateStore.Snapshot.Equipped or {})[slot] == uid then
			return Config.GetSlotMachine(slot), slot
		end
	end
	return nil
end

-- Trait totals from the equipped stones for one machine, for display only.
function StateStore.GetMachineTotals(machine)
	local totals = Config.NewTraitTotals()
	for slot = 1, Config.MaxEquipmentSlots do
		local uid = (StateStore.Snapshot.Equipped or {})[slot]
		local stone = uid and StateStore.FindStone(uid)
		if stone then
			Config.AddStoneTraits(totals, stone, machine)
		end
	end
	return totals
end

-- Mirrors PlayerDataService.GetTraitTotals for display purposes only.
function StateStore.GetTraitTotals()
	local totals = { Profit = 0, Luck = 0, Yield = 0 }
	for _, stone in ipairs(StateStore.GetEquippedStones()) do
		if stone then
			for _, trait in ipairs(stone.Traits or {}) do
				if totals[trait.Name] ~= nil then
					totals[trait.Name] += trait.Value
				end
			end
		end
	end
	return totals
end

return StateStore
