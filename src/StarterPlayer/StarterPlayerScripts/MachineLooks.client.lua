-- Shows the stones on the machines they are placed in. Every place belongs to
-- one section of its machine: the stone sits there in a brass socket, the
-- section takes on its material and colors, its shape grows out of the metal
-- and its aura floats around it. Some elements combine into an extra effect
-- for the whole machine.
--
-- The server (MaterialService) publishes the stones on each lot as "Stones",
-- "Sunstone:Gold,,CoalChunk:None,,,": three places of the Extractor, then three
-- of the Refinery. What each stone does is in Shared/StoneThemes.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local StoneThemes = require(ReplicatedStorage.Shared.StoneThemes)
local LotSpace = require(ReplicatedStorage.Shared.LotSpace)
local StoneIcon = require(script.Parent:WaitForChild("UI"):WaitForChild("StoneIcon"))

local player = Players.LocalPlayer

local BRASS = Color3.fromRGB(158, 112, 52)
local DARK = Color3.fromRGB(40, 40, 48)
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new()
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local VIEW_DISTANCE = 190
local TAU = 2 * math.pi

local M = Enum.Material
local V = Vector3.new
local CF = CFrame.new
local function turn(x, y, z)
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- The material a section turns into.
local MATERIALS = {
	Stone = M.Cobblestone, Water = M.Marble, Fire = M.Basalt, Gear = M.DiamondPlate, Crystal = M.Glacier,
	Ice = M.Ice, Storm = M.CorrodedMetal, Nature = M.Wood, Rune = M.Slate, Star = M.Foil, Void = M.Basalt, Holy = M.Marble,
}

-- The sections. Every position is measured from the middle of the anchor part;
-- -Z is the side players look at.
--   Body, Trim: name patterns of the parts that change (within Reach studs)
--   Socket: where the stone sits
--   Tops, Sides, Feet: where things grow. Hang: ends of the edge icicles hang from
local SECTIONS = {
	{ -- Extractor 1: the drill tower
		Anchor = "frame_deck", Reach = 8, Scale = 1, Middle = V(0, -5, 0), Box = V(12, 16, 12),
		Body = { "^frame_leg%d*$", "^frame_brace", "^frame_cross", "^frame_deck%d*$" },
		Trim = { "^frame_deck_", "^frame_foot", "^frame_leg_collar" },
		Socket = V(0, -7, -5.4),
		Tops = { V(-5.3, 0.7, -5.2), V(5.3, 0.7, -5.2), V(5.3, 0.7, 4.6) },
		Sides = { V(5.1, -5, -4.6), V(-5.1, -9.5, -4.8) },
		Feet = { V(5.4, -14.8, -6), V(-5.2, -14.8, -6.2) },
		Hang = { V(-5.4, -0.7, -5.5), V(5.4, -0.7, -5.5) },
	},
	{ -- Extractor 2: the gear house, with the stone in the flywheel's hub
		Anchor = "house_roof", Reach = 7, Scale = 0.95, Middle = V(0, -7, 0), Box = V(12, 14, 11),
		Body = { "^house_side", "^house_back", "^house_post", "^house_roof", "^house_floor" },
		Trim = { "^house_corner", "^house_foot", "^house_lintel", "^flywheel_rim", "^flywheel_spoke", "^flywheel_hub" },
		Socket = V(-0.9, -7.2, -4.6),
		Tops = { V(-4.9, 0.3, -4.2), V(4.9, 0.3, -4.2), V(4.9, 0.3, 4) },
		Sides = { V(-5.5, -6, -4.6), V(5.5, -9, -4.6) },
		Feet = { V(-4.4, -17.9, -5.2), V(4.4, -17.9, -5.2) },
		Hang = { V(-5.4, -12.6, -4.6), V(5.4, -12.6, -4.6) },
	},
	{ -- Extractor 3: the sorting bin
		Anchor = "bin_rim", Reach = 9, Scale = 0.9, Middle = V(0, -8, 0), Box = V(11, 16, 11),
		Body = { "^bin_body", "^bin_post%d*$", "^bin_brace", "^bin_chute%d*$", "^bin_chute_cheek" },
		Trim = { "^bin_rim", "^bin_strap", "^bin_post_collar", "^bin_foot", "^bin_gate", "^bin_chute_lip" },
		Socket = V(0, -8.1, -3.9),
		Tops = { V(-5, 0.3, -4.9), V(5, 0.3, -4.9), V(-5, 0.3, 4.6) },
		Sides = { V(4.2, -6.6, -3.8), V(-4.2, -11, -3.8) },
		Feet = { V(4, -19.2, -4.6), V(-4, -19.2, -4.6) },
		Hang = { V(-4.6, -0.7, -4.7), V(4.6, -0.7, -4.7) },
	},
	{ -- Refinery 1: the crusher
		Anchor = "crusher_cap", Reach = 8, Scale = 0.72, Middle = V(0, -4, 0), Box = V(6, 12, 7),
		Body = { "^crusher_housing", "^crusher_corner", "^crusher_leg", "^crusher_chute", "^crusher_discharge", "^intake_post%d*$", "^intake_brace", "^intake_funnel" },
		Trim = { "^crusher_cap", "^crusher_sill", "^crusher_foot", "^crusher_inlet", "^intake_rim", "^intake_strap", "^intake_foot", "^intake_post_collar", "^intake_throat" },
		Socket = V(0.9, -5, -4.8),
		Tops = { V(-2.4, 0.4, -2.7), V(2.4, 0.4, -2.7), V(2.4, 0.4, 2.7) },
		Sides = { V(2.7, -2.6, -2.6), V(-2.6, -6.5, -2.8) },
		Feet = { V(1.6, -11.1, -3.4), V(-1.8, -11.1, -3.2) },
		Hang = { V(-2.4, -4.8, -3), V(2.4, -4.8, -3) },
	},
	{ -- Refinery 2: the boiler
		Anchor = "boiler_drum", Reach = 8, Scale = 0.85, Middle = V(0, 2, 0), Box = V(10, 14, 10),
		Body = { "^boiler_drum", "^boiler_dome", "^boiler_plinth%d*$", "^chimney%d*$" },
		Trim = { "^boiler_band", "^boiler_strap", "^boiler_plinth_", "^chimney_cap" },
		Socket = V(0, 2.6, -4.9),
		Tops = { V(-2.9, 6.6, -2.2), V(2.9, 6.6, -2.2), V(3.2, 6.4, 1.8) },
		Sides = { V(-4.3, 1.6, -1.6), V(4.3, 2.6, -1.6) },
		Feet = { V(-4.7, -3.6, -5), V(4.7, -3.6, -5) },
		Hang = { V(-3, 2.7, -3.7), V(3, 2.7, -3.7) },
	},
	{ -- Refinery 3: the steam engine, with the stone in the flywheel's hub
		Anchor = "flywheel_hub2", Reach = 13, Scale = 0.72, Middle = V(4, 0, 0), Box = V(14, 8, 6),
		Body = { "^engine_bed%d*$", "^engine_bed_post", "^steam_cylinder", "^flywheel_tyre" },
		Trim = { "^engine_bed_trim", "^flywheel_rim", "^flywheel_spoke", "^flywheel_hub", "^refinery_gear_" },
		Socket = V(0, 0, -1.4),
		Tops = { V(3.4, -1.6, -1.8), V(11.2, -1.6, -1.8), V(11.2, -1.6, 1.8) },
		Sides = { V(-3.3, -1.4, -0.9), V(11.8, -2.6, -1.4) },
		Feet = { V(-1.4, -5.3, -2.4), V(11.2, -5.3, -2.4) },
		Hang = { V(2, -2.2, -2.3), V(11.4, -2.2, -2.3) },
	},
}
-- Middle of each machine for combined effects, from its first section's anchor.
local MACHINE_CENTERS = {
	Extractor = { Offset = V(-13, -5, 0), Width = 40, Height = 20, Depth = 13, Scale = 1 },
	Refinery = { Offset = V(-8, -2, -2), Width = 24, Height = 17, Depth = 12, Scale = 0.75 },
}

