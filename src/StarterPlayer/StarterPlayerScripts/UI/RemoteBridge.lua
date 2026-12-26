local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StateStore = require(script.Parent:WaitForChild("StateStore"))

local RemoteBridge = {}
RemoteBridge.OnError = Instance.new("BindableEvent").Event

local errorEvent
local remotes

local function safeInvoke(remote, ...)
	local args = table.pack(...)
	local ok, result = pcall(function()
		return remote:InvokeServer(table.unpack(args, 1, args.n))
	end)
	if not ok then
		errorEvent:Fire("Lost connection to the server. Please try again.")
		return { Ok = false, Message = "Lost connection to the server. Please try again." }
	end
	return result
end

local function applyState(response)
	if response and response.Snapshot then
		StateStore.SetSnapshot(response.Snapshot)
	end
	if response and response.UpgradeCost then
		StateStore.SetUpgradeCost(response.UpgradeCost)
	end
	if response and response.Platforms then
		StateStore.SetPlatforms(response.Platforms)
	end
end

function RemoteBridge.Init()
	errorEvent = Instance.new("BindableEvent")
	RemoteBridge.OnError = errorEvent.Event

	remotes = ReplicatedStorage:WaitForChild("StoneboundRemotes")

	RemoteBridge.Purchase = remotes:WaitForChild("Purchase")
	RemoteBridge.Skip = remotes:WaitForChild("Skip")
	RemoteBridge.Equip = remotes:WaitForChild("Equip")
	RemoteBridge.Upgrade = remotes:WaitForChild("Upgrade")
	RemoteBridge.UpgradeLuck = remotes:WaitForChild("UpgradeLuck")
	RemoteBridge.UnlockPlatform = remotes:WaitForChild("UnlockPlatform")
	RemoteBridge.GetState = remotes:WaitForChild("GetState")
	RemoteBridge.StateUpdated = remotes:WaitForChild("StateUpdated")
	RemoteBridge.RollResult = remotes:WaitForChild("RollResult")
	RemoteBridge.InspectMachine = remotes:WaitForChild("InspectMachine")

	RemoteBridge.StateUpdated.OnClientEvent:Connect(function(snapshot, cost, platforms)
		StateStore.SetSnapshot(snapshot)
		StateStore.SetUpgradeCost(cost)
		StateStore.SetPlatforms(platforms)
	end)
end

function RemoteBridge.RefreshState()
	local response = safeInvoke(RemoteBridge.GetState)
	applyState(response)
	return response
end

-- No roll request exists by design: rolling is triggered only by the
-- server-side ProximityPrompt on the physical lever.

function RemoteBridge.RequestPurchase()
	local response = safeInvoke(RemoteBridge.Purchase)
	if response and response.Ok then
		StateStore.SetPendingRoll(nil)
	end
	RemoteBridge.RefreshState()
	return response
end

function RemoteBridge.RequestSkip()
	local response = safeInvoke(RemoteBridge.Skip)
	StateStore.SetPendingRoll(nil)
	return response
end

-- assignment is optional; without it the server picks the stone's own machine.
function RemoteBridge.RequestEquip(uid, slot, assignment)
	local response = safeInvoke(RemoteBridge.Equip, uid, slot, assignment)
	RemoteBridge.RefreshState()
	return response
end

function RemoteBridge.RequestUnequip(slot)
	return RemoteBridge.RequestEquip(nil, slot)
end

function RemoteBridge.RequestUpgrade()
	local response = safeInvoke(RemoteBridge.Upgrade)
	RemoteBridge.RefreshState()
	return response
end

function RemoteBridge.RequestUpgradeLuck()
	local response = safeInvoke(RemoteBridge.UpgradeLuck)
	RemoteBridge.RefreshState()
	return response
end

function RemoteBridge.RequestUnlockPlatform(platformId)
	local response = safeInvoke(RemoteBridge.UnlockPlatform, platformId)
	RemoteBridge.RefreshState()
	return response
end

return RemoteBridge
