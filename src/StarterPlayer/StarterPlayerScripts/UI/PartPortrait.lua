-- A small 3D picture of a machine part, made from the real pieces standing in
-- the player's own lot, so it also shows the metal of its current level.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local LotSpace = require(ReplicatedStorage.Shared.LotSpace)
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local UpgradeBoard = require(script.Parent:WaitForChild("UpgradeBoard"))

local PartPortrait = {}

-- Which pieces make up each part, and from where to look at them.
local PIECES = {
	Drill = { Patterns = { "^auger_flight", "^auger_shaft", "^auger_cutter", "^auger_tip", "^auger_crown", "^crown_gear" }, From = Vector3.new(0.7, 0.25, -1) },
	Elevator = { Patterns = { "^bin_body", "^bin_rim", "^bin_strap", "^bin_chute", "^bin_gate", "^handwheel" }, From = Vector3.new(-0.8, 0.45, -1) },
	Scanner = { Patterns = { "^crystal_", "^drive_shard" }, From = Vector3.new(0.5, 0.35, -1) },
	Press = { Patterns = { "^crusher_" }, From = Vector3.new(0.7, 0.4, -1) },
	Boiler = { Patterns = { "^boiler_", "^dome_", "^chimney", "^firebox", "^safety_valve" }, From = Vector3.new(0.6, 0.4, -1) },
	Bins = { Patterns = { "^ore_pickup_corner", "^ore_pickup_wall", "^ore_pickup_floor" }, From = Vector3.new(0.7, 0.8, -1) },
}

local ownLot
task.spawn(function()
	ownLot = UpgradeBoard.FindOwnLot()
end)

local function draw(viewport, partId)
	local design = PIECES[partId]
	local model = Instance.new("Model")
	for _, object in ipairs(ownLot:GetChildren()) do
		if object:IsA("MeshPart") then
			for _, pattern in ipairs(design.Patterns) do
				if string.find(object.Name, pattern) then
					local copy = object:Clone()
					copy:ClearAllChildren()
					copy.Anchored = true
					copy.Transparency = 0
					copy.Parent = model
					break
				end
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
	camera.CFrame = CFrame.lookAt(center.Position + LotSpace.Of(ownLot):VectorToWorldSpace(design.From.Unit) * size.Magnitude * 1.92, center.Position)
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
		-- Metal changes at levels 1, 4, 7 and 10.
		local tier = level >= Config.MaxPartLevel and 4 or math.ceil(level / 3)
		if not ownLot or tier == shown then
			return
		end
		viewport:ClearAllChildren()
		if draw(viewport, partId) then
			shown = tier
		end
	end
	return portrait
end

return PartPortrait
