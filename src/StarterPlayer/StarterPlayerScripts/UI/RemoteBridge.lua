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
	for _, name in ipairs({ "UpgradePart", "Refit", "ClaimQuest", "SkipOrder", "ClaimNightShift", "Crush", "ImproveTrait" }) do
		RemoteBridge[name] = remotes:WaitForChild(name)
	end
	RemoteBridge.UpgradeLuck = remotes:WaitForChild("UpgradeLuck")
	RemoteBridge.UnlockPlatform = remotes:WaitForChild("UnlockPlatform")
	RemoteBridge.GetState = remotes:WaitForChild("GetState")
	RemoteBridge.StateUpdated = remotes:WaitForChild("StateUpdated")
	RemoteBridge.RollResult = remotes:WaitForChild("RollResult")
	RemoteBridge.InspectMachine = remotes:WaitForChild("InspectMachine")
	RemoteBridge.AdminMessage = remotes:WaitForChild("AdminMessage")

	RemoteBridge.StateUpdated.OnClientEvent:Connect(function(snapshot, platforms)
		StateStore.SetSnapshot(snapshot)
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

-- The server sends the new state by itself after each of these.
function RemoteBridge.RequestUpgradePart(partId)
	return safeInvoke(RemoteBridge.UpgradePart, partId)
end

function RemoteBridge.RequestRefit()
	return safeInvoke(RemoteBridge.Refit)
end

-- what: a task number, or "Order".
function RemoteBridge.RequestClaimQuest(what)
	return safeInvoke(RemoteBridge.ClaimQuest, what)
end

function RemoteBridge.RequestSkipOrder()
	return safeInvoke(RemoteBridge.SkipOrder)
end

function RemoteBridge.RequestClaimNightShift()
	return safeInvoke(RemoteBridge.ClaimNightShift)
end

-- what: a stone's Uid, or "Duplicates".
function RemoteBridge.RequestCrush(what)
	return safeInvoke(RemoteBridge.Crush, what)
end

-- index: a trait of the stone, or nil to add one.
function RemoteBridge.RequestImproveTrait(uid, index)
	return safeInvoke(RemoteBridge.ImproveTrait, uid, index)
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
