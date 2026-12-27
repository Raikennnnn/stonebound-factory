-- Shows how far every factory is built. Each of the six machine parts gets new
-- pieces at certain levels, better metal, and a row of ten lamps.
--
-- The server (MaterialService) publishes the levels on each lot as "Parts",
-- "2,0,1,...", in the order of Config.MachineParts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local LotSpace = require(ReplicatedStorage.Shared.LotSpace)

local NAVY = Color3.fromRGB(64, 66, 76)
local DARK = Color3.fromRGB(40, 40, 48)
local BRASS = Color3.fromRGB(158, 112, 52)
local WOOD = Color3.fromRGB(134, 82, 44)
local GOLD = Color3.fromRGB(214, 150, 58)
local CYAN = Color3.fromRGB(64, 138, 146)
local PINK = Color3.fromRGB(170, 84, 152)
local EMBER = Color3.fromRGB(206, 96, 36)
local LAMP_OFF = Color3.fromRGB(56, 60, 84)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local VIEW_DISTANCE = 230

-- The metal of moving pieces, by level.
local METALS = {
	{ From = 10, Color = GOLD, Material = Enum.Material.Metal },
	{ From = 7, Color = Color3.fromRGB(96, 190, 220), Material = Enum.Material.Metal },
	{ From = 4, Color = BRASS, Material = Enum.Material.Metal },
	{ From = 1, Color = Color3.fromRGB(176, 186, 204), Material = Enum.Material.Metal },
}

local V = Vector3.new
local CF = CFrame.new
local function turn(x, y, z)
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- kit:Add(level, size, cframe, color, options)
--   level: from which level on the piece is there
--   options: Shape, Material, Light, Spin (radians per second), Pump (studs),
--   Phase, Smoke, Until (last level it is there)
-- Every cframe starts at the middle of the top of the anchor part. -Z is the
-- side players look at.
local KITS = {}

KITS.Drill = {
	Anchor = "frame_deck",
	Lamps = CF(0, -1.7, -5.75),
	Metal = "^auger_",
	Build = function(kit)
		-- A gantry with a motor above the crown gear, growing stronger.
		for _, x in ipairs({ -4.4, 4.4 }) do
			for _, z in ipairs({ -4.4, 4.4 }) do
				kit:Add(1, V(0.7, 6.2, 0.7), CF(x, 3.1, z), NAVY)
				kit:Add(4, V(1.1, 0.5, 1.1), CF(x, 0.6, z), BRASS)
			end
			kit:Add(1, V(0.7, 0.7, 9.5), CF(x, 6.2, 0), BRASS)
		end
		kit:Add(1, V(9.5, 0.7, 0.7), CF(0, 6.2, -4.4), BRASS)
		kit:Add(1, V(9.5, 0.7, 0.7), CF(0, 6.2, 4.4), BRASS)
		kit:Add(1, V(8.2, 0.5, 2.6), CF(0, 6.3, 0), DARK)
		kit:Add(1, V(2.6, 3.4, 3.4), CF(0, 7.9, 0) * turn(0, 0, 90), NAVY, { Shape = "Cylinder" })
		kit:Add(2, V(0.4, 3.8, 3.8), CF(0, 7.4, 0) * turn(0, 0, 90), BRASS, { Shape = "Cylinder" })
		kit:Add(3, V(0.4, 3.8, 3.8), CF(0, 8.5, 0) * turn(0, 0, 90), BRASS, { Shape = "Cylinder" })
		-- Exhausts
		for index, x in ipairs({ -3.2, 3.2 }) do
			kit:Add(3 + index, V(3.4, 0.9, 0.9), CF(x, 8, 1.4) * turn(0, 0, 90), DARK, { Shape = "Cylinder" })
			kit:Add(3 + index, V(0.4, 1.2, 1.2), CF(x, 9.7, 1.4) * turn(0, 0, 90), BRASS, { Shape = "Cylinder", Smoke = true })
		end
		-- A second gear train and glowing coils
		kit:Add(6, V(0.6, 5.4, 5.4), CF(0, 9.6, 0) * turn(0, 0, 90), BRASS, { Shape = "Cylinder", Spin = 2.2 })
		for index = 0, 3 do
			kit:Add(6, V(6.4, 0.5, 0.8), CF(0, 9.6, 0) * turn(0, index * 45, 0), BRASS, { Spin = 2.2 })
		end
		for index, y in ipairs({ 1.6, 3, 4.4 }) do
			kit:Add(6 + index, V(0.35, 3.1, 3.1), CF(0, y, 0) * turn(0, 0, 90), CYAN, { Shape = "Cylinder", Material = Enum.Material.Neon, Light = index == 2 and 12 or nil })
		end
		kit:Add(10, V(1.8, 1.8, 1.8), CF(0, 11.4, 0) * turn(45, 0, 35), GOLD, { Material = Enum.Material.Neon, Spin = 1.2, Light = 18 })
	end,
}