local folder = Instance.new("Folder")
folder.Name = "MachineLooks"
folder.Parent = workspace

local function quality()
	return player:GetAttribute("Quality") or 3
end

---------------------------------------------------------------------------
-- A group holds everything one stone (or combination) adds to a machine. All
-- its positions are in the design of the lot; Space turns them to the world.

local Group = {}
Group.__index = Group

local function newGroup(space, origin, theme, scale)
	local holder = Instance.new("Folder")
	holder.Parent = folder
	return setmetatable({
		Holder = holder, Space = space, Origin = origin, Theme = theme, Scale = scale, Movers = {}, Updates = {}, Random = Random.new(7),
		Rich = quality() > 1,
	}, Group)
end

function Group:Part(size, frame, color, material, shape)
	local part = Instance.new(shape == "Corner" and "CornerWedgePart" or "Part")
	if shape and shape ~= "Corner" then
		part.Shape = Enum.PartType[shape]
	end
	part.Size = size
	part.CFrame = self.Space * frame
	part.Color = color
	part.Material = material or M.Metal
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = size.Magnitude > 2.5
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Parent = self.Holder
	return part
end

-- Everything added by `build` turns, swings or floats around `pivot`.
--   motion(time) returns the CFrame between the pivot and the pieces.
-- The pieces are welded to one invisible part and only that part is moved.
-- Moving hundreds of loose pieces every frame made the game stutter.
function Group:Moving(pivot, motion, build)
	local before = #self.Holder:GetChildren()
	build()
	local world = self.Space * pivot
	local root = Instance.new("Part")
	root.Name = "Pivot"
	root.Size = Vector3.one * 0.1
	root.CFrame = world
	root.Transparency = 1
	root.Anchored = true
	root.CastShadow = false
	root.CanCollide, root.CanTouch, root.CanQuery = false, false, false
	for index, part in ipairs(self.Holder:GetChildren()) do
		if index > before and part:IsA("BasePart") then
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1 = root, part
			weld.C0 = world:ToObjectSpace(part.CFrame)
			weld.Parent = part
			part.Massless = true
			part.Anchored = false
		end
	end
	root.Parent = self.Holder
	local mover = { Root = root, Pivot = world, Motion = motion }
	table.insert(self.Movers, mover)
end

-- A disc or ring lying flat on the frame's up side.
function Group:Disc(diameter, height, frame, color, material)
	return self:Part(V(height, diameter, diameter), frame * turn(0, 0, 90), color, material, "Cylinder")
end

function Group:Ring(radius, thickness, segments, frame, color, material)
	for index = 1, segments do
		self:Part(V(TAU * radius / segments * 1.05, thickness, thickness), frame * CFrame.Angles(0, index * TAU / segments, 0) * CF(0, 0, radius), color, material)
	end
end

-- Stands on `base`, pointing along its up side.
function Group:Crystal(base, width, height, color, material)
	local shaft, tip = height * 0.6, height * 0.4
	self:Part(V(width, shaft, width), base * CF(0, shaft / 2, 0), color, material)
	for quarter = 0, 3 do
		self:Part(V(width / 2, tip, width / 2), base * CF(0, shaft + tip / 2, 0) * turn(0, quarter * 90, 0) * CF(-width / 4, 0, width / 4),
			color:Lerp(WHITE, quarter * 0.1), material, "Corner")
	end
end

-- A gear facing along the frame's up side.
function Group:Gear(diameter, height, frame, color, teeth)
	self:Disc(diameter, height, frame, color)
	self:Disc(diameter * 0.62, height * 1.25, frame, color:Lerp(BLACK, 0.5))
	self:Disc(diameter * 0.26, height * 1.6, frame, color)
	for index = 1, teeth do
		self:Part(V(diameter * 0.16, height, diameter * 0.2), frame * CFrame.Angles(0, index * TAU / teeth, 0) * CF(0, 0, diameter * 0.55), color)
	end
end

function Group:Emitter(part, props)
	local emitter = Instance.new("ParticleEmitter")
	for key, value in pairs(props) do
		emitter[key] = value
	end
	emitter.Parent = part
	CollectionService:AddTag(emitter, "Decor")
	return emitter
end

function Group:Zone(position, size)
	local zone = self:Part(size, CF(position), WHITE)
	zone.Transparency = 1
	zone.CastShadow = false
	return zone
end

function Group:Light(part, color, range)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = 0.7
	light.Parent = part
	CollectionService:AddTag(light, "Decor")
end

function Group:Destroy()
	self.Holder:Destroy()
end

local function spin(speed, phase)
	return function(t)
		return CFrame.Angles(0, t * speed + (phase or 0), 0)
	end
end

local function float(height, speed, phase)
	return function(t)
		return CF(0, math.sin(t * 1.4 + phase) * height, 0) * CFrame.Angles(0, t * speed + phase, 0)
	end
end

---------------------------------------------------------------------------
-- Growths: grow(group, section, color, accent)
-- group.Origin is the anchor; k is the size for this section and stone.

local GROWTHS = {}

local function each(group, points, action)
	for index, point in ipairs(points) do
		if group.Rich or index <= 1 then
			-- Outward from the middle of the section, so things lean away from it.
			action(CF(group.Origin + point), index, point.X >= 0 and 1 or -1)
		end
	end
end

-- Faces the players: up side of the frame points to -Z.
local function front(frame)
	return frame * turn(-90, 0, 0)
end

function GROWTHS.Boulders(group, section, color, accent)
	local function pile(frame, index, side)
		for number = 1, 4 do
			local size = (1.9 - number * 0.3) * group.Scale
			local angle = number * 2.2 + index
			group:Part(V(size, size * 0.8, size * 0.9), frame * CF(math.cos(angle) * size * 0.6, size * 0.25, math.sin(angle) * size * 0.5) * turn(number * 37, number * 71 + index * 20, number * 23 * side),
				color:Lerp(number % 2 == 0 and accent or BLACK, 0.22), M.Slate)
		end
	end
	each(group, section.Tops, pile)
	each(group, section.Feet, pile)
end

function GROWTHS.Slabs(group, section, color, accent)
	local function stack(frame, index, side)
		for number = 1, 5 do
			local k = group.Scale
			group:Part(V((2.6 - number * 0.3) * k, 0.34 * k, (2.1 - number * 0.22) * k), frame * CF(0, number * 0.36 * k, 0) * turn(0, number * 19 * side + index * 30, 4 * side),
				number % 2 == 0 and accent or color, number % 2 == 0 and M.Metal or M.Slate)
		end
	end
	each(group, section.Tops, stack)
	each(group, section.Feet, stack)
end

function GROWTHS.Pearls(group, section, color, accent)
	local function shell(frame, index, side)
		local k = group.Scale
		-- An open shell holding a pearl.
		for number = -2, 2 do
			group:Part(V(0.5, 1.9 - math.abs(number) * 0.2, 0.22) * k, frame * CF(0, 0, 0.3 * k) * turn(18, 0, number * 24) * CF(0, 0.95 * k, 0), number % 2 == 0 and color or color:Lerp(accent, 0.4), M.Marble)
		end
		group:Part(V(1, 1, 1) * 0.95 * k, frame * CF(0, 0.6 * k, -0.35 * k), accent, M.Glass, "Ball").Reflectance = 0.25
		group:Part(V(1, 1, 1) * 0.5 * k, frame * CF(side * 0.95 * k, 0.25 * k, -0.4 * k), color, M.Marble, "Ball")
	end
	each(group, section.Tops, shell)
	each(group, section.Sides, shell)
	each(group, section.Feet, shell)
