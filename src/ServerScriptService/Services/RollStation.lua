-- The six roll pedestals, the control console with the lever on top, and the
-- copper pipes between them. Replaces the flat pads and the lever box of the
-- imported lot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Finish = require(script.Parent.Finish)
local MapPieces = require(script.Parent.MapPieces)

local RollStation = {}

local V = Vector3.new
local PEDESTALS = { "active_platform_disc", "platform_east_pad", "platform_west_pad", "platform_south_pad", "platform_southeast_pad", "platform_southwest_pad" }

local function commas(value)
	local text, changed = string.format("%.0f", value), 0
	repeat
		text, changed = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	until changed == 0
	return text
end

local function buildPedestal(parent, number, floor)
	local model = Instance.new("Model")
	model.Name = "RollPlatform" .. number
	model:SetAttribute("PlatformId", number)
	model:SetAttribute("PlatformNumber", number)
	model:SetAttribute("Unlocked", number == 1)

	-- Pieces with a "Glow" attribute light up when the platform is active.
	local pedestal = MapPieces.Place(nil, "Pedestal", CFrame.new(floor))
	if pedestal then
		for _, piece in ipairs(pedestal:GetChildren()) do
			local group = string.match(piece.Name, "^Glow(%d)")
			if group then
				piece:SetAttribute("Glow", group == "1" and 1 or 0.6)
			end
			piece.Parent = model
		end
	end
	for name, size in pairs({ StepSolid = { 4.6, 0.5 }, DishSolid = { 2.9, 2.3 } }) do
		Finish.Column(model, name, size[1], size[2], floor + V(0, size[2] / 2, 0), "Dark").Transparency = 1
	end

	-- Rolled stones float above this part, and scripts look for it by name.
	local anchor = Finish.Column(model, "PlatformAnchor", 2.4, 0.1, floor + V(0, 2.33, 0), "Dark")
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor:SetAttribute("PlatformNumber", number)
	local light = Instance.new("PointLight")
	light.Name = "PlatformGlow"
	light.Color = Color3.fromRGB(110, 214, 224)
	light.Brightness = 0.45
	light.Range = 13
	light.Parent = anchor

	if number > 1 then
		local gui = Instance.new("BillboardGui")
		gui.Name = "LockLabel"
		gui.Size = UDim2.fromOffset(170, 44)
		gui.StudsOffsetWorldSpace = V(0, 3.2, 0)
		gui.MaxDistance = 32
		gui.Parent = anchor
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextSize = 15
		label.TextColor3 = Color3.fromRGB(200, 212, 226)
		label.Text = string.format("PLATFORM %d\n%s Credits", number, commas(Config.Platforms[number].UnlockCost))
		label.Parent = gui
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(10, 14, 26)
		stroke.Thickness = 2
		stroke.Parent = label
	end
	model.Parent = parent
	return model
end

-- What scripts call the moving pieces of the desk model.
local LEVER = { Trunnion_Brass = "lever_trunnion", Lever_Steel = "Lever", Collar_Brass = "lever_collar", Knob_Ruby = "lever_knob" }

-- A desk with one lamp per platform and the roll lever built into its top.
local function buildConsole(plot, floor)
	local frame = CFrame.new(floor)
	local model = MapPieces.Place(nil, "Desk", frame)
	if not model then
		return
	end
	model.Name = "RollLeverModel"
	for _, piece in ipairs(model:GetChildren()) do
		local number = string.match(piece.Name, "^Lamp(%d)_")
		if number then
			piece.Name = "PlatformLamp"
			piece:SetAttribute("Lamp", tonumber(number))
		end
		piece.Name = LEVER[piece.Name] or piece.Name
	end
	model:SetAttribute("Axis", frame.RightVector)
	-- Scripts attach the roll prompt to this body.
	local body = Finish.Part(model, "Thingy", V(6, 2.1, 2.8), frame * CFrame.new(0, 1.45, 0), "Iron")
	body.Transparency = 1
	body.CastShadow = false
	model.PrimaryPart = body
	model.Parent = plot
end

local PIPE_LONG = 6 -- how long the model of a pipe is