KITS.Elevator = {
	Anchor = "bin_rim",
	Lamps = CF(0, -4.2, -4.7),
	Metal = "^bucket_",
	Build = function(kit)
		-- The hopper grows upward and gets a sorting drum.
		for index = 0, 3 do
			local side = turn(0, index * 90, 0)
			kit:Add(1, V(8.6, 1.5, 0.35), side * CF(0, 0.7, -4.3) * turn(-14, 0, 0), WOOD)
			kit:Add(3, V(9.4, 1.5, 0.35), side * CF(0, 2.05, -4.7) * turn(-14, 0, 0), WOOD)
			kit:Add(2, V(9.2, 0.3, 0.6), side * CF(0, 1.45, -4.5), BRASS)
			kit:Add(4, V(10, 0.3, 0.6), side * CF(0, 2.85, -4.9), BRASS)
			kit:Add(5, V(0.6, 3.6, 0.6), side * CF(4.6, 1.4, -4.6), NAVY)
		end
		kit:Add(6, V(8.6, 1.6, 1.6), CF(0, 3.4, 0), DARK, { Shape = "Cylinder", SpinX = 3 })
		for index = 0, 3 do
			kit:Add(6, V(7.6, 2.6, 0.3), CF(0, 3.4, 0) * turn(index * 45, 0, 0), BRASS, { SpinX = 3 })
		end
		for index, x in ipairs({ -3, 0, 3 }) do
			kit:Add(6 + index, V(0.8, 0.8, 0.8), CF(x, 3.7, -5), GOLD, { Shape = "Ball", Material = Enum.Material.Neon, Light = 8 })
		end
		kit:Add(10, V(10.6, 0.4, 0.9), CF(0, 3.25, -5), GOLD, { Material = Enum.Material.Metal })
		kit:Add(10, V(10.6, 0.4, 0.9), CF(0, 3.25, 5), GOLD, { Material = Enum.Material.Metal })
	end,
}

KITS.Scanner = {
	Anchor = "house_roof",
	Lamps = CF(0, -1.9, -5.35),
	Build = function(kit)
		-- A mast with a turning dish that listens for rare stones.
		kit:Add(1, V(3, 0.5, 3), CF(0, 0.25, 0), DARK)
		kit:Add(1, V(3, 0.8, 0.8), CF(0, 1.9, 0) * turn(0, 0, 90), NAVY, { Shape = "Cylinder" })
		for index = 0, 2 do
			kit:Add(2, V(0.35, 3, 0.35), turn(0, index * 120, 0) * CF(0, 1.5, 1.3) * turn(-28, 0, 0), BRASS)
		end
		local function dish(level, last, width, color)
			local head = CF(0, 3.9, 0) * turn(35, 0, 0)
			kit:Add(level, V(0.35, width, width), head * CF(0, 0, 0) * turn(0, 0, 90), color, { Shape = "Cylinder", Spin = 0.9, Until = last })
			kit:Add(level, V(0.3, width * 0.72, width * 0.72), head * CF(0, 0.2, 0) * turn(0, 0, 90), DARK, { Shape = "Cylinder", Spin = 0.9, Until = last })
			kit:Add(level, V(0.18, 1.6, 0.18), head * CF(0, 0.9, 0), BRASS, { Spin = 0.9, Until = last })
		end
		dish(1, 3, 3.2, BRASS)
		dish(4, 6, 4.4, BRASS)
		dish(7, 10, 5.8, GOLD)
		-- What it can find sits in the middle: gold, then crystal, then star.
		local tip = CF(0, 3.9, 0) * turn(35, 0, 0) * CF(0, 1.9, 0)
		kit:Add(1, V(0.6, 0.6, 0.6), tip, GOLD, { Shape = "Ball", Material = Enum.Material.Neon, Spin = 0.9, Until = 2 })
		kit:Add(3, V(0.8, 0.8, 0.8), tip * turn(45, 0, 45), CYAN, { Material = Enum.Material.Neon, Spin = 0.9, Until = 5, Light = 10 })
		kit:Add(6, V(1.1, 1.1, 1.1), tip * turn(45, 0, 45), PINK, { Material = Enum.Material.Neon, Spin = 0.9, Light = 14 })
		for index, x in ipairs({ -3.8, 3.8 }) do
			kit:Add(4 + index, V(0.25, 3.4, 0.25), CF(x, 1.7, 2.6), BRASS)
			kit:Add(4 + index, V(0.6, 0.6, 0.6), CF(x, 3.5, 2.6), CYAN, { Shape = "Ball", Material = Enum.Material.Neon })
		end
		for index = 0, 5 do
			kit:Add(9, V(2.6, 0.22, 0.22), turn(0, index * 60, 0) * CF(0, 6.7, -2.3), CYAN, { Material = Enum.Material.Neon, Spin = -1.4 })
		end
		kit:Add(10, V(1, 1, 1), CF(0, 6.7, 0) * turn(45, 0, 45), PINK, { Material = Enum.Material.Neon, Spin = 2, Light = 18 })
	end,
}

