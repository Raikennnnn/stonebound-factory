-- A small 3D picture of a machine part, made from the real pieces standing in
-- the player's own lot, so it also shows the metal of its current level.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local LotSpace = require(ReplicatedStorage.Shared.LotSpace)
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local UpgradeBoard = require(script.Parent:WaitForChild("UpgradeBoard"))

local PartPortrait = {}

-- Which pieces make up each part, and from where to look at them.
--   Section: that section of the machine, with what its upgrades have added.
--   Patterns: pieces of the lot with such names.
local PIECES = {
	Drill = { Section = 1, From = Vector3.new(-0.4, 0.3, -1) },
	Elevator = { Section = 3, From = Vector3.new(-0.5, 0.4, -1) },
	Scanner = { Section = 2, From = Vector3.new(-0.5, 0.35, -1) },
	Press = { Section = 4, From = Vector3.new(0.7, 0.4, -1) },
	Boiler = { Section = 5, From = Vector3.new(0.5, 0.35, -1) },
	Bins = { Machine = "Extractor", Patterns = { "^ore_pickup_corner", "^ore_pickup_wall", "^ore_pickup_floor" }, From = Vector3.new(0.7, 0.8, -1) },
}

local function belongs(object, design)
	-- Buckets and slats are spread along their belts, too small to matter here.
	if design.Section then
		return object:GetAttribute("Section") == design.Section and not object:GetAttribute("Count")
	end
	for _, pattern in ipairs(design.Patterns) do
		if string.find(object.Name, pattern) then
			return true
		end
	end
	return false
end

local ownLot
task.spawn(function()
	ownLot = UpgradeBoard.FindOwnLot()
end)

local function draw(viewport, partId, level)
	local design = PIECES[partId]
	local machine = design.Machine or Config.GetSlotMachine(design.Section)
	local space = LotSpace.OfMachine(ownLot, machine)
	local model = Instance.new("Model")
	local function add(object, frame)
		local copy = object:Clone()
		copy:ClearAllChildren()
		copy.CFrame = frame
		copy.Anchored = true
		copy.Transparency = 0
		copy.Parent = model
	end
	for _, object in ipairs(ownLot:GetChildren()) do
		if object:IsA("MeshPart") and belongs(object, design) then
			add(object, object.CFrame)
		end
	end
	if design.Section then
		for _, piece in ipairs(ReplicatedStorage.MachineKits:GetChildren()) do
			if piece:GetAttribute("Kit") == partId and level >= (piece:GetAttribute("From") or 1) and level <= (piece:GetAttribute("Until") or math.huge) then
				add(piece, space * LotSpace.Of(ownLot):Inverse() * ownLot:GetPivot() * piece.CFrame)
			end
		end
	end
	if #model:GetChildren() == 0 then
		model:Destroy()
		return false
	end
	model.Parent = viewport
	local center, size = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 25
	camera.CFrame = CFrame.lookAt(center.Position + space:VectorToWorldSpace(design.From.Unit) * size.Magnitude * 1.92, center.Position)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	return true
end

-- Returns { Refresh(level) }.
function PartPortrait.New(parent, partId, size)
	local slot = UIKit.Panel({ Size = UDim2.fromOffset(size, size), Ornate = "StoneCard", Parent = parent })
	local viewport = UIKit.New("ViewportFrame", {
		Size = UDim2.fromScale(0.84, 0.84),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(150, 150, 165),
		LightColor = Color3.fromRGB(255, 236, 205),
		LightDirection = Vector3.new(-0.6, -1, 0.9),
		Parent = slot,
	})
	local shown
	local portrait = {}
	function portrait:Refresh(level)
		-- Machines change at every level, the bins at 1, 4, 7 and 10.
		local tier = PIECES[partId].Section and level or level >= Config.MaxPartLevel and 4 or math.ceil(level / 3)
		if not ownLot or tier == shown then
			return
		end
		viewport:ClearAllChildren()
		if draw(viewport, partId, level) then
			shown = tier
		end
	end
	return portrait
end

return PartPortrait