end

function GROWTHS.Lava(group, section, color, accent)
	local function vent(frame, index, side)
		local k = group.Scale
		for number = 0, 4 do
			group:Part(V(0.9, 1.3 + number % 2 * 0.5, 0.8) * k, frame * turn(0, number * 72, 0) * CF(0, 0.4 * k, 0.75 * k) * turn(-18, 0, 0), color:Lerp(BLACK, 0.45), M.CrackedLava)
		end
		local pool = group:Part(V(0.9, 1.1, 0.9) * k, frame * CF(0, 0.45 * k, 0), accent, M.Neon, "Ball")
		if index == 1 then
			group:Light(pool, accent, 9)
		end
		-- A crack of heat running down from it
		group:Part(V(0.14 * k, 1.7 * k, 0.14 * k), frame * CF(-side * 0.9 * k, -0.5 * k, -0.4 * k) * turn(0, 0, 26 * side), accent, M.Neon)
	end
	each(group, section.Tops, vent)
	each(group, section.Feet, vent)
end

function GROWTHS.Horns(group, section, color, accent)
	local function horn(frame, index, side)
		local k = group.Scale
		local bend = frame * turn(0, 0, -34 * side)
		for number = 1, 6 do
			local length = 0.78 * k
			local width = (1.1 - number * 0.15) * k
			group:Part(V(length, width, width), bend * CF(0, length / 2, 0) * turn(0, 0, 90), number > 4 and accent or color:Lerp(accent, number * 0.06), M.Metal, "Cylinder")
			bend *= CF(0, length * 0.86, 0) * turn(0, 0, 15 * side)
		end
		group:Disc(1.5 * k, 0.4 * k, frame * turn(0, 0, -34 * side), accent)
	end
	each(group, section.Tops, horn)
	each(group, section.Sides, horn)
end

function GROWTHS.Gears(group, section, color, accent)
	local function cog(frame, index, side)
		local k = group.Scale * (index % 2 == 0 and 0.8 or 1)
		local pivot = front(frame * CF(side * 0.3, 0.9 * k, -0.5))
		group:Moving(pivot, spin(0.9 * side / k), function()
			group:Gear(2.6 * k, 0.4 * k, pivot, color, 9)
		end)
		local small = front(frame * CF(side * 1.95 * k, 1.9 * k, -0.4))
		group:Moving(small, spin(-1.7 * side / k), function()
			group:Gear(1.4 * k, 0.4 * k, small, accent, 7)
		end)
	end
	each(group, section.Tops, cog)
	each(group, section.Sides, cog)
end

function GROWTHS.Clock(group, section, color, accent)
	local function dial(frame, index, side)
		local k = group.Scale * (index == 1 and 1.15 or 0.85)
		local face = front(frame * CF(0, 1.5 * k, -0.3))
		group:Disc(3.1 * k, 0.4 * k, face, color)
		group:Disc(2.7 * k, 0.5 * k, face, Color3.fromRGB(236, 226, 200), M.Marble)
		for hour = 1, 12 do
			group:Part(V(0.09, 0.56, hour % 3 == 0 and 0.42 or 0.22) * k, face * CFrame.Angles(0, hour * TAU / 12, 0) * CF(0, 0, 1.1 * k), DARK)
		end
		group:Disc(0.4 * k, 0.72 * k, face, accent)
		for _, hand in ipairs({ { 0.95, 1.3 }, { 0.62, 0.16 } }) do
			group:Moving(face, spin(-hand[2], index), function()
				group:Part(V(0.15, 0.62, hand[1]) * k, face * CF(0, 0.02, hand[1] * 0.45 * k), DARK)
			end)
		end
	end
	each(group, section.Tops, dial)
	each(group, { section.Sides[1] }, dial)
end

function GROWTHS.Pendulum(group, section, color, accent)
	each(group, section.Tops, function(frame, index, side)
		local k = group.Scale
		local hinge = frame * CF(0, 3.2 * k, -0.7)
		for _, x in ipairs({ -1, 1 }) do
			group:Part(V(0.24, 3.5, 0.24) * k, frame * CF(x * 0.7 * k, 1.65 * k, -0.5) * turn(0, 0, x * 11), color)
		end
		group:Part(V(1.3, 0.35, 0.6) * k, hinge, accent)
		group:Moving(hinge, function(t)
			return CFrame.Angles(0, 0, math.sin(t * 2.2 + index * 1.3) * 0.62)
		end, function()
			group:Part(V(0.14, 2.7, 0.14) * k, hinge * CF(0, -1.35 * k, -0.35 * k), accent)
			group:Disc(1.25 * k, 0.3 * k, front(hinge * CF(0, -2.8 * k, -0.35 * k)), color)
			group:Part(V(0.6, 0.6, 0.6) * k, hinge * CF(0, -2.8 * k, -0.5 * k) * turn(45, 0, 45), accent, M.Glass)
		end)
	end)
	each(group, section.Feet, function(frame)
		group:Part(V(1.3, 0.5, 1.3) * group.Scale, frame, color)
	end)
end

function GROWTHS.Crystals(group, section, color, accent)
	local function cluster(frame, index, side)
		local k = group.Scale
		for number, lean in ipairs({ { 0, 6 * side, 3.1, 0.95 }, { 30, 34 * -side, 2.1, 0.7 }, { -34, 24 * side, 1.9, 0.62 }, { -12, 52 * side, 1.5, 0.5 } }) do
			group:Crystal(frame * turn(lean[1], 0, -lean[2]), lean[4] * k, lean[3] * k, number % 2 == 0 and accent or color, M.Glass)
		end
	end
	each(group, section.Tops, cluster)
	each(group, section.Sides, function(frame, index, side)
		cluster(frame * turn(0, 0, -58 * side), index, side)
	end)
	each(group, { section.Feet[1] }, cluster)
end

function GROWTHS.Prisms(group, section, color, accent)
	each(group, section.Tops, function(frame, index)
		local k = group.Scale
		group:Disc(1.7 * k, 0.35 * k, frame * CF(0, 0.15, 0), color:Lerp(BLACK, 0.5))
		local pivot = frame * CF(0, 1.2 * k, 0)
		group:Moving(pivot, float(0.25, 0.7, index * 2), function()
			group:Crystal(pivot * CF(0, 1.1 * k, 0), 1.15 * k, 2.1 * k, color, M.Glass)
			group:Crystal(pivot * CF(0, 1.1 * k, 0) * turn(180, 0, 0), 1.15 * k, 1.3 * k, accent, M.Glass)
		end)
	end)
	each(group, section.Feet, function(frame, index, side)
		group:Crystal(frame * turn(0, 0, -20 * side), 0.9 * group.Scale, 2.4 * group.Scale, accent, M.Glass)
	end)
end