KITS.Press = {
	Anchor = "crusher_cap",
	Lamps = CF(0, -1.7, -3.25),
	Build = function(kit)
		-- A stamping press: one hammer, later two, in a heavier frame.
		for _, x in ipairs({ -2.2, 2.2 }) do
			kit:Add(1, V(0.6, 5, 0.8), CF(x, 2.5, 0), NAVY)
			kit:Add(3, V(0.9, 0.5, 1.2), CF(x, 0.5, 0), BRASS)
			kit:Add(7, V(0.5, 4.6, 2.6), CF(x * 1.22, 2.6, 0), DARK)
			kit:Add(8, V(0.2, 3.4, 0.4), CF(x * 1.36, 2.6, 0), EMBER, { Material = Enum.Material.Neon })
		end
		kit:Add(1, V(5.4, 0.9, 1.6), CF(0, 5.2, 0), BRASS)
		kit:Add(1, V(0.7, 2.6, 0.7), CF(0, 3.7, 0), BRASS, { Pump = 0.75, Until = 4 })
		kit:Add(1, V(1.9, 1.1, 1.7), CF(0, 2, 0), DARK, { Pump = 0.75, Until = 4 })
		for index, x in ipairs({ -1, 1 }) do
			kit:Add(5, V(0.55, 2.6, 0.55), CF(x, 3.7, 0), BRASS, { Pump = 0.8, Phase = index * math.pi })
			kit:Add(5, V(1.5, 1.2, 2), CF(x, 2, 0), DARK, { Pump = 0.8, Phase = index * math.pi })
			kit:Add(9, V(1.55, 0.3, 2.05), CF(x, 1.5, 0), EMBER, { Pump = 0.8, Phase = index * math.pi, Material = Enum.Material.Neon, Light = 9 })
		end
		kit:Add(2, V(1.4, 1.4, 1.4), CF(0, 6.2, 0), BRASS, { Shape = "Ball" })
		kit:Add(4, V(0.4, 3, 3), CF(2.9, 5.2, 0), BRASS, { Shape = "Cylinder", SpinX = 3 })
		kit:Add(6, V(0.4, 3, 3), CF(-2.9, 5.2, 0), BRASS, { Shape = "Cylinder", SpinX = -3 })
		kit:Add(10, V(6.2, 0.5, 2.2), CF(0, 5.9, 0), GOLD, { Material = Enum.Material.Metal, Light = 12 })
	end,
}

