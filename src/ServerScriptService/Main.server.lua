local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Services = script.Parent.Services
local PlayerDataService = require(Services.PlayerDataService)
local RollingService = require(Services.RollingService)
local MachineService = require(Services.MachineService)
local ProgressionService = require(Services.ProgressionService)
local LotService = require(Services.LotService)

local remotes = ReplicatedStorage:FindFirstChild("StoneboundRemotes") or Instance.new("Folder")
remotes.Name = "StoneboundRemotes"
remotes.Parent = ReplicatedStorage

local staleRollRemote = remotes:FindFirstChild("Roll")
if staleRollRemote then
	staleRollRemote:Destroy()
end

local function remoteFunction(name)
	local remote = remotes:FindFirstChild(name) or Instance.new("RemoteFunction")
	remote.Name = name
	remote.Parent = remotes
	return remote
end

local function remoteEvent(name)
	local remote = remotes:FindFirstChild(name) or Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = remotes
	return remote
end

local Purchase = remoteFunction("Purchase")
local Skip = remoteFunction("Skip")
local Equip = remoteFunction("Equip")
local Upgrade = remoteFunction("Upgrade")
local UnlockPlatform = remoteFunction("UnlockPlatform")
local GetState = remoteFunction("GetState")
local StateUpdated = remoteEvent("StateUpdated")
local RollResult = remoteEvent("RollResult")

local function broadcast(player)
	if player and player.Parent then
		StateUpdated:FireClient(
			player,
			PlayerDataService.Snapshot(player),
			ProgressionService.GetUpgradeCost(player),
			ProgressionService.GetPlatformStates(player)
		)
	end
end

RollingService.Init(PlayerDataService)
ProgressionService.Init(PlayerDataService)
LotService.Init()
MachineService.Init(PlayerDataService, broadcast, LotService)

local function connectRollLever(player, lotModel)
	local lever = lotModel:FindFirstChild("RollLever", true)
	local prompt = lever and lever:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		return
	end
	prompt.Triggered:Connect(function(triggeringPlayer)
		if triggeringPlayer ~= player then
			return
		end
		RollResult:FireClient(player, RollingService.Roll(player))
	end)
end

Players.PlayerAdded:Connect(function(player)
	PlayerDataService.Initialize(player)
	local assigned, lotIndexOrMessage = LotService.Assign(player)
	if not assigned then
		PlayerDataService.Remove(player)
		player:Kick(lotIndexOrMessage)
		return
	end
	PlayerDataService.SetLotIndex(player, lotIndexOrMessage)
	local lot = LotService.Get(player)
	connectRollLever(player, lot.Model)
	player.CharacterAdded:Connect(function()
		task.wait(1)
		broadcast(player)
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	RollingService.Clear(player)
	LotService.Release(player)
	PlayerDataService.Remove(player)
end)

Purchase.OnServerInvoke = function(player)
		local response = RollingService.Purchase(player)
		broadcast(player)
		return response
end

Skip.OnServerInvoke = function(player)
		return RollingService.Skip(player)
end

Equip.OnServerInvoke = function(player, uid, slot)
		local ok, message = PlayerDataService.EquipStone(player, uid, slot)
		broadcast(player)
		return { Ok = ok, Message = message or "Stone equipped." }
end

Upgrade.OnServerInvoke = function(player)
		local response = ProgressionService.UpgradeFactory(player)
		broadcast(player)
		return response
end

UnlockPlatform.OnServerInvoke = function(player, platformId)
	local response = ProgressionService.UnlockPlatform(player, platformId)
	broadcast(player)
	return response
end

GetState.OnServerInvoke = function(player)
	return {
		Snapshot = PlayerDataService.Snapshot(player),
		UpgradeCost = ProgressionService.GetUpgradeCost(player),
		Platforms = ProgressionService.GetPlatformStates(player),
	}
end
