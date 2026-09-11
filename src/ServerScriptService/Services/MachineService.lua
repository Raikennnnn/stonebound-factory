local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local MachineService = {}
local PlayerDataService
local broadcast
local LotService

function MachineService.Init(dataService, broadcastFunction, lotService)
	PlayerDataService = dataService
	broadcast = broadcastFunction
	LotService = lotService
	 task.spawn(function()
		while true do
			task.wait(1)
			for player, profile in pairs(PlayerDataService.Profiles()) do
				if player.Parent and profile and LotService.HasLot(player) then
					MachineService.Tick(player)
				end
			end
		end
	end)
end

function MachineService.Tick(player)
	local profile = PlayerDataService.Get(player)
	if not profile then
		return
	end
	local extractor = Config.Machines.Extractor
	local refinery = Config.Machines.Refinery
	local totals = PlayerDataService.GetTraitTotals(player)
	local multiplier = 1 + (profile.FactoryLevel - 1) * Config.FactoryUpgrade.ProductionMultiplier
	local yieldMultiplier = 1 + totals.Yield / 100
	local producedOre = math.floor(extractor.OrePerTick * yieldMultiplier * multiplier)
	PlayerDataService.AddOre(player, producedOre)
	if not profile._machineClock then
		profile._machineClock = 0
	end
	profile._machineClock += 1
	if profile._machineClock % refinery.TickSeconds == 0 then
		local oreToProcess = math.min(profile.Ore, refinery.OrePerTick)
		if PlayerDataService.TrySpendOre(player, oreToProcess) then
			local profitMultiplier = 1 + totals.Profit / 100
			PlayerDataService.AddCredits(player, math.floor(refinery.CreditsPerTick * profitMultiplier * multiplier))
		end
	end
	if broadcast then
		broadcast(player)
	end
end

return MachineService