KITS.Boiler = {
	Anchor = "boiler_plinth",
	Lamps = CF(0, 11.4, -3.7),
	Build = function(kit)
		-- Extra steam tanks behind the drum, joined by pipes.
		local function tank(level, x, height, color)
			kit:Add(level, V(height, 2.6, 2.6), CF(x, height / 2, 7) * turn(0, 0, 90), color, { Shape = "Cylinder" })
			kit:Add(level, V(2.6, 2.6, 2.6), CF(x, height, 7), color, { Shape = "Ball" })
			kit:Add(level + 1, V(0.4, 2.9, 2.9), CF(x, height * 0.3, 7) * turn(0, 0, 90), BRASS, { Shape = "Cylinder" })
			kit:Add(level + 1, V(0.4, 2.9, 2.9), CF(x, height * 0.75, 7) * turn(0, 0, 90), BRASS, { Shape = "Cylinder" })
			kit:Add(level, V(0.6, 0.6, 3.4), CF(x, height * 0.55, 5), BRASS)
		end
		tank(1, -3.6, 12.5, NAVY)
		tank(4, 3.6, 12.5, NAVY)
		tank(7, 0, 15.5, DARK)
		kit:Add(3, V(0.5, 0.5, 0.5), CF(-3.6, 14.1, 7), BRASS, { Shape = "Ball", Smoke = true })
		kit:Add(6, V(0.5, 0.5, 0.5), CF(3.6, 14.1, 7), BRASS, { Shape = "Ball", Smoke = true })
		kit:Add(9, V(7.6, 0.6, 0.6), CF(0, 11.4, 5.6), EMBER, { Material = Enum.Material.Neon, Light = 12 })
		for index, y in ipairs({ 9, 11.4, 13.8 }) do
			kit:Add(9, V(0.3, 2.8, 2.8), CF(0, y, 7) * turn(0, 0, 90), EMBER, { Shape = "Cylinder", Material = Enum.Material.Neon })
		end
		kit:Add(10, V(1.6, 1.6, 1.6), CF(0, 17.6, 7), GOLD, { Shape = "Ball", Material = Enum.Material.Neon, Light = 16, Smoke = true })
	end,
}

-- Both bins grow the same way: higher walls, plank by plank.
local function buildBin(kit)
	for level = 1, 10 do
		local y = -0.5 + level * 0.42
		for index = 0, 3 do
			kit:Add(level, V(7.2, 0.38, 0.3), turn(0, index * 90, 0) * CF(0, y, -3.5), level == 10 and GOLD or level % 2 == 0 and WOOD or WOOD:Lerp(Color3.new(1, 1, 1), 0.12))
		end
	end
	for index = 0, 3 do
		local corner = turn(0, index * 90, 0)
		kit:Add(1, V(0.7, 1.6, 0.7), corner * CF(3.5, 0.2, -3.5), BRASS, { Until = 4 })
		kit:Add(5, V(0.8, 2.8, 0.8), corner * CF(3.5, 0.8, -3.5), BRASS, { Until = 8 })
		kit:Add(9, V(0.9, 4.2, 0.9), corner * CF(3.5, 1.5, -3.5), GOLD, { Material = Enum.Material.Metal })
	end
end
KITS.Bins = { Anchor = "ore_pickup_rim", Lamps = CF(0, -2.1, -3.95), Build = buildBin, Also = "refined_pickup_rim" }

---------------------------------------------------------------------------

local folder = Instance.new("Folder")
folder.Name = "MachineParts"
folder.Parent = workspace

local factories = {}

local function emitter(parent, props)
	local object = Instance.new("ParticleEmitter")
	for key, value in pairs(props) do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local function newKit(factory, origin)
	local kit = { Pieces = {}, Origin = origin }
	function kit:Add(level, size, frame, color, options)
		options = options or {}
		local part = Instance.new("Part")
		part.Size = size
		part.Shape = options.Shape and Enum.PartType[options.Shape] or Enum.PartType.Block
		part.CFrame = origin * frame
		part.Color = color
		-- Brass, iron and gold are metal; WOOD keeps its grain.
		part.Material = options.Material or color == WOOD and Enum.Material.WoodPlanks or Enum.Material.Metal
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		part.CastShadow = size.Magnitude > 2
		if options.Light then
			local light = Instance.new("PointLight")
			light.Color = color
			light.Range = options.Light
			light.Brightness = 0.8
			light.Parent = part
		end
		if options.Smoke then
			emitter(part, {
				Texture = SMOKE, Rate = 5, Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(2, 4), SpreadAngle = Vector2.new(12, 12),
				EmissionDirection = options.Shape == "Cylinder" and Enum.NormalId.Right or Enum.NormalId.Top,
				Size = NumberSequence.new(0.6, 2.4), Transparency = NumberSequence.new(0.6, 1), Color = ColorSequence.new(Color3.fromRGB(190, 200, 212)),
				Acceleration = Vector3.new(0, 1, 0),
			})
		end
		table.insert(self.Pieces, { Part = part, From = level, Until = options.Until or math.huge, Size = size, Frame = frame, Spin = options.Spin, SpinX = options.SpinX, Pump = options.Pump, Phase = options.Phase or 0 })
	end
	return kit