-- Right-angled copper pipes from the console to each pedestal.
local function buildPipes(plot, console, floors)
	local folder = Instance.new("Model")
	folder.Name = "RollPipes"
	local function run(points)
		for index = 1, #points - 1 do
			local from, to = points[index], points[index + 1]
			local long = (to - from).Magnitude
			local count = math.max(1, math.round(long / PIPE_LONG))
			for step = 1, count do
				local at = from:Lerp(to, (step - 0.5) / count)
				MapPieces.Place(folder, "RollPipe", CFrame.lookAt(at, to) * CFrame.Angles(0, math.pi / 2, 0), V(long / count / PIPE_LONG, 1, 1))
			end
			if index > 1 then
				MapPieces.Place(folder, "RollJoint", CFrame.lookAt(from, to))
			end
		end
		local last = points[#points]
		MapPieces.Place(folder, "RollEnd", CFrame.lookAt(last, points[#points - 1]) * CFrame.Angles(0, math.pi / 2, 0))
	end
	for _, floor in ipairs(floors) do
		local offset = floor - console
		if math.abs(offset.X) < 3 then
			local away = math.sign(offset.Z)
			run({ console + V(0, 0, away * 1.6), floor - V(0, 0, away * 4.5) })
		else
			local side = math.sign(offset.X)
			-- Front and back pipes leave the desk at different depths.
			local z = offset.Z > 0 and 0.6 or -0.6
			local bend = floor.X - side * (offset.Z > 0 and 9 or 12)
			run({ console + V(side * 3.2, 0, z), V(bend, floor.Y, console.Z + z), V(bend, floor.Y, floor.Z), floor - V(side * 4.5, 0, 0) })
		end
	end
	folder.Parent = plot
end

-- Lights up the pedestals and console lamps of the active platforms.
function RollStation.Show(plot, count)
	for _, piece in ipairs(plot.RollPlatforms:GetDescendants()) do
		local strength = piece:GetAttribute("Glow")
		if strength then
			local active = piece.Parent:GetAttribute("PlatformNumber") <= count
			Finish.Set(piece, active and "Glow" or "Screen")
			piece.Transparency = active and 1 - strength or 0
		elseif piece.Name == "PlatformAnchor" then
			local active = piece:GetAttribute("PlatformNumber") <= count
			piece.Parent:SetAttribute("Unlocked", active)
			piece.PlatformGlow.Enabled = active
			if piece:FindFirstChild("LockLabel") then
				piece.LockLabel.Enabled = not active
			end
		end
	end
	for _, piece in ipairs(plot.RollLeverModel:GetChildren()) do
		local number = piece:GetAttribute("Lamp")
		if number then
			Finish.Set(piece, number <= count and "Glow" or "Screen")
		end
	end
end

function RollStation.Build(plot)
	local places, junction = {}, plot:FindFirstChild("junction_shell", true)
	local floorPart = plot:FindFirstChild("floor_slab", true)
	for number, name in ipairs(PEDESTALS) do
		places[number] = plot:FindFirstChild(name, true)
	end
	if not (junction and floorPart and #places == #PEDESTALS) then
		warn("RollStation is missing pieces of the imported lot")
		return
	end
	local floorY = floorPart.Position.Y + floorPart.Size.Y / 2
	local floors = {}
	for number, place in ipairs(places) do
		floors[number] = V(place.Position.X, floorY, place.Position.Z)
	end
	local console = V(floors[1].X, floorY, junction.Position.Z)

	for _, piece in ipairs(plot:GetDescendants()) do
		if piece:IsA("BasePart") and (string.find(piece.Name, "^platform_") or string.find(piece.Name, "^active_platform")
			or string.find(piece.Name, "^pipe_") or string.find(piece.Name, "^lever_") or string.find(piece.Name, "^junction_") or piece.Name == "anim_lever_swing") then
			piece:Destroy()
		end
	end

	local platforms = Instance.new("Folder")
	platforms.Name = "RollPlatforms"
	platforms.Parent = plot
	for number, floor in ipairs(floors) do
		buildPedestal(platforms, number, floor)
	end
	buildConsole(plot, console)
	buildPipes(plot, console, floors)
	RollStation.Show(plot, 1)
end

return RollStation
