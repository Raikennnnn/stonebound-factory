-- Shows a stone as its real 3D model, or as a rarity-colored gem when that
-- stone has no model yet. Models are published by Main as
-- ReplicatedStorage.StoneModels.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local StoneIcon = {}

local function findModel(name)
	local models = ReplicatedStorage:FindFirstChild("StoneModels")
	local model = models and models:FindFirstChild(name, true)
	return model and model:IsA("Model") and model or nil
end

function StoneIcon.HasModel(stone)
	return findModel(stone.Name) ~= nil
end

-- A copy of the stone's model in its mutation color, at the world origin.
function StoneIcon.CloneModel(stone)
	local model = findModel(stone.Name):Clone()
	local tint = Config.GetMutation(stone.Mutation).Color
	if tint then
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") then
				part.Color = tint
			end
		end
	end
	model:PivotTo(CFrame.new())
	return model
end

local function drawModel(viewport, stone)
	local model = StoneIcon.CloneModel(stone)
	model.Parent = viewport
	local center, size = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local distance = size.Magnitude / 2 / math.tan(math.rad(15))
	local direction = Vector3.new(0.7, 0.55, 1).Unit
	camera.CFrame = CFrame.lookAt(center.Position + direction * distance, center.Position)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	return model
end

local function spin(model)
	local startedAt = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		if not model:IsDescendantOf(game) then
			connection:Disconnect()
			return
		end
		model:PivotTo(CFrame.Angles(0, (os.clock() - startedAt) * 1.6, 0))
	end)
end

-- props.Spin slowly turns the model.
function StoneIcon.New(props)
	local holder = UIKit.New("Frame", {
		Name = "StoneIcon",
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundTransparency = 1,
		Parent = props.Parent,
	})
	local icon = { Instance = holder }
	local shownUid

	function icon:Set(stone)
		local uid = stone and stone.Uid
		-- State updates arrive often; only rebuild when the stone changes.
		if uid == shownUid then
			return
		end
		shownUid = uid
		holder:ClearAllChildren()
		if not stone then
			return
		end
		if StoneIcon.HasModel(stone) then
			local viewport = UIKit.New("ViewportFrame", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Ambient = Color3.fromRGB(170, 180, 200),
				LightColor = Color3.fromRGB(255, 245, 225),
				LightDirection = Vector3.new(-1, -1.4, -0.8),
				Parent = holder,
			})
			local drawn = drawModel(viewport, stone)
			if props.Spin then
				spin(drawn)
			end
		else
			local color = Config.GetMutation(stone.Mutation).Color or Theme.RarityColor(stone.Rarity)
			local gem = UIKit.New("Frame", {
				Size = UDim2.fromScale(0.52, 0.52),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Rotation = 45,
				BackgroundColor3 = color,
				BorderSizePixel = 0,
				Parent = holder,
			})
			UIKit.New("UIAspectRatioConstraint", { Parent = gem })
			UIKit.Corner(gem, UDim.new(0.2, 0))
			UIKit.Stroke(gem, Color3.new(1, 1, 1), 1.5, 0.4)
			UIKit.Gradient(gem, ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(110, 110, 130)), 90)
		end
	end

	return icon
end

return StoneIcon