function GROWTHS.Icicles(group, section, color, accent)
	local from, to = group.Origin + section.Hang[1], group.Origin + section.Hang[2]
	local count = group.Rich and 11 or 5
	for index = 0, count - 1 do
		local length = (1 + (index * 7 % 5) * 0.42) * group.Scale
		group:Crystal(CF(from:Lerp(to, index / (count - 1))) * turn(180, index * 40, 0), 0.42 * group.Scale, length, index % 2 == 0 and color or accent:Lerp(WHITE, 0.4), M.Ice)
	end
	each(group, section.Tops, function(frame, index, side)
		-- Caps of snow with ice growing through them
		group:Part(V(2.8, 1.1, 2.6) * group.Scale, frame, Color3.fromRGB(236, 244, 252), M.Snow, "Ball")
		group:Crystal(frame * turn(0, 0, -16 * side), 0.7 * group.Scale, 2.5 * group.Scale, color, M.Ice)
		group:Crystal(frame * turn(24, 0, 26 * side), 0.5 * group.Scale, 1.7 * group.Scale, accent, M.Ice)
	end)
	each(group, section.Feet, function(frame)
		group:Part(V(3, 1, 2.6) * group.Scale, frame, Color3.fromRGB(236, 244, 252), M.Snow, "Ball")
	end)
end

-- A jagged bolt that jumps to a new shape a few times a second.
function Group:Bolt(from, to, color, steps, wild)
	local parts = {}
	for index = 1, steps do
		parts[index] = self:Part(V(0.12, 0.12, 1), CF(from), color, M.Neon)
		parts[index].CastShadow = false
	end
	local next = 0
	table.insert(self.Updates, function(t)
		if t < next then
			return
		end
		local shown = self.Random:NextNumber() < 0.55
		next = t + (shown and 0.09 or self.Random:NextNumber(0.15, 0.8))
		local last = from
		for index, part in ipairs(parts) do
			local point = index == steps and to or from:Lerp(to, index / steps) + self.Random:NextUnitVector() * wild
			local length = (point - last).Magnitude
			part.Transparency = shown and 0.1 or 1
			part.Size = V(0.12, 0.12, length)
			part.CFrame = self.Space * CFrame.lookAt(last, point) * CF(0, 0, -length / 2)
			last = point
		end
	end)
end

function GROWTHS.Coils(group, section, color, accent)
	local tips = {}
	each(group, section.Tops, function(frame, index)
		local k = group.Scale
		group:Disc(1.5 * k, 0.5 * k, frame * CF(0, 0.2 * k, 0), color:Lerp(BLACK, 0.4))
		group:Disc(0.5 * k, 3.2 * k, frame * CF(0, 1.7 * k, 0), color)
		for number = 1, 4 do
			group:Disc((1.35 - number * 0.14) * k, 0.2 * k, frame * CF(0, (0.5 + number * 0.55) * k, 0), number % 2 == 0 and accent or BRASS)
		end
		group:Part(V(1, 1, 1) * 1.05 * k, frame * CF(0, 3.6 * k, 0), accent, M.Metal, "Ball")
		tips[index] = (frame * CF(0, 3.6 * k, 0)).Position
	end)
	if tips[2] then
		group:Bolt(tips[1], tips[2], accent:Lerp(WHITE, 0.4), 7, 0.55)
	end
end

function GROWTHS.Roots(group, section, color, accent)
	local bark = Color3.fromRGB(92, 66, 42):Lerp(color, 0.3)
	local function vine(frame, index, side)
		local k = group.Scale
		local at = frame * turn(0, index * 50, 10 * side)
		for number = 1, 9 do
			local length = 0.95 * k
			local width = (0.62 - number * 0.045) * k
			group:Part(V(length, width, width), at * CF(0, length / 2, 0) * turn(0, 0, 90), bark, M.Wood, "Cylinder")
			if number % 2 == 0 then
				group:Part(V(1.1, 0.35, 0.75) * k, at * turn(25, number * 80, 30) * CF(0.55 * k, 0, 0), number % 4 == 0 and accent or color, M.LeafyGrass, "Ball")
			end
			at *= CF(0, length * 0.88, 0) * turn(17 * math.sin(number * 1.1), 14, 17 * math.cos(number * 1.5))
		end
	end
	each(group, section.Feet, vine)
	each(group, section.Sides, vine)
	each(group, section.Tops, function(frame, index)
		local k = group.Scale
		for number = 1, 4 do
			group:Part(V(1.7, 1.1, 1.5) * k * (1.1 - number * 0.13), frame * turn(0, number * 95 + index * 30, 0) * CF(0.7 * k, 0.2 * k + number * 0.12, 0), number % 2 == 0 and accent or color, M.LeafyGrass, "Ball")
		end
	end)
end

function GROWTHS.Runes(group, section, color, accent)
	local function tablet(frame, index, side)
		local k = group.Scale
		local pivot = frame * CF(0, 1.6 * k, -0.2) * turn(0, 0, -7 * side)
		group:Moving(pivot, function(t)
			return CF(0, math.sin(t * 1.2 + index) * 0.16, 0)
		end, function()
			group:Part(V(1.5, 2.5, 0.45) * k, pivot, color, M.Slate)
			group:Part(V(1.05, 0.5, 0.45) * k, pivot * CF(0, 1.45 * k, 0), color:Lerp(BLACK, 0.2), M.Slate)
			-- A different sign on every tablet
			local face = pivot * CF(0, 0, -0.24 * k)
			group:Part(V(0.13, 1.5, 0.05) * k, face, accent, M.Neon)
			group:Part(V(0.13, 0.7, 0.05) * k, face * CF(0.22 * k, 0.45 * k, 0) * turn(0, 0, index % 2 == 0 and 45 or -45), accent, M.Neon)
			group:Part(V(0.13, 0.7, 0.05) * k, face * CF(-0.22 * k, (index - 2) * 0.3 * k, 0) * turn(0, 0, index % 2 == 0 and -45 or 45), accent, M.Neon)
		end)
	end
	each(group, section.Tops, tablet)
	each(group, section.Feet, tablet)
end

function GROWTHS.Planets(group, section, color, accent)
	each(group, section.Tops, function(frame, index)
		local k = group.Scale
		group:Disc(0.35 * k, 1.8 * k, frame * CF(0, 0.9 * k, 0), BRASS)
		group:Disc(1.4 * k, 0.3 * k, frame * CF(0, 0.15, 0), BRASS)
		local pivot = frame * CF(0, 2.6 * k, 0) * turn(18, 0, 14)
		group:Part(V(1, 1, 1) * 1.6 * k, pivot, color, M.Marble, "Ball")
		group:Moving(pivot, spin(0.8, index), function()
			group:Ring(1.35 * k, 0.14 * k, group.Rich and 16 or 8, pivot, accent)
			group:Part(V(1, 1, 1) * 0.5 * k, pivot * CF(1.95 * k, 0, 0), accent, M.Marble, "Ball")
		end)
	end)
	each(group, { section.Sides[1] }, function(frame, _, side)
		-- An orrery arm on the side
		local k = group.Scale
		local pivot = front(frame * CF(side * 0.9 * k, 0, -0.5))
		group:Ring(1.3 * k, 0.16 * k, 14, pivot, BRASS)
		group:Moving(pivot, spin(-0.9), function()
			group:Part(V(1, 1, 1) * 0.7 * k, pivot * CF(1.3 * k, 0, 0), color, M.Marble, "Ball")
			group:Part(V(1, 1, 1) * 0.45 * k, pivot * CF(-1.3 * k, 0, 0), accent, M.Marble, "Ball")
		end)
		group:Part(V(1, 1, 1) * 0.6 * k, pivot, accent, M.Metal, "Ball")
	end)
end

