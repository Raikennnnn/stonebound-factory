local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local WorldBuilder = {}

local function part(parent, name, size, position, color, material)
	local object = Instance.new("Part")
	object.Name = name
	object.Size = size
	object.Position = position
	object.Anchored = true
	object.CanCollide = true
	object.CanQuery = true
	object.CanTouch = true
	object.Color = color
	object.Material = material or Enum.Material.SmoothPlastic
	object.TopSurface = Enum.SurfaceType.Smooth
	object.BottomSurface = Enum.SurfaceType.Smooth
	object.Parent = parent
	return object
end

local function glow(object, color, brightness, range)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness or 1
	light.Range = range or 12
	light.Parent = object
end

local function label(parent, text)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Label"
	billboard.Size = UDim2.fromOffset(240, 64)
	billboard.StudsOffset = Vector3.new(0, 4, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = parent
	local textLabel = Instance.new("TextLabel")
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.BackgroundTransparency = 1
	textLabel.Text = text
	textLabel.TextColor3 = Color3.new(1, 1, 1)
	textLabel.TextStrokeTransparency = 0.15
	textLabel.TextScaled = true
	textLabel.Font = Enum.Font.GothamBlack
	textLabel.Parent = billboard
	return billboard
end

local function machine(parent, name, position, color, accent, title)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	local body = part(model, "Body", Vector3.new(14, 7, 12), position, color, Enum.Material.Metal)
	-- Close the gap beneath the machine so players cannot walk through its frame.
	part(model, "SolidFoundation", Vector3.new(14, 1, 12), position + Vector3.new(0, -3.5, 0), color, Enum.Material.Metal)
	part(model, "Cap", Vector3.new(16, 1, 14), position + Vector3.new(0, 4, 0), accent, Enum.Material.Metal)
	local screen = part(model, "StatusLight", Vector3.new(6, 1, 0.4), position + Vector3.new(0, 1.2, -6.15), Color3.fromRGB(80, 245, 255), Enum.Material.Neon)
	part(model, "LegA", Vector3.new(2, 2, 2), position + Vector3.new(-5, -4, -4), accent, Enum.Material.Metal)
	part(model, "LegB", Vector3.new(2, 2, 2), position + Vector3.new(5, -4, -4), accent, Enum.Material.Metal)
	part(model, "Pipe", Vector3.new(2, 4, 2), position + Vector3.new(0, 7, 0), accent, Enum.Material.Metal)
	local coil = part(model, "Coil", Vector3.new(5, 0.8, 5), position + Vector3.new(0, 9, 0), Color3.fromRGB(120, 230, 255), Enum.Material.Neon)
	coil.Shape = Enum.PartType.Cylinder
	glow(screen, Color3.fromRGB(80, 245, 255), 1.5, 16)
	label(body, title)
	return model
end

function WorldBuilder.CreateLot(lotIndex, owner)
	local offsetX = (lotIndex - 1) * Config.LotSpacing
	local plot = Instance.new("Model")
	plot.Name = string.format("Lot_%02d", lotIndex)
	plot:SetAttribute("LotIndex", lotIndex)
	plot:SetAttribute("OwnerUserId", owner.UserId)
	plot:SetAttribute("OwnerName", owner.DisplayName)

	part(plot, "PlotBase", Vector3.new(90, 2, 70), Vector3.new(offsetX, -1, 0), Color3.fromRGB(75, 190, 80), Enum.Material.Grass)
	part(plot, "FrontPath", Vector3.new(14, 0.25, 48), Vector3.new(offsetX, 0.15, 7), Color3.fromRGB(190, 125, 70), Enum.Material.Ground)
	part(plot, "MachinePath", Vector3.new(48, 0.25, 10), Vector3.new(offsetX + 10, 0.15, -16), Color3.fromRGB(190, 125, 70), Enum.Material.Ground)
	part(plot, "BackWall", Vector3.new(90, 5, 2), Vector3.new(offsetX, 1.5, -34), Color3.fromRGB(45, 90, 120), Enum.Material.Slate)

	-- Simple built-in placeholder platform: no Toolbox model or imported asset required.
	local platformBase = part(plot, "PebblePlatformBase", Vector3.new(24, 1.5, 24), Vector3.new(offsetX - 28, 0.75, 0), Color3.fromRGB(25, 65, 105), Enum.Material.Metal)
	local pebble = part(plot, "PebblePlatform", Vector3.new(20, 1, 20), Vector3.new(offsetX - 28, 2, 0), Color3.fromRGB(30, 160, 205), Enum.Material.Neon)
	glow(pebble, Color3.fromRGB(30, 210, 255), 1.2, 20)
	label(pebble, "PEBBLE PLATFORM\nCommon → Rare")
	for _, corner in ipairs({
		Vector3.new(-9, 2.75, -9),
		Vector3.new(9, 2.75, -9),
		Vector3.new(-9, 2.75, 9),
		Vector3.new(9, 2.75, 9),
	}) do
		part(plot, "PlatformSupport", Vector3.new(1.5, 1.5, 1.5), Vector3.new(offsetX - 28, 0, 0) + corner, Color3.fromRGB(70, 190, 235), Enum.Material.Metal)
	end

	local wheel = part(plot, "RollWheel", Vector3.new(8, 1, 8), Vector3.new(offsetX - 28, 4, 0), Color3.fromRGB(255, 190, 30), Enum.Material.Neon)
	wheel.Shape = Enum.PartType.Cylinder
	wheel.CFrame = CFrame.new(wheel.Position) * CFrame.Angles(0, 0, math.rad(90))
	glow(wheel, Color3.fromRGB(255, 175, 30), 1.5, 14)

	-- Simple built-in placeholder lever: base, pivot, arm, and rounded grip.
	local leverBase = part(plot, "RollLever", Vector3.new(4, 2, 4), Vector3.new(offsetX - 28, 3, 11), Color3.fromRGB(55, 55, 65), Enum.Material.Metal)
	local pivot = part(plot, "LeverPivot", Vector3.new(2.2, 2.2, 2.2), Vector3.new(offsetX - 28, 4.6, 11), Color3.fromRGB(255, 190, 30), Enum.Material.Metal)
	pivot.Shape = Enum.PartType.Ball
	local leverHandle = part(plot, "Handle", Vector3.new(1, 5, 1), Vector3.new(offsetX - 28, 6.2, 11), Color3.fromRGB(235, 55, 65), Enum.Material.Neon)
	leverHandle.CFrame = CFrame.new(leverHandle.Position) * CFrame.Angles(0, 0, math.rad(-25))
	local grip = part(plot, "LeverGrip", Vector3.new(1.8, 1.8, 1.8), Vector3.new(offsetX - 28 - 1.1, 8.45, 11), Color3.fromRGB(255, 80, 90), Enum.Material.Neon)
	grip.Shape = Enum.PartType.Ball
	glow(grip, Color3.fromRGB(255, 60, 70), 1.2, 10)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PullPrompt"
	prompt.ActionText = "Pull Lever"
	prompt.ObjectText = "Pebble Roll"
	prompt.HoldDuration = 0.35
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = leverBase
	label(leverBase, "ROLL LEVER\nPull to discover")

	machine(plot, "Extractor", Vector3.new(offsetX, 4, -16), Color3.fromRGB(45, 105, 190), Color3.fromRGB(80, 150, 235), "EXTRACTOR\nProduces Ore")
	machine(plot, "Refinery", Vector3.new(offsetX + 23, 4, -16), Color3.fromRGB(50, 90, 165), Color3.fromRGB(70, 190, 235), "REFINERY\nOre → Credits")

	local board = part(plot, "UpgradeBoard", Vector3.new(20, 7, 1), Vector3.new(offsetX + 24, 4, 14), Color3.fromRGB(120, 55, 190), Enum.Material.Wood)
	local boardFace = part(plot, "UpgradeBoardFace", Vector3.new(18, 5, 0.3), Vector3.new(offsetX + 24, 4.2, 13.4), Color3.fromRGB(245, 70, 220), Enum.Material.Neon)
	label(boardFace, "FACTORY UPGRADES\nOpen Upgrade GUI")

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "FactorySpawn"
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.Position = Vector3.new(offsetX, 1, 25)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Color = Color3.fromRGB(80, 220, 105)
	spawn.Parent = plot
	label(spawn, string.format("%s's FACTORY", owner.DisplayName))

	local ownerSign = part(plot, "OwnerSign", Vector3.new(16, 4, 1), Vector3.new(offsetX, 3, 31), Color3.fromRGB(25, 35, 60), Enum.Material.Wood)
	label(ownerSign, "STONEBOUND FACTORY")
	return plot
end

return WorldBuilder
