-- Smooth pieces used around the plaza: columns, gas lanterns, signs, ropes,
-- turning gears, floor stars. Flat pieces face along their frame's LookVector.

local CollectionService = game:GetService("CollectionService")

local Finish = require(script.Parent.Finish)
local Shapes = require(script.Parent.SmoothShapes)
local Steampunk = require(script.Parent.Steampunk)

local Fixtures = {}

local V = Vector3.new
local CF = CFrame.new
local rgb = Color3.fromRGB

Fixtures.Colors = {
	Gold = rgb(255, 208, 110), Cyan = rgb(120, 228, 255), Pale = rgb(214, 224, 236),
	Purple = rgb(214, 160, 255), Navy = rgb(26, 32, 54),
}
local GOLD = Fixtures.Colors.Gold

local function angles(x, y, z)
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

local function model(map, name)
	local object = Instance.new("Model")
	object.Name = name
	object.Parent = map
	return object
end

-- Decoration that nobody should bump into.
local function loose(part)
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	return part
end

local function tint(part, color, material)
	part.Color = color
	if material then
		part.Material = material
	end
	return part
end

local function ball(parent, name, diameter, frame, look)
	return Finish.Part(parent, name, Vector3.one * diameter, frame, look, Enum.PartType.Ball)
end

-- An invisible plate that carries text or a small layout.
local function canvas(parent, width, height, frame, sides)
	local plate = loose(Finish.Part(parent, "TextPlate", V(width, height, 0.05), frame, "Screen"))
	plate.Transparency = 1
	plate.CastShadow = false
	local list = {}
	for _, face in ipairs(sides or { Enum.NormalId.Front }) do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "SignText"
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 60
		gui.LightInfluence = 0.1
		gui.MaxDistance = 320
		gui.Parent = plate
		table.insert(list, gui)
	end
	return list
end

local function text(parent, words, color, x, y, width, height)
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(x or 0.5, y or 0.5)
	label.Size = UDim2.fromScale(width or 0.94, height or 0.8)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = words
	label.Parent = parent
	return label
end


-- A turned column on a round foot.
local function column(parent, foot, height, radius, look)
	Shapes.Disc(parent, "ColumnFoot", radius * 1.75, radius * 0.7, foot, "Block")
	Shapes.Torus(parent, "ColumnRoll", radius * 1.3, radius * 0.5, foot * CF(0, radius * 0.9, 0), "Brass")
	Shapes.Disc(parent, "ColumnShaft", radius, height - radius * 1.4, foot * CF(0, radius * 0.7, 0), look or "Iron")
	Shapes.Torus(parent, "ColumnBand", radius * 1.02, radius * 0.24, foot * CF(0, height * 0.3, 0), "Copper")
	Shapes.Torus(parent, "ColumnRoll", radius * 1.12, radius * 0.4, foot * CF(0, height - radius * 0.95, 0), "Brass")
	Shapes.Disc(parent, "ColumnHead", radius * 1.55, radius * 0.7, foot * CF(0, height - radius * 0.7, 0), "Brass")
end

-- A round gas lantern standing on `foot`.
local function lantern(parent, foot, size, range)
	Shapes.Disc(parent, "LanternDish", size * 0.62, size * 0.16, foot, "Brass")
	local glass = Shapes.Disc(parent, "LanternGlass", size * 0.4, size, foot * CF(0, size * 0.16, 0), "Lamp")
	glass.CastShadow = false
	for index = 0, 3 do
		local at = foot * angles(0, 45 + index * 90, 0) * CF(0, size * 0.66, size * 0.47)
		loose(Finish.Part(parent, "LanternBar", V(size * 0.09, size, size * 0.09), at, "Iron"))
	end
	Shapes.Dome(parent, "LanternCap", size * 0.66, size * 0.42, foot * CF(0, size * 1.16, 0), "Copper")
	ball(parent, "LanternTip", size * 0.22, foot * CF(0, size * 1.64, 0), "Brass")
	-- The light sits in the middle of the glass, not at its foot.
	local source = Instance.new("Attachment")
	source.Position = glass.CFrame:PointToObjectSpace((foot * CF(0, size * 0.66, 0)).Position)
	source.Parent = glass
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 190, 110)
	light.Range = range or 15
	light.Brightness = 0.8
	light.Parent = source
	CollectionService:AddTag(light, "Decor")
end

