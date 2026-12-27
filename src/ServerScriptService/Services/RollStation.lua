-- The six roll pedestals, the control console with the lever on top, and the
-- copper pipes between them. Replaces the flat pads and the lever box of the
-- imported lot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Finish = require(script.Parent.Finish)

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

-- Pieces with a "Glow" attribute light up when the platform is active.
local function glow(part, strength)
	part:SetAttribute("Glow", strength or 1)
	return part
end

local function buildPedestal(parent, number, floor)
	local model = Instance.new("Model")
	model.Name = "RollPlatform" .. number
	model:SetAttribute("PlatformId", number)
	model:SetAttribute("PlatformNumber", number)
	model:SetAttribute("Unlocked", number == 1)

	Finish.Column(model, "Step", 4.6, 0.3, floor + V(0, 0.15, 0), "Dark")
	Finish.Column(model, "StepTrim", 4.05, 0.12, floor + V(0, 0.36, 0), "Brass")
	Finish.Column(model, "StepUpper", 3.9, 0.34, floor + V(0, 0.47, 0), "Stone")
	-- A waisted stem carries the dish.
	Finish.Column(model, "StemFoot", 2.3, 0.3, floor + V(0, 0.79, 0), "Brass")
	Finish.Column(model, "Stem", 1.55, 1, floor + V(0, 1.3, 0), "Iron")
	Finish.Column(model, "StemRing", 1.8, 0.16, floor + V(0, 1.3, 0), "Copper")
	Finish.Column(model, "Cup", 2.35, 0.3, floor + V(0, 1.85, 0), "Iron")
	Finish.Column(model, "Dish", 2.95, 0.34, floor + V(0, 2.12, 0), "Brass")
	glow(Finish.Column(model, "DishRing", 2.62, 0.06, floor + V(0, 2.3, 0), "Cyan"))
	Finish.Column(model, "DishInner", 2.4, 0.08, floor + V(0, 2.31, 0), "Dark")
	glow(Finish.Column(model, "DishCore", 1.15, 0.05, floor + V(0, 2.36, 0), "Cyan"), 0.6)

	-- Four slim claws around the stone.
	for index = 0, 3 do
		local turn = CFrame.new(floor) * CFrame.Angles(0, math.rad(45 + index * 90), 0)
		Finish.Part(model, "ClawFoot", V(0.5, 0.34, 0.7), turn * CFrame.new(0, 2.38, -2.75), "Iron")
		Finish.Part(model, "ClawLower", V(0.26, 1.2, 0.3), turn * CFrame.new(0, 2.95, -2.98) * CFrame.Angles(math.rad(-16), 0, 0), "Brass")
		Finish.Part(model, "ClawUpper", V(0.22, 0.85, 0.24), turn * CFrame.new(0, 3.86, -2.93) * CFrame.Angles(math.rad(24), 0, 0), "Brass")
		glow(Finish.Part(model, "ClawTip", Vector3.one * 0.26, turn * CFrame.new(0, 4.3, -2.73) * CFrame.Angles(0.78, 0.6, 0), "Cyan"))
		Finish.Column(model, "Bolt", 0.2, 0.12, (turn * CFrame.new(0, 0.35, -4.28)).Position, "Brass")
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

