-- An airship slowly circling the factory town. Built and flown on each client,
-- on the shared clock, so everybody sees it in the same place. Hidden on the
-- lowest graphics quality.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- The server writes the middle of the plaza belts on the map.
local map = workspace:WaitForChild("StoneboundMap")
while not map:GetAttribute("BeltCenter") do
	map:GetAttributeChangedSignal("BeltCenter"):Wait()
end
local CENTER = map:GetAttribute("BeltCenter") * Vector3.new(1, 0, 1) + Vector3.new(0, 185, 0)
local RADIUS = Vector2.new(430, 300)
local LAP_SECONDS = 260
local PROPELLER = 7

local CANVAS = Color3.fromRGB(150, 116, 82)
local STRIPE = Color3.fromRGB(104, 48, 40)
local BRONZE = Color3.fromRGB(150, 106, 52)
local IRON = Color3.fromRGB(62, 64, 74)
local WOOD = Color3.fromRGB(110, 70, 42)
local GLOW = Color3.fromRGB(226, 134, 54)

local V = Vector3.new
local CF = CFrame.new

local folder = Instance.new("Folder")
folder.Name = "Airship"

local parts, offsets, blades = {}, {}, {}

local function add(size, offset, color, material, shape)
	local part = Instance.new("Part")
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Shape = shape or Enum.PartType.Block
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Parent = folder
	table.insert(parts, part)
	table.insert(offsets, typeof(offset) == "CFrame" and offset or CF(offset))
	return part
end

-- A round part of any proportions.
local function balloon(size, offset, color)
	local part = add(size, offset, color, Enum.Material.Fabric)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- It flies toward -Z.
balloon(V(34, 34, 96), V(0, 22, 0), CANVAS)
balloon(V(34.6, 9, 90), V(0, 22, 0), STRIPE)
for _, z in ipairs({ -30, -15, 0, 15, 30 }) do
	local width = 34.6 * math.sqrt(1 - (z / 48) ^ 2)
	add(V(0.9, width, width), CF(0, 22, z) * CFrame.Angles(0, math.pi / 2, 0), BRONZE, Enum.Material.Metal, Enum.PartType.Cylinder)
end
balloon(V(7, 7, 9), V(0, 22, -46), BRONZE)
-- Fins
for index = 0, 3 do
	add(V(0.7, 13, 15), CF(0, 22, 40) * CFrame.Angles(0, 0, index * math.pi / 2) * CF(0, 11, 2), STRIPE, Enum.Material.Fabric)
end
-- Gondola
add(V(9, 5, 34), V(0, -1.5, -2), WOOD, Enum.Material.WoodPlanks)
add(V(9.6, 0.8, 34.6), V(0, 1.2, -2), BRONZE, Enum.Material.Metal)
add(V(9.6, 0.8, 34.6), V(0, -4.2, -2), IRON, Enum.Material.Metal)
add(V(7, 4, 5), V(0, -1.6, -20), WOOD, Enum.Material.WoodPlanks)
for z = -14, 10, 6 do
	for _, x in ipairs({ -4.6, 4.6 }) do
		add(V(0.3, 2, 3), V(x, -1, z), GLOW, Enum.Material.Neon)
	end
end
for _, z in ipairs({ -16, -2, 12 }) do
	for _, x in ipairs({ -1, 1 }) do
		add(V(0.4, 8.5, 0.4), CF(x * 5, 4.8, z) * CFrame.Angles(0, 0, x * -0.32), IRON, Enum.Material.Metal)
	end
end
-- Engines with propellers
for _, x in ipairs({ -9.5, 9.5 }) do
	add(V(9, 3.4, 3.4), CF(x, -1, 9) * CFrame.Angles(0, math.pi / 2, 0), IRON, Enum.Material.Metal, Enum.PartType.Cylinder)
	add(V(1, 3.9, 3.9), CF(x, -1, 6) * CFrame.Angles(0, math.pi / 2, 0), BRONZE, Enum.Material.Metal, Enum.PartType.Cylinder)
	add(V(math.abs(x) - 4, 0.8, 1.6), V(x * 0.72, -1, 9), BRONZE, Enum.Material.Metal)
	for index = 0, 1 do
		add(V(0.9, 9.5, 0.3), CF(x, -1, 14), BRONZE, Enum.Material.Metal)
		blades[#parts] = index * math.pi / 2
	end
end
local lamp = add(V(1.6, 1.6, 1.6), V(0, -5, -20), GLOW, Enum.Material.Neon, Enum.PartType.Ball)
local light = Instance.new("SpotLight")
light.Color = Color3.fromRGB(255, 214, 160)
light.Face = Enum.NormalId.Bottom
light.Range = 60
light.Brightness = 1.5
light.Angle = 40
light.Parent = lamp

local offset = workspace:GetServerTimeNow() - os.clock()
local frames = table.create(#parts)

local function place(share)
	local angle = share * math.pi * 2
	return CENTER + V(math.cos(angle) * RADIUS.X, math.sin(angle * 3) * 9, math.sin(angle) * RADIUS.Y)
end

RunService.PreRender:Connect(function()
	local shown = (Players.LocalPlayer:GetAttribute("Quality") or 3) > 1
	folder.Parent = shown and workspace or nil
	if not shown then
		return
	end
	local now = os.clock() + offset
	local share = now / LAP_SECONDS % 1
	local here, ahead = place(share), place(share + 0.004)
	-- It leans a little into the turn and sways on the wind.
	local body = CFrame.lookAt(here, ahead) * CFrame.Angles(math.sin(now * 0.4) * 0.015, 0, 0.06 + math.sin(now * 0.55) * 0.02)
	for index, rest in ipairs(offsets) do
		local spin = blades[index]
		frames[index] = body * (spin and rest * CFrame.Angles(0, 0, spin + now * PROPELLER) or rest)
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end)