end

local function addLamps(factory, kit, frame)
	kit:Add(1, V(5.1, 0.85, 0.2), frame, DARK)
	local lamps = {}
	for index = 1, Config.MaxPartLevel do
		local lamp = Instance.new("Part")
		lamp.Shape = Enum.PartType.Ball
		lamp.Size = Vector3.one * 0.36
		lamp.CFrame = kit.Origin * frame * CF((5.5 - index) * 0.47, 0, -0.14)
		lamp.Anchored = true
		lamp.CanCollide, lamp.CanTouch, lamp.CanQuery = false, false, false
		lamp.CastShadow = false
		lamps[index] = lamp
	end
	return lamps
end

-- Better metal on the pieces of the original model.
local function setMetal(part, level)
	local metal
	for _, entry in ipairs(METALS) do
		if level >= entry.From then
			metal = entry
			break
		end
	end
	if part.OldTexture == nil then
		part.OldTexture = part.Object.TextureID
		part.OldColor, part.OldMaterial = part.Object.Color, part.Object.Material
	end
	part.Object.TextureID = metal and "" or part.OldTexture
	part.Object.Color = metal and metal.Color or part.OldColor
	part.Object.Material = metal and metal.Material or part.OldMaterial
end

local function celebrate(position, color)
	local holder = Instance.new("Attachment")
	holder.Parent = workspace.Terrain
	holder.WorldPosition = position
	emitter(holder, {
		Enabled = false, Texture = SMOKE, Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(6, 12), Drag = 4, SpreadAngle = Vector2.new(180, 180),
		Size = NumberSequence.new(1.4, 4), Transparency = NumberSequence.new(0.45, 1), Color = ColorSequence.new(Color3.fromRGB(200, 196, 186)),
	}):Emit(18)
	emitter(holder, {
		Enabled = false, Texture = SPARKLE, Lifetime = NumberRange.new(0.6, 1.3), Speed = NumberRange.new(10, 22), Drag = 2, SpreadAngle = Vector2.new(180, 180),
		Size = NumberSequence.new(0.8, 0), LightEmission = 1, Color = ColorSequence.new(color), Acceleration = Vector3.new(0, -18, 0),
	}):Emit(36)
	Sounds.At(position, "Clank", 1.4, 0.9)
	Sounds.At(position, "Chime", 0.8)
	Sounds.At(position, "SteamBurst", 0.5, 1.2)
	task.delay(3, function()
		holder:Destroy()
	end)
end

local function setLevel(section, level, quiet)
	local before = section.Level
	section.Level = level
	for _, kit in ipairs(section.Kits) do
		for _, piece in ipairs(kit.Pieces) do
			local shown = level >= piece.From and level <= piece.Until
			if shown and not piece.Part.Parent then
				piece.Part.Parent = folder
				if not quiet then
					-- New pieces grow into place one after another.
					piece.Part.Size = piece.Size * 0.1
					TweenService:Create(piece.Part, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, math.random() * 0.25), { Size = piece.Size }):Play()
				end
			elseif not shown then
				piece.Part.Parent = nil
			end
		end
		for index, lamp in ipairs(kit.Lamps) do
			lamp.Parent = level > 0 and folder or nil
			lamp.Color = index <= level and GOLD or LAMP_OFF
			lamp.Material = index <= level and Enum.Material.Neon or Enum.Material.SmoothPlastic
		end
	end
	for _, part in ipairs(section.MetalParts) do
		setMetal(part, level)
	end
	if not quiet and before and level > before then
		for _, kit in ipairs(section.Kits) do
			celebrate((kit.Origin * CF(0, 2, -2)).Position, GOLD)
		end
	end
