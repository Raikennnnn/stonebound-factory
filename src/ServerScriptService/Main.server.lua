local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Services = script.Parent.Services
local Config = require(ReplicatedStorage.Shared.Config)
local PlayerDataService = require(Services.PlayerDataService)
local RollingService = require(Services.RollingService)
local MachineService = require(Services.MachineService)
local ProgressionService = require(Services.ProgressionService)
local LotService = require(Services.LotService)
local MaterialService = require(Services.MaterialService)
local SaveService = require(Services.SaveService)
local QuestService = require(Services.QuestService)
local ShardService = require(Services.ShardService)
local AdminService = require(Services.AdminService)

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
local UpgradePart = remoteFunction("UpgradePart")
local Refit = remoteFunction("Refit")
local ClaimQuest = remoteFunction("ClaimQuest")
local SkipOrder = remoteFunction("SkipOrder")
local ClaimNightShift = remoteFunction("ClaimNightShift")
local Crush = remoteFunction("Crush")
local ImproveTrait = remoteFunction("ImproveTrait")
local UpgradeLuck = remoteFunction("UpgradeLuck")
local UnlockPlatform = remoteFunction("UnlockPlatform")
local GetState = remoteFunction("GetState")
local StateUpdated = remoteEvent("StateUpdated")
local InspectMachine = remoteEvent("InspectMachine")
local SaveSettings = remoteEvent("SaveSettings")
local AdminMessage = remoteEvent("AdminMessage")
remoteEvent("RollResult")

-- The ore models are copied to clients, so the UI can show them.
local serverModels = ServerStorage:FindFirstChild("Models")
local stoneModels = serverModels and serverModels:FindFirstChild("Stones")
if stoneModels then
	for _, stone in ipairs(Config.Stones) do
		if not stoneModels:FindFirstChild(stone.Name, true) then
			warn("There is no model for", stone.Name)
		end
	end
	local copy = stoneModels:Clone()
	copy.Name = "StoneModels"
	copy.Parent = ReplicatedStorage
end

local function broadcast(player)
	if player and player.Parent then
		StateUpdated:FireClient(
			player,
			PlayerDataService.Snapshot(player),
			ProgressionService.GetPlatformStates(player)
		)
	end
end

-- For the running factory: at most three small updates a second.
local waiting = {}
local function broadcastSoon(player)
	if waiting[player] then
		return
	end
	waiting[player] = true
	task.delay(0.33, function()
		waiting[player] = nil
		if player.Parent and PlayerDataService.Get(player) then
			StateUpdated:FireClient(player, PlayerDataService.SmallSnapshot(player))
		end
	end)
end

RollingService.Init(PlayerDataService)
ProgressionService.Init(PlayerDataService)
QuestService.Init(PlayerDataService)
ShardService.Init(PlayerDataService, RollingService)
LotService.Init()
MachineService.Init(PlayerDataService, broadcast, LotService)
MaterialService.Init(PlayerDataService, broadcastSoon, function(player, machine, pad)
	InspectMachine:FireClient(player, machine, pad)
end)
MaterialService.Start()
local function exportProgress(player)
	local data = PlayerDataService.Export(player)
	if data then
		data.Materials = MaterialService.Export(player)
	end
	return data
end

SaveService.Init({
	Export = function(player)
		local data = exportProgress(player)
		if data then
			data.AdminBackup = AdminService.GetBackup(player)
		end
		return data
	end,
})
SaveService.Start()
AdminService.Init({
	PlayerDataService = PlayerDataService, RollingService = RollingService, MaterialService = MaterialService,
	ProgressionService = ProgressionService, QuestService = QuestService, LotService = LotService,
}, {
	Broadcast = broadcast,
	Export = exportProgress,
	Tell = function(player, response)
		AdminMessage:FireClient(player, response)
	end,
})
AdminService.Start()

