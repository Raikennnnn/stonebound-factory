-- Gives the imported map and lot real materials: slate, brass, copper, iron
-- and wood instead of one flat paint. FinishList says what each piece was
-- meant to be; this module says what that looks like.

local CollectionService = game:GetService("CollectionService")
local FinishList = require(script.Parent.FinishList)

local Finish = {}

local M = Enum.Material
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

Finish.Looks = {
	Brass = { Color = rgb(158, 112, 52), Material = M.Metal, Reflectance = 0.06 },
	Copper = { Color = rgb(150, 82, 52), Material = M.Metal, Reflectance = 0.06 },
	Iron = { Color = rgb(66, 68, 76), Material = M.Metal },
	Block = { Color = rgb(82, 83, 90), Material = M.Slate },
	Floor = { Color = rgb(88, 88, 94), Material = M.Slate },
	Paver = { Color = rgb(98, 97, 101), Material = M.Slate },
	Stone = { Color = rgb(90, 90, 96), Material = M.Slate },
	Dark = { Color = rgb(60, 60, 68), Material = M.Slate },
	Rock = { Color = rgb(94, 92, 98), Material = M.Rock },
	Wood = { Color = rgb(122, 78, 46), Material = M.WoodPlanks },
	Grass = { Color = rgb(78, 104, 52), Material = M.Grass },
	Leaves = { Color = rgb(64, 98, 54), Material = M.LeafyGrass },
	Lamp = { Color = rgb(214, 104, 34), Material = M.Neon },
	Cyan = { Color = rgb(74, 128, 124), Material = M.Glass, Reflectance = 0.08 },
	-- The few things that really should shine: active pedestals and their lamps.
	Glow = { Color = rgb(46, 138, 150), Material = M.Neon },
	Purple = { Color = rgb(104, 78, 130), Material = M.Glass, Reflectance = 0.08 },
	Pink = { Color = rgb(136, 84, 118), Material = M.Glass, Reflectance = 0.08 },
	Violet = { Color = rgb(78, 62, 112), Material = M.Slate },
	Green = { Color = rgb(62, 104, 84), Material = M.Fabric },
	Gold = { Color = rgb(166, 120, 58), Material = M.Fabric },
	Ivory = { Color = rgb(228, 222, 208), Material = M.SmoothPlastic },
	Screen = { Color = rgb(22, 26, 36), Material = M.SmoothPlastic },
	Water = { Color = rgb(92, 190, 236), Material = M.Glass, Reflectance = 0.1 },
}

-- Iron pieces that are masonry, not metal.
local MASONRY = { "wall_", "plinth", "plaza_seam", "_foot$", "pylon", "stairs", "step", "_bed", "stack_body", "foundation" }

local byName = {}
for look, names in pairs(FinishList) do
	for name in string.gmatch(names, "%S+") do
		byName[name] = look
	end
end

local function lookFor(name)
	local stem = string.gsub(name, "%d+$", "")
	local look = byName[stem]
	if string.find(stem, "text_plane") then
		return "Screen"
	end
	if look == "Iron" then
		for _, pattern in ipairs(MASONRY) do
			if string.find(stem, pattern) then
				return "Block"
			end
		end
	elseif look == "Grass" and string.find(stem, "canopy") then
		return "Leaves"
	end
	return look
end

function Finish.Set(part, lookName)
	local look = Finish.Looks[lookName]
	if part:IsA("MeshPart") then
		part.TextureID = ""
	end
	part.Color = look.Color
	part.Material = look.Material
	part.Reflectance = look.Reflectance or 0
end

-- Finishes every known piece inside `container`. Returns how many.
function Finish.Apply(container)
	local count = 0
	for _, part in ipairs(container:GetDescendants()) do
		if part:IsA("MeshPart") and not part:GetAttribute("Machine") then
			local look = lookFor(part.Name)
			if look then
				Finish.Set(part, look)
				count += 1
			end
		end
	end
	return count
end

