-- Shows how far every factory is built. Each of the six machine parts gets new
-- pieces at certain levels, better metal, and a row of ten lamps.
--
-- The pieces of the machines are modeled (ReplicatedStorage.MachineKits); each
-- says from which level it is there and how it moves. The bins grow in code.
--
-- The server (MaterialService) publishes the levels on each lot as "Parts",
-- "2,0,1,...", in the order of Config.MachineParts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local LotSpace = require(ReplicatedStorage.Shared.LotSpace)

local DARK = Color3.fromRGB(40, 40, 48)
local BRASS = Color3.fromRGB(158, 112, 52)
local WOOD = Color3.fromRGB(134, 82, 44)
local GOLD = Color3.fromRGB(214, 150, 58)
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

-- Where the lamps of each part hang (marks on the lot), and which metal pieces
-- get better.
local MODELED = {
	Drill = { Lamps = "LampsDrill", Metal = "^auger_" },
	Elevator = { Lamps = "LampsElevator", Metal = "^bucket_" },
	Scanner = { Lamps = "LampsScanner" },
	Press = { Lamps = "LampsPress" },
	Boiler = { Lamps = "LampsBoiler" },
}

-- kit:Add(level, size, cframe, color, options)
--   level: from which level on the piece is there
--   options: Material, Until (last level it is there)
-- Every cframe starts at the middle of the top of the anchor part. -Z is the
-- side players look at.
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
local BINS = { Anchors = { Extractor = "ore_pickup_rim", Refinery = "refined_pickup_rim" }, Lamps = CF(0, -2.1, -3.95), Build = buildBin }

---------------------------------------------------------------------------

local folder = Instance.new("Folder")
folder.Name = "MachineParts"
folder.Parent = workspace

local factories = {}
local models = ReplicatedStorage:WaitForChild("MachineKits")

local function emitter(parent, props)
	local object = Instance.new("ParticleEmitter")
	for key, value in pairs(props) do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local function newKit(origin)
	-- Origin is turned like the machine the kit belongs to.
	local kit = { Pieces = {}, Lamps = {}, Origin = origin }
	function kit:Add(level, size, frame, color, options)
		options = options or {}
		local part = Instance.new("Part")
		part.Size = size
		part.CFrame = origin * frame
		part.Color = color
		-- Brass, iron and gold are metal; WOOD keeps its grain.
		part.Material = options.Material or color == WOOD and Enum.Material.WoodPlanks or Enum.Material.Metal
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		part.CastShadow = size.Magnitude > 2
		table.insert(self.Pieces, { Part = part, From = level, Until = options.Until or math.huge, Size = size })
	end
	-- A modeled piece, already in its place.
	function kit:AddModel(template, frame)
		local part = template:Clone()
		part.CFrame = frame
		local range = part:GetAttribute("Light")
		if range then
			local light = Instance.new("PointLight")
			light.Color = part.Color
			light.Range = range * 1.4
			light.Brightness = 0.7
			light.Parent = part
		end
		if part:GetAttribute("Smoke") then
			local top = Instance.new("Attachment")
			top.Position = Vector3.new(0, part.Size.Y / 2, 0)
			top.Parent = part
			emitter(top, {
				Texture = SMOKE, Rate = 5, Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(2, 4), SpreadAngle = Vector2.new(12, 12),
				Size = NumberSequence.new(0.6, 2.4), Transparency = NumberSequence.new(0.6, 1), Color = ColorSequence.new(Color3.fromRGB(190, 200, 212)),
				Acceleration = Vector3.new(0, 1, 0),
			})
		end
		local axis = part:GetAttribute("Axis")
		table.insert(self.Pieces, {
			Part = part, From = part:GetAttribute("From") or 1, Until = part:GetAttribute("Until") or math.huge, Size = part.Size, Rest = frame,
			Move = part:GetAttribute("Move"), Speed = part:GetAttribute("Speed"), Axis = axis and origin:VectorToWorldSpace(axis), Phase = part:GetAttribute("Phase") or 0,
		})
	end
	return kit
end

local function addLamps(kit, frame)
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
	kit.Lamps = lamps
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
			celebrate((kit.Origin * CF(0, 1, -2)).Position, GOLD)
		end
	end
end

local function setup(lot)
	if not LotSpace.WaitForMachines(lot) then
		return
	end
	local factory = { Lot = lot, Sections = {}, Clocks = { Extractor = 0, Refinery = 0 }, Speeds = { Extractor = 0.2, Refinery = 0.2 }, Center = lot:GetPivot().Position }
	for index, part in ipairs(Config.MachineParts) do
		local section = { Kits = {}, MetalParts = {}, Machine = part.Machine == "Refinery" and "Refinery" or "Extractor" }
		local pivot = LotSpace.OfMachine(lot, section.Machine) * LotSpace.Of(lot):Inverse() * lot:GetPivot()
		local design = MODELED[part.Id]
		if design then
			local mark = lot:WaitForChild(design.Lamps, 40)
			if mark then
				local kit = newKit(pivot.Rotation + mark.Position)
				for _, template in ipairs(models:GetChildren()) do
					if template:GetAttribute("Kit") == part.Id then
						kit:AddModel(template, pivot * template.CFrame)
					end
				end
				addLamps(kit, CF())
				table.insert(section.Kits, kit)
			else
				warn("Machine parts need", design.Lamps, "in", lot.Name)
			end
			if design.Metal then
				for _, object in ipairs(lot:GetChildren()) do
					if object:IsA("MeshPart") and string.find(object.Name, design.Metal) then
						table.insert(section.MetalParts, { Object = object })
					end
				end
			end
		else
			for machine, name in pairs(BINS.Anchors) do
				local anchor = lot:WaitForChild(name, 40)
				if anchor then
					local kit = newKit(LotSpace.OfMachine(lot, machine).Rotation + anchor.Position + Vector3.new(0, anchor.Size.Y / 2, 0))
					BINS.Build(kit)
					addLamps(kit, BINS.Lamps)
					table.insert(section.Kits, kit)
				else
					warn("Machine parts need", name, "in", lot.Name)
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
						if piece.Move and piece.Part.Parent then
							if piece.Move == "Spin" then
								piece.Part.CFrame = CF(piece.Rest.Position) * CFrame.fromAxisAngle(piece.Axis, clock * piece.Speed) * piece.Rest.Rotation
							elseif piece.Move == "Pump" then
								-- Lifts slowly, drops hard. Speed is the height in units of 4.5 studs.
								local t = (clock * 0.9 + piece.Phase / 2) % 1
								local lift = t < 0.75 and TweenService:GetValue(t / 0.75, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut) or 1 - ((t - 0.75) / 0.25) ^ 3
								piece.Part.CFrame = piece.Rest + Vector3.new(0, lift * piece.Speed * 4.5, 0)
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