function GROWTHS.Shards(group, section, color, accent)
	local function drift(frame, index, side)
		local k = group.Scale
		for number = 1, 3 do
			local pivot = frame * CF((number - 2) * 0.95 * k, (1.1 + number % 2 * 1.1) * k, -0.3)
			group:Moving(pivot, float(0.3, 0.5 * side, number + index * 2), function()
				group:Crystal(pivot * turn(20 * number, 0, 14), 0.55 * k, 1.25 * k, number == 2 and accent or color, number == 2 and M.Glass or M.Basalt)
				group:Crystal(pivot * turn(20 * number, 0, 14) * turn(180, 0, 0), 0.55 * k, 0.8 * k, color, M.Basalt)
			end)
		end
	end
	each(group, section.Tops, drift)
	each(group, section.Sides, drift)
end

function GROWTHS.Wings(group, section, color, accent)
	for index = 1, 2 do
		local point = section.Tops[index]
		local side = point.X >= section.Middle.X and 1 or -1
		local k = group.Scale
		local root = CF(group.Origin + point) * CF(0, 0.2, 0.4)
		group:Moving(root, function(t)
			-- A slow beat, both sides together
			return CFrame.Angles(0, 0, side * (0.1 + math.sin(t * 1.5) * 0.12))
		end, function()
			group:Part(V(1.2, 0.7, 0.7) * k, root, accent, M.Metal, "Ball")
			for feather = 0, 5 do
				local length = (4.4 - math.abs(feather - 1.4) * 0.62) * k
				local at = root * turn(0, 0, -side * (18 + feather * 17)) * CF(0, length / 2, feather * 0.07)
				group:Part(V(0.62 * k, length, 0.12 * k), at, feather % 2 == 0 and color or color:Lerp(accent, 0.6), M.Metal)
				group:Part(V(0.44 * k, 0.44 * k, 0.12 * k), at * CF(0, length / 2, 0) * turn(0, 0, 45), accent)
			end
		end)
	end
	each(group, section.Feet, function(frame)
		group:Disc(1.7 * group.Scale, 0.5 * group.Scale, frame * CF(0, 0.2, 0), accent)
	end)
end

function GROWTHS.Crown(group, section, color, accent)
	-- A band of spikes along the front and the sides of the top edge.
	local left, right, back = section.Tops[1], section.Tops[2], section.Tops[3]
	local k = group.Scale
	local function row(from, to, count)
		for index = 0, count do
			local point = from:Lerp(to, index / count)
			local tall = index % 2 == 0
			group:Crystal(CF(group.Origin + point), (tall and 0.72 or 0.5) * k, (tall and 2.3 or 1.3) * k, tall and color or accent, M.Metal)
			if tall and group.Rich then
				group:Part(V(1, 1, 1) * 0.4 * k, CF(group.Origin + point) * CF(0, 2.5 * k, 0), accent, M.Glass, "Ball")
			end
		end
		local length = (to - from).Magnitude
		group:Part(V(0.6 * k, 0.5 * k, length + 0.6 * k), CFrame.lookAt(group.Origin + from:Lerp(to, 0.5), group.Origin + to), accent)
	end
	row(left, right, group.Rich and 8 or 4)
	if group.Rich then
		row(right, V(right.X, right.Y, math.abs(back.Z)), 4)
		row(left, V(left.X, left.Y, math.abs(back.Z)), 4)
	end
end

---------------------------------------------------------------------------
-- Auras: aura(group, middle, box, color, accent, socket)

local AURAS = {}

local function particles(props)
	return function(group, middle, box, color, accent)
		local values = {}
		for key, value in pairs(props) do
			values[key] = value
		end
		values.Color = ColorSequence.new(props.From and props.From(color, accent) or accent, props.To and props.To(color, accent) or color)
		values.From, values.To = nil, nil
		group:Emitter(group:Zone(middle, box), values)
	end
end

local fade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.25), NumberSequenceKeypoint.new(1, 1) })
local thin = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.8), NumberSequenceKeypoint.new(1, 1) })

AURAS.Dust = particles({ Texture = SMOKE, Rate = 5, Lifetime = NumberRange.new(2, 4), Speed = NumberRange.new(0.3, 1), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.5, 1.6), Transparency = thin, Acceleration = V(0, -0.6, 0) })
AURAS.Drops = particles({ Texture = SPARKLE, Rate = 14, Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(0, 0.6), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.34, 0.2), Transparency = fade, Acceleration = V(0, -14, 0) })
AURAS.Embers = particles({ Texture = SPARKLE, Rate = 16, Lifetime = NumberRange.new(1.4, 2.8), Speed = NumberRange.new(1.5, 4), SpreadAngle = Vector2.new(25, 25), Size = NumberSequence.new(0.42, 0), LightEmission = 0.8, Acceleration = V(0.5, 1.5, 0), Transparency = fade })
AURAS.Sparkle = particles({ Texture = SPARKLE, Rate = 12, Lifetime = NumberRange.new(0.7, 1.5), Speed = NumberRange.new(0, 0.3), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(1, 0) }), LightEmission = 0.7, RotSpeed = NumberRange.new(-60, 60) })
AURAS.Mist = particles({ Texture = SMOKE, Rate = 6, Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.4, 1.2), SpreadAngle = Vector2.new(60, 60), Size = NumberSequence.new(1.6, 4.2), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.84), NumberSequenceKeypoint.new(1, 1) }), RotSpeed = NumberRange.new(-20, 20) })
AURAS.Frost = particles({ Texture = SPARKLE, Rate = 18, Lifetime = NumberRange.new(2, 4), Speed = NumberRange.new(0.2, 1), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.34), Transparency = fade, Acceleration = V(0.3, -0.9, 0), RotSpeed = NumberRange.new(-90, 90), From = function() return WHITE end })
AURAS.Sparks = particles({ Texture = SPARKLE, Rate = 14, Lifetime = NumberRange.new(0.2, 0.5), Speed = NumberRange.new(6, 14), Drag = 5, SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.4, 0), LightEmission = 1, From = function(_, accent) return accent:Lerp(WHITE, 0.5) end })
AURAS.Leaves = particles({ Texture = SPARKLE, Rate = 8, Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.6, 0.4), Transparency = fade, Acceleration = V(0.7, -1.1, 0), RotSpeed = NumberRange.new(-140, 140) })
AURAS.Smoke = particles({ Texture = SMOKE, Rate = 9, Lifetime = NumberRange.new(1.8, 3.2), Speed = NumberRange.new(0.8, 2.4), SpreadAngle = Vector2.new(40, 40), Size = NumberSequence.new(0.9, 3), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.68), NumberSequenceKeypoint.new(1, 1) }), RotSpeed = NumberRange.new(-40, 40), From = function(color) return color:Lerp(BLACK, 0.4) end, To = function(color, accent) return color:Lerp(accent, 0.3) end })
AURAS.Motes = particles({ Texture = SPARKLE, Rate = 7, Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.2, 0.7), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.95), NumberSequenceKeypoint.new(1, 0) }), LightEmission = 0.5, Transparency = NumberSequence.new(0.3) })

-- A turning halo around the socket
function AURAS.Halo(group, _, _, _, accent, socket)
	local k = group.Scale
	group:Moving(socket, spin(0.7), function()
		for index = 1, group.Rich and 18 or 9 do
			local long = index % 3 == 0
			group:Part(V(0.2, 0.12, long and 0.95 or 0.4) * k, socket * CFrame.Angles(0, index * TAU / (group.Rich and 18 or 9), 0) * CF(0, 0, 2.35 * k), accent, long and M.Neon or M.Metal)
		end
	end)
end