-- Bolts, teeth and floor inlays: nobody sees their shadows, but drawing them
-- cost more than the rest of the picture.
function Finish.DropSmallShadows(container)
	for _, part in ipairs(container:GetDescendants()) do
		if part:IsA("BasePart") and (part.Size.Magnitude < 4 or part.Size.Y < 0.4) then
			part.CastShadow = false
		end
	end
end

-- A plain anchored part, for everything that is built in code.
function Finish.Part(parent, name, size, cframe, lookName, shape)
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape or Enum.PartType.Block
	part.Size = size
	part.CFrame = cframe
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	Finish.Set(part, lookName)
	part.Parent = parent
	return part
end

-- An upright cylinder.
function Finish.Column(parent, name, radius, height, position, lookName)
	return Finish.Part(parent, name, Vector3.new(height, radius * 2, radius * 2), CFrame.new(position) * CFrame.Angles(0, 0, math.pi / 2), lookName, Enum.PartType.Cylinder)
end

-- A rod between two points.
function Finish.Rod(parent, name, radius, from, to, lookName)
	local length = (to - from).Magnitude
	local up = math.abs((to - from).Unit.Y) > 0.99 and Vector3.xAxis or Vector3.yAxis
	return Finish.Part(parent, name, Vector3.new(length, radius * 2, radius * 2), CFrame.lookAt((from + to) / 2, to, up) * CFrame.Angles(0, math.pi / 2, 0), lookName, Enum.PartType.Cylinder)
end

-- Puts a square lantern where the model had a round lamp, and keeps the light.
function Finish.SquareLamp(orb)
	local size = math.clamp(orb.Size.Y * 0.62, 0.7, 1.6)
	local foot = orb.Position - Vector3.new(0, orb.Size.Y / 2, 0)
	local glass = Finish.Part(orb.Parent, orb.Name, Vector3.new(size * 0.8, size, size * 0.8), CFrame.new(foot + Vector3.new(0, size / 2, 0)), "Lamp")
	local cap = Finish.Part(orb.Parent, "LampCap", Vector3.new(size * 1.2, size * 0.2, size * 1.2), CFrame.new(foot + Vector3.new(0, size * 1.08, 0)), "Brass")
	Finish.Part(orb.Parent, "LampCapTop", Vector3.new(size * 0.7, size * 0.2, size * 0.7), cap.CFrame + Vector3.new(0, size * 0.2, 0), "Brass")
	for _, child in ipairs(orb:GetChildren()) do
		if child:IsA("Light") then
			child.Parent = glass
		end
	end
	orb:Destroy()
	return glass
end

-- A slim post with a small lantern, used all over the map.
function Finish.Lantern(parent, base, height)
	Finish.Part(parent, "LanternFoot", Vector3.new(1.1, 0.5, 1.1), CFrame.new(base + Vector3.new(0, 0.25, 0)), "Block")
	Finish.Part(parent, "LanternPost", Vector3.new(0.42, height, 0.42), CFrame.new(base + Vector3.new(0, height / 2, 0)), "Iron")
	Finish.Part(parent, "LanternBand", Vector3.new(0.62, 0.16, 0.62), CFrame.new(base + Vector3.new(0, height * 0.72, 0)), "Brass")
	local top = base + Vector3.new(0, height, 0)
	Finish.Part(parent, "LanternDish", Vector3.new(0.95, 0.16, 0.95), CFrame.new(top), "Brass")
	local glass = Finish.Part(parent, "LanternGlass", Vector3.new(0.6, 0.8, 0.6), CFrame.new(top + Vector3.new(0, 0.48, 0)), "Lamp")
	Finish.Part(parent, "LanternCap", Vector3.new(0.95, 0.2, 0.95), CFrame.new(top + Vector3.new(0, 0.98, 0)), "Brass")
	Finish.Part(parent, "LanternTip", Vector3.new(0.4, 0.24, 0.4), CFrame.new(top + Vector3.new(0, 1.2, 0)), "Brass")
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 190, 110)
	light.Range = 15
	light.Brightness = 0.8
	light.Parent = glass
	CollectionService:AddTag(light, "Decor")
	return glass
end

return Finish
