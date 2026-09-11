local WorldBuilder = {}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local function part(parent, name, size, position, color, material)
	local object = Instance.new("Part")
	object.Name = name
	object.Size = size
	object.Position = position
	object.Anchored = true
	object.Color = color
	object.Material = material or Enum.Material.SmoothPlastic
	object.TopSurface = Enum.SurfaceType.Smooth
	object.BottomSurface = Enum.SurfaceType.Smooth
	object.Parent = parent
	return object
end

local function label(parent, text, position)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Label"
	billboard.Size = UDim2.fromOffset(220, 50)
	billboard.StudsOffset = Vector3.new(0, 4, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = parent
	local textLabel = Instance.new("TextLabel")
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.BackgroundTransparency = 1
	textLabel.Text = text
	textLabel.TextColor3 = Color3.new(1, 1, 1)
	textLabel.TextStrokeTransparency = 0.25
	textLabel.TextScaled = true
	textLabel.Font = Enum.Font.GothamBold
	textLabel.Parent = billboard
	return billboard
end

function WorldBuilder.CreateLot(lotIndex, owner)
	local offsetX = (lotIndex - 1) * Config.LotSpacing
	local plot = Instance.new("Model")
	plot.Name = string.format("Lot_%02d", lotIndex)
	plot:SetAttribute("LotIndex", lotIndex)
	plot:SetAttribute("OwnerUserId", owner.UserId)
	plot:SetAttribute("OwnerName", owner.DisplayName)
	part(plot, "PlotBase", Vector3.new(90, 2, 70), Vector3.new(offsetX, -1, 0), Color3.fromRGB(65, 75, 82), Enum.Material.Slate)
	local pebble = part(plot, "PebblePlatform", Vector3.new(18, 1, 18), Vector3.new(offsetX - 28, 1, 0), Color3.fromRGB(70, 130, 145), Enum.Material.Glass)
	label(pebble, "PEBBLE PLATFORM\nRoll Stone", pebble.Position)
	local leverBase = part(plot, "RollLever", Vector3.new(4, 2, 4), Vector3.new(offsetX - 28, 2, 10), Color3.fromRGB(55, 55, 65), Enum.Material.Metal)
	local leverHandle = part(plot, "Handle", Vector3.new(1, 5, 1), Vector3.new(offsetX - 28, 5.5, 10), Color3.fromRGB(220, 65, 65), Enum.Material.Neon)
	leverHandle.CFrame = CFrame.new(leverHandle.Position) * CFrame.Angles(0, 0, math.rad(-25))
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PullPrompt"
	prompt.ActionText = "Pull Lever"
	prompt.ObjectText = "Pebble Roll"
	prompt.HoldDuration = 0.35
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = leverBase
	label(leverBase, "ROLL LEVER\nPull to discover", leverBase.Position)
	local extractor = part(plot, "Extractor", Vector3.new(14, 7, 12), Vector3.new(offsetX, 3.5, -16), Color3.fromRGB(205, 125, 55), Enum.Material.Metal)
	label(extractor, "EXTRACTOR\nProduces Ore", extractor.Position)
	local refinery = part(plot, "Refinery", Vector3.new(14, 7, 12), Vector3.new(offsetX + 23, 3.5, -16), Color3.fromRGB(90, 155, 220), Enum.Material.Metal)
	label(refinery, "REFINERY\nOre → Credits", refinery.Position)
	local upgrade = part(plot, "UpgradePad", Vector3.new(12, 1, 12), Vector3.new(offsetX + 24, 1, 13), Color3.fromRGB(125, 85, 200), Enum.Material.Neon)
	label(upgrade, "UPGRADE PAD\nImprove Factory", upgrade.Position)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "FactorySpawn"
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.Position = Vector3.new(offsetX, 1, 20)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Color = Color3.fromRGB(80, 180, 100)
	spawn.Parent = plot
	label(spawn, string.format("%s's FACTORY", owner.DisplayName), spawn.Position)
	return plot
end

return WorldBuilder