-- Three small satellites circling the socket
function AURAS.Orbit(group, _, _, color, accent, socket)
	local k = group.Scale
	for index = 1, 3 do
		local pivot = socket * CFrame.Angles(0, index * TAU / 3, 0) * turn(index * 17 - 34, 0, 0)
		group:Moving(pivot, spin(1.4 + index * 0.25), function()
			local ball = group:Part(V(1, 1, 1) * 0.55 * k, pivot * CF(0, 0, 2.3 * k), index == 2 and color or accent, M.Metal, "Ball")
			if group.Rich then
				local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
				top.Position, bottom.Position = V(0, 0.14, 0), V(0, -0.14, 0)
				top.Parent, bottom.Parent = ball, ball
				local trail = Instance.new("Trail")
				trail.Attachment0, trail.Attachment1 = top, bottom
				trail.Lifetime = 0.5
				trail.Color = ColorSequence.new(accent)
				trail.Transparency = NumberSequence.new(0.4, 1)
				trail.Parent = ball
			end
		end)
	end
end

-- Written signs circling the whole section
function AURAS.Glyphs(group, middle, box, color, accent)
	local count = group.Rich and 6 or 3
	local pivot = CF(middle)
	local radius = math.max(box.X, box.Z) * 0.62
	group:Moving(pivot, function(t)
		return CF(0, math.sin(t * 0.8) * 0.5, 0) * CFrame.Angles(0, t * 0.45, 0)
	end, function()
		for index = 1, count do
			local at = pivot * CFrame.Angles(0, index * TAU / count, 0) * CF(0, (index % 2 - 0.5) * 1.6, radius)
			group:Part(V(0.95, 1.2, 0.08) * group.Scale, at, color:Lerp(BLACK, 0.35), M.Slate)
			group:Part(V(0.12, 0.85, 0.12) * group.Scale, at * turn(0, 0, index * 30), accent, M.Neon)
			group:Part(V(0.12, 0.5, 0.12) * group.Scale, at * CF(0, 0.1, 0) * turn(0, 0, 90 + index * 30), accent, M.Neon)
		end
	end)
end

---------------------------------------------------------------------------
-- Combinations: effect(group, center, info, first, second, sockets)

local COMBOS = {}

function COMBOS.Eclipse(group, center, info, first, second)
	local k = info.Scale
	local pivot = front(CF(center + V(0, info.Height * 0.5 + 7.5 * k, 0)))
	group:Part(V(1, 1, 1) * 3.6 * k, pivot, Color3.fromRGB(10, 9, 14), M.SmoothPlastic, "Ball")
	group:Moving(pivot, spin(0.35), function()
		group:Ring(2.2 * k, 0.2 * k, 28, pivot, second.Accent, M.Neon)
		for ray = 1, 12 do
			group:Part(V(0.13, 0.13, ray % 2 == 0 and 1.7 or 0.9) * k, pivot * CFrame.Angles(0, ray * TAU / 12, 0) * CF(0, 0, 3.2 * k), second.Accent:Lerp(first.Accent, 0.4), M.Neon)
		end
	end)
	group:Emitter(group:Zone(pivot.Position, V(1, 1, 1) * 5 * k), { Texture = SMOKE, Rate = 8, Lifetime = NumberRange.new(1.5, 2.6), Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(1.5, 3.4), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.65), NumberSequenceKeypoint.new(1, 1) }), Color = ColorSequence.new(first.Color) })
end

function COMBOS.Steam(group, center, info, first, second, sockets)
	for index, socket in ipairs(sockets) do
		local nozzle = group:Disc(0.9, 0.8, CF(socket + V(0, 2.6, 0.4)) * turn(-35, 0, 0), BRASS)
		group:Emitter(nozzle, {
			Texture = SMOKE, Rate = 22, Lifetime = NumberRange.new(0.8, 1.7), Speed = NumberRange.new(9, 15), Drag = 3, SpreadAngle = Vector2.new(9, 9), EmissionDirection = Enum.NormalId.Right,
			Size = NumberSequence.new(0.7, 4), Transparency = NumberSequence.new(0.5, 1), Color = ColorSequence.new(Color3.fromRGB(232, 236, 242):Lerp(index % 2 == 0 and first.Accent or second.Accent, 0.22)), RotSpeed = NumberRange.new(-50, 50),
		})
	end
end

function COMBOS.Cloud(group, center, info, first, second)
	local k = info.Scale
	local sky = center + V(0, info.Height * 0.5 + 8 * k, 0)
	local pivot = CF(sky)
	group:Moving(pivot, function(t)
		return CF(math.sin(t * 0.4) * 1.2, math.sin(t * 0.9) * 0.3, 0)
	end, function()
		for index = 1, 9 do
			group:Part(V(5.6, 2.9, 3.8) * k * (0.75 + index % 3 * 0.17), pivot * CF((index - 5) * 1.75 * k, (index % 2) * 1.1 * k, (index % 3 - 1) * 1.2 * k), Color3.fromRGB(74, 78, 94):Lerp(first.Color, 0.2), M.SmoothPlastic, "Ball")
		end
	end)
	group:Bolt(sky + V(-3 * k, -1.2, 0), center + V(-info.Width * 0.22, info.Height * 0.4, -2), first.Accent:Lerp(WHITE, 0.5), 6, 0.9)
	group:Emitter(group:Zone(sky - V(0, 1.5, 0), V(15 * k, 0.5, 6 * k)), { Texture = SPARKLE, Rate = 45, Lifetime = NumberRange.new(0.7, 1), Speed = NumberRange.new(14, 18), EmissionDirection = Enum.NormalId.Bottom, Size = NumberSequence.new(0.28), Transparency = NumberSequence.new(0.4), Color = ColorSequence.new(second.Accent) })
end

function COMBOS.Arcs(group, center, info, first, second, sockets)
	for index = 1, #sockets - 1 do
		group:Bolt(sockets[index] + V(0, 0.9, -0.5), sockets[index + 1] + V(0, 0.9, -0.5), first.Accent:Lerp(WHITE, 0.4), 10, 0.8)
		group:Bolt(sockets[index] + V(0, -0.9, -0.5), sockets[index + 1] + V(0, -0.9, -0.5), second.Accent:Lerp(WHITE, 0.3), 10, 0.8)
	end
end

function COMBOS.Comets(group, center, info, first, second)
	local k = info.Scale
	for index = 1, 3 do
		local pivot = CF(center + V(0, info.Height * 0.28, 0)) * turn(0, 0, (index - 2) * 11)
		local color = index % 2 == 0 and second.Accent or first.Accent
		local wide, deep = info.Width * 0.56, info.Depth * 0.85
		local comet = {}
		group:Moving(pivot, function(t)
			local angle = t * (0.7 + index * 0.13) + index * TAU / 3
			return CF(math.cos(angle) * wide, math.sin(angle * 2) * 1.2, math.sin(angle) * deep)
		end, function()
			comet = group:Part(V(1, 1, 1) * 1.1 * k, pivot, color:Lerp(WHITE, 0.3), M.Neon, "Ball")
		end)
		local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
		top.Position, bottom.Position = V(0, 0.45 * k, 0), V(0, -0.45 * k, 0)
		top.Parent, bottom.Parent = comet, comet
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = top, bottom
		trail.Lifetime = 1.1
		trail.WidthScale = NumberSequence.new(1, 0)
		trail.LightEmission = 0.6
		trail.Color = ColorSequence.new(color, first.Color)
		trail.Transparency = NumberSequence.new(0.15, 1)
		trail.Parent = comet
	end
end