end

local function setup(lot)
	local factory = { Lot = lot, Sections = {}, Clocks = { Extractor = 0, Refinery = 0 }, Speeds = { Extractor = 0.2, Refinery = 0.2 }, Center = lot:GetPivot().Position }
	for index, part in ipairs(Config.MachineParts) do
		local design = KITS[part.Id]
		local section = { Kits = {}, MetalParts = {}, Machine = part.Machine == "Refinery" and "Refinery" or "Extractor" }
		for _, name in ipairs({ design.Anchor, design.Also }) do
			local anchor = lot:WaitForChild(name, 40)
			if anchor then
				local kit = newKit(factory, LotSpace.Of(lot).Rotation + anchor.Position + Vector3.new(0, anchor.Size.Y / 2, 0))
				design.Build(kit)
				kit.Lamps = addLamps(factory, kit, design.Lamps)
				table.insert(section.Kits, kit)
			else
				warn("Machine parts need", name, "in", lot.Name)
			end
		end
		if design.Metal then
			for _, object in ipairs(lot:GetDescendants()) do
				if object:IsA("MeshPart") and string.find(object.Name, design.Metal) and object.Name ~= "auger_bearing" and object.Name ~= "auger_bearing_lower" then
					table.insert(section.MetalParts, { Object = object })
				end
			end
		end
		factory.Sections[index] = section
	end
	factories[lot] = factory

	local first = true
	local function update()
		local levels = string.split(lot:GetAttribute("Parts") or "", ",")
		for index, section in ipairs(factory.Sections) do
			local level = tonumber(levels[index]) or 0
			if level ~= section.Level then
				setLevel(section, level, first)
			end
		end
		first = false
	end
	lot:GetAttributeChangedSignal("Parts"):Connect(update)
	update()
	lot.Destroying:Connect(function()
		factories[lot] = nil
		for _, section in ipairs(factory.Sections) do
			for _, kit in ipairs(section.Kits) do
				for _, piece in ipairs(kit.Pieces) do
					piece.Part:Destroy()
				end
				for _, lamp in ipairs(kit.Lamps) do
					lamp:Destroy()
				end
			end
		end
	end)
end

RunService.PreRender:Connect(function(dt)
	local eye = workspace.CurrentCamera.CFrame.Position
	for lot, factory in pairs(factories) do
		local wanted = {
			Extractor = lot:GetAttribute("ExtractorRunning") and 1 or 0.2,
			Refinery = (lot:GetAttribute("RefineryQueue") or 0) > 0 and 1 or 0.2,
		}
		for machine, speed in pairs(wanted) do
			factory.Speeds[machine] += (speed - factory.Speeds[machine]) * math.min(1, dt * 1.4)
			factory.Clocks[machine] += dt * factory.Speeds[machine]
		end
		if (eye - factory.Center).Magnitude < VIEW_DISTANCE then
			for _, section in ipairs(factory.Sections) do
				local clock = factory.Clocks[section.Machine]
				for _, kit in ipairs(section.Kits) do
					for _, piece in ipairs(kit.Pieces) do
						if piece.Part.Parent then
							if piece.Spin then
								piece.Part.CFrame = kit.Origin * CFrame.Angles(0, clock * piece.Spin, 0) * piece.Frame
							elseif piece.SpinX then
								local center = CF(piece.Frame.Position)
								piece.Part.CFrame = kit.Origin * center * CFrame.Angles(clock * piece.SpinX, 0, 0) * piece.Frame.Rotation
							elseif piece.Pump then
								-- Lifts slowly, drops hard.
								local t = (clock * 0.9 + piece.Phase / (2 * math.pi)) % 1
								local lift = t < 0.75 and TweenService:GetValue(t / 0.75, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut) or 1 - ((t - 0.75) / 0.25) ^ 3
								piece.Part.CFrame = kit.Origin * piece.Frame + Vector3.new(0, (lift - 1) * piece.Pump + piece.Pump * 0.5, 0)
							end
						end
					end
				end
			end
		end
	end
end)

local lotFolder = workspace:WaitForChild("StoneboundLots")
lotFolder.ChildAdded:Connect(setup)
for _, lot in ipairs(lotFolder:GetChildren()) do
	task.spawn(setup, lot)
end