local function bollard(parent, foot)
	Shapes.Disc(parent, "BollardFoot", 0.62, 0.3, foot, "Block")
	Shapes.Torus(parent, "BollardRoll", 0.42, 0.2, foot * CF(0, 0.38, 0), "Brass")
	Shapes.Disc(parent, "BollardPost", 0.27, 2.3, foot * CF(0, 0.3, 0), "Iron")
	Shapes.Torus(parent, "BollardRoll", 0.29, 0.14, foot * CF(0, 1.9, 0), "Brass")
	lantern(parent, foot * CF(0, 2.6, 0), 0.8, 13)
end

-- A rope that sags between two points.
local function rope(parent, from, to, sag)
	local last = from
	for index = 1, 8 do
		local share = index / 8
		local at = from:Lerp(to, share) - V(0, sag * 4 * share * (1 - share), 0)
		loose(tint(Finish.Rod(parent, "Rope", 0.09, last, at, "Copper"), rgb(122, 40, 38), Enum.Material.Fabric))
		if index < 8 then
			loose(tint(ball(parent, "RopeKnot", 0.18, CF(at), "Copper"), rgb(122, 40, 38), Enum.Material.Fabric))
		end
		last = at
	end
end

local function turningGear(parent, name, radius, thick, frame, look, speed, teeth, windows)
	local wheel = Shapes.Gear(parent, name, radius, thick, frame, look, teeth, windows)
	Steampunk.Turning(wheel, frame.Position, frame.LookVector, speed)
	Shapes.Disc(parent, "GearHub", radius * 0.2, thick * 1.5, frame * angles(90, 0, 0) * CF(0, -thick * 0.75, 0), "Iron")
	return wheel
end

-- A star of flat diamonds in the floor.
local function compass(parent, frame, long, short)
	for _, ray in ipairs({ { 45, short, "Copper", 0 }, { 135, short, "Copper", 0.01 }, { 0, long, "Brass", 0.03 }, { 90, long, "Brass", 0.04 } }) do
		Shapes.Diamond(parent, "CompassRay", ray[2] * 0.2, ray[2] * 2, 0.06, frame * angles(0, ray[1], 0) * CF(0, ray[4], 0), ray[3])
	end
end

-- A rounded sign with a brass edge. `frame` is its middle.
local function marquee(parent, words, width, height, frame, bothSides)
	Shapes.Plate(parent, "MarqueeEdge", width, height, 0.5, height * 0.3, frame, "Brass")
	Shapes.Plate(parent, "MarqueeBoard", width - 0.44, height - 0.44, 0.68, height * 0.3 - 0.16, frame, "Screen")
	for _, gui in ipairs(canvas(parent, width - 1.4, height - 0.7, frame * CF(0, 0, -0.36))) do
		text(gui, words, GOLD)
	end
	if bothSides then
		for _, gui in ipairs(canvas(parent, width - 1.4, height - 0.7, frame * angles(0, 180, 0) * CF(0, 0, -0.36))) do
			text(gui, words, GOLD)
		end
	end
	for _, x in ipairs({ -1, 1 }) do
		ball(parent, "MarqueeRivet", 0.26, frame * CF(x * (width / 2 - 0.52), 0, -0.3), "Brass")
	end
end

-- A sign on two columns with lanterns. `foot` is the ground below its middle.
local function standingSign(parent, words, foot)
	for _, x in ipairs({ -8.2, 8.2 }) do
		column(parent, foot * CF(x, 0, 0), 10, 0.42, "Iron")
		lantern(parent, foot * CF(x, 10, 0), 0.85, 13)
	end
	marquee(parent, words, 14.4, 2.9, foot * CF(0, 7.9, 0), true)
	Finish.Rod(parent, "SignRod", 0.16, (foot * CF(-8.2, 6.1, 0)).Position, (foot * CF(8.2, 6.1, 0)).Position, "Copper")
end

Fixtures.Angles = angles
Fixtures.Model = model
Fixtures.Loose = loose
Fixtures.Tint = tint
Fixtures.Ball = ball
Fixtures.Canvas = canvas
Fixtures.Text = text
Fixtures.Column = column
Fixtures.Lantern = lantern
Fixtures.Bollard = bollard
Fixtures.Rope = rope
Fixtures.TurningGear = turningGear
Fixtures.Compass = compass
Fixtures.Marquee = marquee
Fixtures.StandingSign = standingSign

return Fixtures