function COMBOS.Dial(group, center, info, first, second)
	-- A great clockwork seal behind the machine
	local k = info.Scale
	local pivot = front(CF(center + V(0, info.Height * 0.32, info.Depth * 0.75)))
	group:Moving(pivot, spin(0.18), function()
		group:Ring(8.6 * k, 0.55 * k, 36, pivot, first.Color:Lerp(BRASS, 0.4))
		for tooth = 1, 18 do
			group:Part(V(1.1, 0.5, 0.9) * k, pivot * CFrame.Angles(0, tooth * TAU / 18, 0) * CF(0, 0, 9.2 * k), first.Color:Lerp(BRASS, 0.4))
		end
		for spoke = 1, 3 do
			group:Part(V(0.4, 0.3, 17) * k, pivot * CFrame.Angles(0, spoke * TAU / 6, 0), BRASS)
		end
	end)
	group:Moving(pivot, spin(-0.3), function()
		group:Ring(6 * k, 0.24 * k, 30, pivot, second.Accent, M.Neon)
		for mark = 1, 8 do
			group:Part(V(0.22, 0.24, 1.3) * k, pivot * CFrame.Angles(0, mark * TAU / 8, 0) * CF(0, 0, 7 * k) * turn(0, mark * 35, 0), second.Accent, M.Neon)
		end
	end)
end

function COMBOS.Leaves(group, center, info, first, second, sockets)
	-- Garlands from socket to socket
	for index = 1, #sockets - 1 do
		local from, to = sockets[index], sockets[index + 1]
		local steps = 12
		local last = from
		for step = 1, steps do
			local t = step / steps
			local point = from:Lerp(to, t) + V(0, -math.sin(t * math.pi) * 1.6, -0.5)
			local length = (point - last).Magnitude
			group:Part(V(0.28, 0.28, length * 1.1), CFrame.lookAt(last, point) * CF(0, 0, -length / 2), Color3.fromRGB(84, 74, 44), M.Wood)
			group:Part(V(1.1, 0.5, 0.8) * (step % 3 == 0 and 0.7 or 1), CF(point) * turn(step * 40, step * 70, 20), step % 3 == 0 and second.Accent or step % 2 == 0 and first.Color or first.Accent, step % 3 == 0 and M.Glass or M.LeafyGrass, "Ball")
			last = point
		end
	end
	group:Emitter(group:Zone(center + V(0, info.Height * 0.55, -1), V(info.Width * 0.8, 1, info.Depth * 0.8)), { Texture = SPARKLE, Rate = 14, Lifetime = NumberRange.new(4, 6), Speed = NumberRange.new(0.5, 1.5), EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(40, 40), Size = NumberSequence.new(0.6), Transparency = fade, Acceleration = V(0.8, -1.4, 0), RotSpeed = NumberRange.new(-150, 150), Color = ColorSequence.new(first.Accent, second.Accent) })
end

function COMBOS.Snow(group, center, info, first, second)
	group:Emitter(group:Zone(center + V(0, info.Height * 0.65, -1), V(info.Width * 0.9, 1, info.Depth)), { Texture = SPARKLE, Rate = 46, Lifetime = NumberRange.new(4, 6), Speed = NumberRange.new(2.4, 4), EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(25, 25), Size = NumberSequence.new(0.42), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.1), NumberSequenceKeypoint.new(0.9, 0.2), NumberSequenceKeypoint.new(1, 1) }), RotSpeed = NumberRange.new(-60, 60), Color = ColorSequence.new(WHITE, second.Accent) })
	group:Emitter(group:Zone(center - V(0, info.Height * 0.5, 2), V(info.Width * 0.9, 0.5, info.Depth)), { Texture = SMOKE, Rate = 10, Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.3, 1), SpreadAngle = Vector2.new(80, 80), Size = NumberSequence.new(3, 6), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.82), NumberSequenceKeypoint.new(1, 1) }), Color = ColorSequence.new(first.Color:Lerp(WHITE, 0.6)) })
end

function COMBOS.Resonance(group, center, info, first, second, sockets)
	-- Rings that pulse outward from every socket, one after another
	for index, socket in ipairs(sockets) do
		local color = index % 2 == 0 and first.Color:Lerp(WHITE, 0.25) or first.Accent
		local pivot = front(CF(socket + V(0, 0, -0.3)))
		local parts = {}
		for segment = 1, 20 do
			parts[segment] = group:Part(V(0.6, 0.1, 0.16), pivot, color, M.Neon)
			parts[segment].CastShadow = false
		end
		table.insert(group.Updates, function(t)
			local age = (t * 0.5 - index * 0.2) % 1
			local radius = (1.6 + age * 3.4) * info.Scale
			for segment, part in ipairs(parts) do
				part.CFrame = group.Space * pivot * CFrame.Angles(0, segment * TAU / 20, 0) * CF(0, 0, radius)
				part.Transparency = 0.15 + age * 0.85
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Building a section

local lots = {}

local function themeOf(id, mutation)
	local theme = table.clone(StoneThemes.Get(id))
	local tint = Config.GetMutation(mutation).Color
	if tint then
		-- A mutated stone colors the machine in its own way too.
		theme.Accent = theme.Accent:Lerp(tint, 0.6)
		theme.Color = theme.Color:Lerp(tint, 0.25)
	end
	return theme
end

local function matches(name, patterns)
	for _, pattern in ipairs(patterns) do
		if string.find(name, pattern) then
			return true
		end
	end
	return false
end

-- The parts of the original model that belong to a section.
local function findPaint(lot, section, anchor)
	local paint = {}
	for _, part in ipairs(lot:GetDescendants()) do
		if part:IsA("BasePart") and part.Transparency < 1 and math.abs(part.Position.X - anchor.Position.X) <= section.Reach then
			local body = matches(part.Name, section.Body)
			if body or matches(part.Name, section.Trim) then
				table.insert(paint, { Part = part, Body = body })
			end
		end
	end
	return paint
end

local function setPaint(paint, theme)
	for _, entry in ipairs(paint) do
		local part = entry.Part
		if not entry.Old then
			entry.Old = { part.Color, part.Material, part:IsA("MeshPart") and part.TextureID or nil }
		end
		if part:IsA("MeshPart") then
			part.TextureID = theme and "" or entry.Old[3]
		end
		if not theme then
			part.Color, part.Material = entry.Old[1], entry.Old[2]
		elseif entry.Body then
			part.Color, part.Material = theme.Color:Lerp(DARK, 0.2), MATERIALS[theme.Element]
		else
			-- Darker than the stone's own accent, so the trim stays metal.
			part.Color, part.Material = theme.Accent:Lerp(BRASS, 0.4):Lerp(BLACK, 0.22), M.Metal
		end
	end
end

local function celebrate(position, theme)
	local holder = Instance.new("Attachment")
	holder.Parent = workspace.Terrain
	holder.WorldPosition = position
	for _, look in ipairs({
		{ Texture = SMOKE, Count = 16, Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(5, 11), Drag = 4, SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(1.4, 4), Transparency = NumberSequence.new(0.5, 1), Color = ColorSequence.new(theme.Color:Lerp(WHITE, 0.4)) },
		{ Texture = SPARKLE, Count = 34, Lifetime = NumberRange.new(0.6, 1.3), Speed = NumberRange.new(9, 20), Drag = 2, SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.8, 0), LightEmission = 1, Color = ColorSequence.new(theme.Accent), Acceleration = V(0, -16, 0) },
	}) do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		for key, value in pairs(look) do
			if key ~= "Count" then
				emitter[key] = value
			end
		end
		emitter.Parent = holder
		emitter:Emit(look.Count)
	end
	Sounds.At(position, "StoneLand", 1)
	Sounds.At(position, "Chime", 0.7)
	task.delay(3, function()
		holder:Destroy()
	end)
end

