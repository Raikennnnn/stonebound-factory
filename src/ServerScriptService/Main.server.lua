local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Services = script.Parent.Services
local PlayerDataService = require(Services.PlayerDataService)
local RollingService = require(Services.RollingService)
local MachineService = require(Services.MachineService)
local ProgressionService = require(Services.ProgressionService)
local LotService = require(Services.LotService)
local MaterialService = require(Services.MaterialService)
local StoneModelBuilder = require(Services.StoneModelBuilder)

local remotes = ReplicatedStorage:FindFirstChild("StoneboundRemotes") or Instance.new("Folder")
remotes.Name = "StoneboundRemotes"
remotes.Parent = ReplicatedStorage

local function remoteFunction(name)
	local old = remotes:FindFirstChild(name)
	if old and not old:IsA("RemoteFunction") then old:Destroy() old = nil end
	local remote = old or Instance.new("RemoteFunction")
	remote.Name = name
	remote.Parent = remotes
	return remote
end

local function remoteEvent(name)
	local old = remotes:FindFirstChild(name)
	if old and not old:IsA("RemoteEvent") then old:Destroy() old = nil end
	local remote = old or Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = remotes
	return remote
end

local Purchase = remoteFunction("Purchase")
local Skip = remoteFunction("Skip")
local Equip = remoteFunction("Equip")
local Upgrade = remoteFunction("Upgrade")
local UpgradeLuck = remoteFunction("UpgradeLuck")
local UnlockPlatform = remoteFunction("UnlockPlatform")
local GetState = remoteFunction("GetState")
local StateUpdated = remoteEvent("StateUpdated")
local InspectMachine = remoteEvent("InspectMachine")
remoteEvent("RollResult")

-- Build models for stones without one, then copy them all to clients so the
-- UI can show them.
local serverModels = ServerStorage:FindFirstChild("Models")
local stoneModels = serverModels and serverModels:FindFirstChild("Stones")
if stoneModels then
	StoneModelBuilder.FillMissing(stoneModels)
	local copy = stoneModels:Clone()
	copy.Name = "StoneModels"
	copy.Parent = ReplicatedStorage
end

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
MaterialService.Init(PlayerDataService, broadcast, function(player, machine, pad)
	InspectMachine:FireClient(player, machine, pad)
end)
MaterialService.Start()

local function moveCharacterToLot(player, character)
	local lot = LotService.Get(player)
	local spawn = lot and lot.Model and lot.Model:FindFirstChild("FactorySpawn")
	if spawn and character and character.Parent then
		character:PivotTo(spawn.CFrame * CFrame.new(0, 4, 0))
	end
end

local function setupPlayer(player)
	if PlayerDataService.Get(player) then return end
	PlayerDataService.Initialize(player)
	local assigned, lotIndexOrMessage = LotService.Assign(player)
	if not assigned then
		PlayerDataService.Remove(player)
		player:Kick(lotIndexOrMessage)
		return
	end
	PlayerDataService.SetLotIndex(player, lotIndexOrMessage)
	local lot = LotService.Get(player)
	lot.Model:SetAttribute("PlatformCount", 1)
	MaterialService.Register(player, lot.Model, lot.Index or lotIndexOrMessage)

	player.CharacterAdded:Connect(function(character)
		task.wait(0.25)
		moveCharacterToLot(player, character)
		broadcast(player)
	end)
	if player.Character then
		task.defer(moveCharacterToLot, player, player.Character)
	end
	broadcast(player)
end

Players.PlayerAdded:Connect(setupPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	task.defer(setupPlayer, player)
end

Players.PlayerRemoving:Connect(function(player)
	RollingService.Clear(player)
	MaterialService.Clear(player)
	LotService.Release(player)
	PlayerDataService.Remove(player)
end)

Purchase.OnServerInvoke = function(player, platformNumber)
	local response = RollingService.Purchase(player, platformNumber)
	broadcast(player)
	return response
end

Skip.OnServerInvoke = function(player, platformNumber)
	local response
	if platformNumber == "All" then
		response = RollingService.SkipAll(player)
	else
		response = RollingService.Skip(player, platformNumber)
	end
	broadcast(player)
	return response
end

Equip.OnServerInvoke = function(player, uid, slot, assignment)
	local ok, message = PlayerDataService.EquipStone(player, uid, slot, assignment)
	if ok then
		MaterialService.OnEquipmentChanged(player)
	end
	broadcast(player)
	return { Ok = ok, Message = message or "Equipment updated." }
end

Upgrade.OnServerInvoke = function(player)
	local response = ProgressionService.UpgradeFactory(player)
	broadcast(player)
	return response
end

UpgradeLuck.OnServerInvoke = function(player)
	local response = ProgressionService.UpgradeLuck(player)
	broadcast(player)
	return response
end

UnlockPlatform.OnServerInvoke = function(player, platformId)
	local response = ProgressionService.UnlockPlatform(player, platformId)
	local lot = LotService.Get(player)
	local profile = PlayerDataService.Get(player)
	if response.Ok and lot and lot.Model and profile then
		lot.Model:SetAttribute("PlatformCount", profile.PlatformCount)
	end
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