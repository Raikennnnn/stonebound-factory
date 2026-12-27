local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local WorldBuilder = require(script.Parent.WorldBuilder)
local SellBooth = require(script.Parent.SellBooth)

local LotService = {}
local occupied = {}
local lotFolder

function LotService.Init()
	lotFolder = workspace:FindFirstChild("StoneboundLots")
	if not lotFolder then
		lotFolder = Instance.new("Folder")
		lotFolder.Name = "StoneboundLots"
		lotFolder.Parent = workspace
	end
end

local function isIndexOccupied(index)
	for _, lot in pairs(occupied) do
		if lot.Index == index then
			return true
		end
	end
	return false
end

function LotService.Assign(player)
	if occupied[player] then
		return true, occupied[player].Index
	end
	for index = 1, Config.MaxLots do
		if not isIndexOccupied(index) then
			local model = WorldBuilder.CreateLot(index, player)
			model.Parent = lotFolder
			occupied[player] = { Index = index, Model = model }
			task.spawn(SellBooth.Hire, model, player)
			return true, index
		end
	end
	return false, "No factory lots are available in this test server."
end

function LotService.Release(player)
	local lot = occupied[player]
	if lot then
		if lot.Model then
			lot.Model:Destroy()
		end
		occupied[player] = nil
	end
end

function LotService.HasLot(player)
	return occupied[player] ~= nil
end

function LotService.Get(player)
	return occupied[player]
end

return LotService