local function buildSection(space, section, anchorPosition, id, mutation)
	local stone = Config.GetStone(id)
	local theme = themeOf(id, mutation)
	local tier = Config.GetRarity(stone.Rarity).Tier
	-- Rarer stones grow bigger.
	local k = section.Scale * (0.86 + math.min(tier, 8) * 0.035)
	local group = newGroup(space, anchorPosition, theme, k)
	local socket = front(CF(anchorPosition + section.Socket))

	-- The socket: a dish and a ring with claws, facing the players.
	local s = section.Scale
	local plate = group:Disc(3.4 * s, 0.35, socket * CF(0, -0.75 * s, 0), DARK)
	group:Disc(1.5 * s, 1.8, socket * CF(0, -0.75 * s - 1, 0), DARK)
	group:Light(plate, theme.Accent, 8)
	group:Ring(1.62 * s, 0.34 * s, 16, socket * CF(0, -0.5 * s, 0), BRASS)
	for claw = 1, 4 do
		local at = socket * CFrame.Angles(0, (claw + 0.5) * TAU / 4, 0)
		group:Part(V(0.42, 1.2, 0.34) * s, at * CF(0, 0, 1.55 * s) * turn(-24, 0, 0), theme.Accent:Lerp(BRASS, 0.5))
	end

	-- The stone itself, slowly turning.
	local named = { Name = stone.Name, Rarity = stone.Rarity, Mutation = mutation }
	if StoneIcon.HasModel(named) then
		local model = StoneIcon.CloneModel(named)
		local size = model:GetExtentsSize()
		model:ScaleTo(model:GetScale() * 3 * s / math.max(size.X, size.Y, size.Z))
		model:PivotTo(space * CF(anchorPosition + section.Socket + V(0, 0, -0.75 * s)))
		local center = space:PointToObjectSpace(model:GetBoundingBox().Position)
		local pivot = CF(center)
		group:Moving(pivot, spin(0.6), function()
			for _, part in ipairs(model:GetDescendants()) do
				if part:IsA("BasePart") then
					part.Anchored = true
					part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
					part.CastShadow = false
					part.Parent = group.Holder
				end
			end
		end)
		model:Destroy()
	end

	GROWTHS[theme.Growth](group, section, theme.Color, theme.Accent)
	AURAS[theme.Aura](group, anchorPosition + section.Middle, section.Box, theme.Color, theme.Accent, socket)
	return group
end

local function buildCombo(lot, machine, stones)
	local elements, present, sockets = {}, {}, {}
	local first = Config.GetFirstSlot(machine)
	for place = 0, Config.SlotsPerMachine - 1 do
		local state = lot.Sections[first + place]
		table.insert(sockets, state.Position + state.Section.Socket)
		local entry = stones[first + place]
		if entry then
			table.insert(elements, StoneThemes.Get(entry.Id).Element)
			table.insert(present, entry)
		end
	end
	local combo = StoneThemes.FindCombo(elements)
	if not combo then
		return nil
	end
	local function themeFor(element)
		for _, entry in ipairs(present) do
			if StoneThemes.Get(entry.Id).Element == element then
				return themeOf(entry.Id, entry.Mutation)
			end
		end
	end
	local info = MACHINE_CENTERS[machine]
	local center = lot.Sections[first].Position + info.Offset
	local group = newGroup(lot.Space, center, nil, info.Scale)
	COMBOS[combo.Effect](group, center, info, themeFor(combo[1]), themeFor(combo[2]), sockets)
	return group
end

-- New pieces grow into place.
local function growIn(group)
	for _, part in ipairs(group.Holder:GetChildren()) do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local size = part.Size
			part.Size = size * 0.1
			TweenService:Create(part, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, math.random() * 0.3), { Size = size }):Play()
		end
	end
end

local function update(lot, quiet)
	local stones, keys = {}, { Extractor = "", Refinery = "" }
	for slot, text in ipairs(string.split(lot.Object:GetAttribute("Stones") or "", ",")) do
		local id, mutation = string.match(text, "^(.-):(.+)$")
		if id and Config.GetStone(id) then
			stones[slot] = { Id = id, Mutation = mutation }
		end
	end
	local detail = quality() > 1 and "rich" or "plain"
	for slot, state in ipairs(lot.Sections) do
		local entry = stones[slot]
		local key = entry and entry.Id .. ":" .. entry.Mutation .. ":" .. detail or ""
		local machine = Config.GetSlotMachine(slot)
		keys[machine] ..= key .. ","
		if key ~= state.Key then
			state.Key = key
			if state.Group then
				state.Group:Destroy()
				state.Group = nil
			end
			setPaint(state.Paint, entry and themeOf(entry.Id, entry.Mutation))
			if entry then
				state.Group = buildSection(lot.Space, state.Section, state.Position, entry.Id, entry.Mutation)
				if not quiet then
					growIn(state.Group)
					celebrate(lot.Space * (state.Position + state.Section.Socket), state.Group.Theme)
				end
			elseif not quiet then
				Sounds.At(lot.Space * (state.Position + state.Section.Socket), "Clank", 1)
			end
		end
	end
	for machine, key in pairs(keys) do
		if lot.ComboKeys[machine] ~= key then
			lot.ComboKeys[machine] = key
			if lot.Combos[machine] then
				lot.Combos[machine]:Destroy()
			end
			lot.Combos[machine] = detail == "rich" and buildCombo(lot, machine, stones) or nil
		end
	end
end

local function setup(object)
	local space = LotSpace.Of(object)
	local lot = { Object = object, Space = space, Sections = {}, Combos = {}, ComboKeys = {}, Center = object:GetPivot().Position }
	for slot, section in ipairs(SECTIONS) do
		local anchor = object:WaitForChild(section.Anchor, 40)
		if not anchor then
			warn("Machine looks need", section.Anchor, "in", object.Name)
			return
		end
		lot.Sections[slot] = { Section = section, Position = space:PointToObjectSpace(anchor.Position), Paint = findPaint(object, section, anchor), Key = "" }
	end
	lots[object] = lot
	update(lot, true)
	object:GetAttributeChangedSignal("Stones"):Connect(function()
		update(lot, false)
	end)
	object.Destroying:Connect(function()
		lots[object] = nil
		for _, state in ipairs(lot.Sections) do
			if state.Group then
				state.Group:Destroy()
			end
		end
		for _, combo in pairs(lot.Combos) do
			combo:Destroy()
		end
	end)
end

player:GetAttributeChangedSignal("Quality"):Connect(function()
	for _, lot in pairs(lots) do
		update(lot, true)
	end
end)

---------------------------------------------------------------------------
-- Motion, only for factories near the camera

local parts, frames = {}, {}
local function animate(group, clock)
	for _, mover in ipairs(group.Movers) do
		table.insert(parts, mover.Root)
		table.insert(frames, mover.Pivot * mover.Motion(clock))
	end
	for _, action in ipairs(group.Updates) do
		action(clock)
	end
end

RunService.PreRender:Connect(function()
	local eye = workspace.CurrentCamera.CFrame.Position
	local clock = os.clock()
	local reach = quality() > 1 and VIEW_DISTANCE or VIEW_DISTANCE / 2
	table.clear(parts)
	table.clear(frames)
	for _, lot in pairs(lots) do
		if (eye - lot.Center).Magnitude < reach then
			for _, state in ipairs(lot.Sections) do
				if state.Group then
					animate(state.Group, clock)
				end
			end
			for _, combo in pairs(lot.Combos) do
				animate(combo, clock)
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

local lotFolder = workspace:WaitForChild("StoneboundLots")
lotFolder.ChildAdded:Connect(setup)
for _, object in ipairs(lotFolder:GetChildren()) do
	task.spawn(setup, object)
end