-- A desk with one lamp per platform and the roll lever built into its top.
local function buildConsole(plot, floor)
	local model = Instance.new("Model")
	model.Name = "RollLeverModel"
	local frame = CFrame.new(floor)
	local function part(name, size, offset, look, shape)
		return Finish.Part(model, name, size, frame * (typeof(offset) == "CFrame" and offset or CFrame.new(offset)), look, shape)
	end
	part("ConsoleFoot", V(7, 0.35, 3.9), V(0, 0.175, 0), "Dark")
	part("ConsoleFootTrim", V(6.7, 0.12, 3.6), V(0, 0.4, 0), "Brass")
	-- Scripts attach the roll prompt to this body.
	local body = part("Thingy", V(6, 2.1, 2.8), V(0, 1.45, 0), "Iron")
	for index = -1, 1 do
		part("ConsolePanel", V(1.72, 1.5, 0.12), V(index * 1.9, 1.45, -1.42), "Wood")
		part("ConsolePanel", V(1.72, 1.5, 0.12), V(index * 1.9, 1.45, 1.42), "Wood")
	end
	for _, x in ipairs({ -3, 3 }) do
		for _, z in ipairs({ -1.4, 1.4 }) do
			part("ConsoleCorner", V(0.36, 2.2, 0.36), V(x, 1.5, z), "Brass")
		end
	end
	-- The desk leans toward the player.
	local desk = CFrame.new(0, 2.72, 0) * CFrame.Angles(math.rad(-9), 0, 0)
	part("Desk", V(6.7, 0.28, 3.5), desk, "Brass")
	part("DeskInlay", V(6.2, 0.1, 3), desk * CFrame.new(0, 0.16, 0), "Dark")

	-- Lamps, two rows of three, on the left half.
	for number = 1, Config.MaxRollPlatforms do
		local column, row = (number - 1) % 3, math.floor((number - 1) / 3)
		local spot = desk * CFrame.new(-2.45 + column * 0.85, 0.24, -0.5 + row * 0.95)
		part("LampBezel", V(0.14, 0.62, 0.62), spot * CFrame.Angles(0, 0, math.pi / 2), "Brass", Enum.PartType.Cylinder)
		local lamp = part("PlatformLamp", V(0.2, 0.44, 0.44), spot * CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.pi / 2), "Screen", Enum.PartType.Cylinder)
		lamp:SetAttribute("Lamp", number)
	end

	-- The lever: a slotted plate, two brass cheeks, a pin, and the arm.
	local x = 1.7
	part("LeverPlate", V(1.9, 0.14, 2.7), desk * CFrame.new(x, 0.24, 0), "Brass")
	part("LeverSlot", V(0.46, 0.06, 2.2), desk * CFrame.new(x, 0.31, 0), "Screen")
	for _, side in ipairs({ -1, 1 }) do
		part("LeverCheek", V(0.3, 1.5, 1.5), desk * CFrame.new(x + side * 0.48, 0.34, 0), "Iron", Enum.PartType.Cylinder)
	end
	local pin = desk * CFrame.new(x, 0.5, 0)
	part("lever_trunnion", V(1.5, 0.3, 0.3), pin, "Brass", Enum.PartType.Cylinder)
	-- It rests leaning back and is pulled toward the player.
	local rest = pin * CFrame.Angles(math.rad(26), 0, 0)
	local arm = part("Lever", V(2.5, 0.3, 0.3), rest * CFrame.new(0, 1.25, 0) * CFrame.Angles(0, 0, math.pi / 2), "Iron", Enum.PartType.Cylinder)
	part("lever_collar", V(0.24, 0.5, 0.5), rest * CFrame.new(0, 2.3, 0) * CFrame.Angles(0, 0, math.pi / 2), "Brass", Enum.PartType.Cylinder)
	local knob = part("lever_knob", Vector3.one * 0.82, rest * CFrame.new(0, 2.75, 0), "Copper", Enum.PartType.Ball)
	knob.Color = Color3.fromRGB(196, 52, 44)
	knob.Material = Enum.Material.SmoothPlastic
	knob.Reflectance = 0.12
	for _, moving in ipairs({ arm, knob, model.lever_collar }) do
		moving.CanCollide = false
	end
	model:SetAttribute("Axis", frame.RightVector)
	model.PrimaryPart = body

	-- A small steam gauge and a glowing gem, so the back row is not empty.
	part("GaugeStem", V(0.24, 0.9, 0.24), desk * CFrame.new(-2.5, 0.6, 1.25), "Copper")
	part("GaugeRim", V(0.22, 1, 1), desk * CFrame.new(-2.5, 1.3, 1.25) * CFrame.Angles(0, math.pi / 2, 0), "Brass", Enum.PartType.Cylinder)
	part("GaugeFace", V(0.26, 0.78, 0.78), desk * CFrame.new(-2.5, 1.3, 1.22) * CFrame.Angles(0, math.pi / 2, 0), "Ivory", Enum.PartType.Cylinder)
	part("GaugeNeedle", V(0.06, 0.34, 0.04), desk * CFrame.new(-2.5, 1.38, 1.07) * CFrame.Angles(0, 0, math.rad(-32)), "Screen")
	model.Parent = plot
	return model
end

-- Right-angled copper pipes from the console to each pedestal.
local function buildPipes(plot, console, floors)
	local folder = Instance.new("Model")
	folder.Name = "RollPipes"
	local height = V(0, 0.34, 0)
	local function run(points)
		for index = 1, #points - 1 do
			Finish.Rod(folder, "RollPipe", 0.2, points[index] + height, points[index + 1] + height, "Copper")
			if index > 1 then
				Finish.Part(folder, "RollPipeJoint", Vector3.one * 0.56, CFrame.new(points[index] + height), "Brass", Enum.PartType.Ball)
			end
		end
		local last = points[#points]
		Finish.Part(folder, "RollPipeEnd", V(0.8, 0.7, 0.8), CFrame.new(last + V(0, 0.35, 0)), "Brass")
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