local function moveCharacterToLot(player, character)
	local lot = LotService.Get(player)
	local spawn = lot and lot.Model and lot.Model:FindFirstChild("FactorySpawn")
	if spawn and character and character.Parent then
		character:PivotTo(spawn.CFrame * CFrame.new(0, 4, 0))
	end
end

local loading = {}

local function setupPlayer(player)
	if loading[player] or PlayerDataService.Get(player) then return end
	loading[player] = true
	local result, saved = SaveService.Load(player)
	loading[player] = nil
	if not player.Parent then
		SaveService.Save(player, true) -- they left while loading: only gives the save free
		return
	end
	if result == "Failed" then
		if not RunService:IsStudio() then
			-- Playing on would look like lost progress, and could cause it.
			player:Kick("Your factory could not be loaded right now. Nothing was lost. Please join again in a minute.")
			return
		end
		warn("Progress is not saved in this Studio session: " .. tostring(saved))
	end
	player:SetAttribute("ProgressSaved", result ~= "Failed")

	PlayerDataService.Initialize(player)
	if result == "Loaded" then
		PlayerDataService.Import(player, saved)
		AdminService.SetBackup(player, saved.AdminBackup)
	end
	local assigned, lotIndexOrMessage = LotService.Assign(player)
	if not assigned then
		SaveService.Save(player, true)
		PlayerDataService.Remove(player)
		player:Kick(lotIndexOrMessage)
		return
	end
	PlayerDataService.SetLotIndex(player, lotIndexOrMessage)
	local lot = LotService.Get(player)
	lot.Model:SetAttribute("PlatformCount", PlayerDataService.Get(player).PlatformCount)
	player.RespawnLocation = lot.Model:FindFirstChild("FactorySpawn")
	MaterialService.Register(player, lot.Model, lot.Index or lotIndexOrMessage, result == "Loaded" and saved.Materials or nil)

	QuestService.Refresh(player)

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
	-- Reads the progress at once and writes it in the background.
	task.spawn(SaveService.Save, player, true)
	RollingService.Clear(player)
	MaterialService.Clear(player)
	AdminService.Clear(player)
	LotService.Release(player)
	PlayerDataService.Remove(player)
end)

SaveSettings.OnServerEvent:Connect(function(player, settings)
	PlayerDataService.SetSettings(player, settings)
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

-- Runs an action, then sends the player their new state.
local function answer(remote, action)
	remote.OnServerInvoke = function(player, ...)
		if not PlayerDataService.Get(player) then
			return { Ok = false, Message = "Your factory is still loading." }
		end
		local response = action(player, ...)
		MaterialService.PublishParts(player)
		broadcast(player)
		return response
	end
end

answer(UpgradePart, ProgressionService.UpgradePart)
answer(ClaimQuest, QuestService.Claim)
answer(SkipOrder, QuestService.SkipOrder)
answer(ImproveTrait, ShardService.Improve)
answer(Crush, function(player, what)
	if what == "Duplicates" then
		return ShardService.CrushDuplicates(player)
	end
	return ShardService.Crush(player, what)
end)
answer(Refit, function(player)
	local response = ProgressionService.Refit(player)
	if response.Ok then
		RollingService.SkipAll(player)
		LotService.Get(player).Model:SetAttribute("PlatformCount", 1)
	end
	return response
end)
answer(ClaimNightShift, function(player)
	local profile = PlayerDataService.Get(player)
	local shift = profile.NightShift
	if not shift then
		return { Ok = false, Message = "Nothing is waiting." }
	end
	profile.NightShift = nil
	PlayerDataService.AddCredits(player, shift.Credits)
	return { Ok = true, Message = string.format("+%d Credits from the night shift.", shift.Credits) }
end)

-- New day, or a new customer.
task.spawn(function()
	while true do
		task.wait(5)
		for player in pairs(PlayerDataService.Profiles()) do
			if QuestService.Refresh(player) then
				broadcast(player)
			end
		end
	end
end)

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
		Platforms = ProgressionService.GetPlatformStates(player),
	}
end