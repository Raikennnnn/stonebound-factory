-- The steampunk set pieces around the map: gear work, engine
-- sets, street lamps, and brick factories on the skyline.
--
-- Turning pieces get the "MapMotion" tag with Motion "Turn"; clients move
-- them. Lights and smoke get the tag "Decor", so the GraphicsQuality script
-- on each client can thin them out.

local CollectionService = game:GetService("CollectionService")
local Finish = require(script.Parent.Finish)

local Steampunk = {}

local V = Vector3.new
local CF = CFrame.new
local FLOOR = 23.05
local MapPlace = require(script.Parent.MapPlace)
local SHIFT = MapPlace.Shift
local CENTER = MapPlace.Middle + V(0, FLOOR, 0)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function angles(x, y, z)
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Turns around `axis` through `pivot`, `speed` radians per second.
local function turning(part, pivot, axis, speed)
	part:SetAttribute("Motion", "Turn")
	part:SetAttribute("Base", part.CFrame)
	part:SetAttribute("Pivot", pivot)
	part:SetAttribute("Index", 1)
	part:SetAttribute("Axis", axis)
	part:SetAttribute("Speed", speed)
	CollectionService:AddTag(part, "MapMotion")
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	return part
end

local function decor(object)
	CollectionService:AddTag(object, "Decor")
	return object
end

local function lamp(part, range, brightness)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 184, 104)
	light.Range = range
	light.Brightness = brightness
	light.Parent = part
	return decor(light)
end

local function smoke(part, rate, size, speed)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SMOKE
	emitter.Rate = rate
	emitter.Lifetime = NumberRange.new(4, 7)
	emitter.Speed = NumberRange.new(speed * 0.7, speed)
	emitter.SpreadAngle = Vector2.new(7, 7)
	emitter.Size = NumberSequence.new(size, size * 4.5)
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.6, 0.8), NumberSequenceKeypoint.new(1, 1) })
	emitter.Color = ColorSequence.new(Color3.fromRGB(150, 150, 160), Color3.fromRGB(84, 86, 100))
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-18, 18)
	emitter.Acceleration = V(1.6, 0.6, 0.4)
	emitter.Parent = part
	return decor(emitter)
end

-- A gear facing along frame.LookVector. Every bar crosses the whole wheel and
-- so makes two teeth or two spokes.
local function gear(parent, frame, radius, thickness, speed, look, teethPairs)
	local axis = frame.LookVector
	local flat = frame * angles(0, 90, 0)
	local function disc(name, r, depth, finish)
		return Finish.Part(parent, name, V(depth, r * 2, r * 2), flat, finish, Enum.PartType.Cylinder)
	end
	disc("GearBody", radius * 0.94, thickness, look)
	disc("GearRecess", radius * 0.74, thickness * 1.12, "Dark")
	disc("GearHub", radius * 0.26, thickness * 1.6, look)
	disc("GearPin", radius * 0.1, thickness * 1.9, "Iron")
	teethPairs = teethPairs or 6
	for index = 0, teethPairs - 1 do
		local bar = Finish.Part(parent, "GearTooth", V(radius * 2.24, radius * 0.27, thickness * 0.96), frame * angles(0, 0, index * 180 / teethPairs), look)
		turning(bar, frame.Position, axis, speed)
	end
	for index = 0, 2 do
		local bar = Finish.Part(parent, "GearSpoke", V(radius * 1.6, radius * 0.16, thickness * 1.24), frame * angles(0, 0, index * 60), look)
		turning(bar, frame.Position, axis, speed)
	end
end
Steampunk.Gear = gear
Steampunk.Turning = turning
Steampunk.Lamp = lamp
Steampunk.Smoke = smoke

local function model(map, name)
	local object = Instance.new("Model")
	object.Name = name
	object.Parent = map
	return object
end

---------------------------------------------------------------------------

-- A small steam engine set for an empty corner.
local function buildEngine(map, position, yaw)
	local parent = model(map, "EngineSet")
	local frame = CF(position) * angles(0, yaw, 0)
	local function part(name, size, offset, look, shape)
		return Finish.Part(parent, name, size, frame * (typeof(offset) == "CFrame" and offset or CF(offset)), look, shape)
	end
	local function at(x, y, z)
		return (frame * CF(x, y, z)).Position
	end
	part("EngineBase", V(16, 0.7, 9), V(0, 0.35, 0), "Block")
	part("EngineBaseTrim", V(15.4, 0.2, 8.4), V(0, 0.8, 0), "Brass")
	-- Boiler on cradles
	part("Boiler", V(8.4, 4, 4), V(-1.6, 3.5, 1), "Iron", Enum.PartType.Cylinder)
	for _, x in ipairs({ -5, -2.6, -0.2, 2 }) do
		part("BoilerBand", V(0.36, 4.25, 4.25), V(x, 3.5, 1), "Brass", Enum.PartType.Cylinder)
	end
	for _, x in ipairs({ -4.4, 1.2 }) do
		part("BoilerCradle", V(1, 1.7, 4.2), V(x, 1.6, 1), "Block")
	end
	part("FireDoorRim", V(0.4, 2.4, 2.4), V(-5.85, 3.3, 1), "Brass", Enum.PartType.Cylinder)
	local fire = part("FireDoor", V(0.5, 1.6, 1.6), V(-5.88, 3.3, 1), "Lamp", Enum.PartType.Cylinder)
	lamp(fire, 14, 0.8)
	part("BoilerDome", V(2.2, 2.2, 2.2), V(-3.4, 5.5, 1), "Copper", Enum.PartType.Ball)
	-- Chimney
	part("ChimneyFoot", V(2.4, 0.7, 2.4), V(1.2, 5.6, 1), "Brass")
	Finish.Column(parent, "Chimney", 0.85, 7, at(1.2, 9.2, 1), "Iron")
	Finish.Column(parent, "ChimneyBand", 1, 0.3, at(1.2, 9.4, 1), "Copper")
	local cap = Finish.Column(parent, "ChimneyCap", 1.25, 0.8, at(1.2, 12.9, 1), "Brass")
	smoke(cap, 3, 1, 4)
	-- Gear train
	gear(parent, frame * CF(4.9, 3.8, -1.6), 2.9, 0.8, 0.7, "Copper", 6)
	gear(parent, frame * CF(1.35, 5, -1.6), 1.45, 0.7, -1.4, "Brass", 4)
	part("GearStand", V(1, 3.6, 1), V(4.9, 2.4, -0.6), "Iron")
	-- Pipes with a red valve wheel and two gauges
	Finish.Rod(parent, "EnginePipe", 0.4, at(-3.4, 6.4, 1), at(-3.4, 7.6, 1), "Copper")
	Finish.Rod(parent, "EnginePipe", 0.4, at(-3.4, 7.6, 1), at(-3.4, 7.6, -2.8), "Copper")
	Finish.Rod(parent, "EnginePipe", 0.4, at(-3.4, 7.6, -2.8), at(-3.4, 0.9, -2.8), "Copper")
	for _, y in ipairs({ 1, 7.6 }) do
		part("PipeElbow", Vector3.one * 1.05, V(-3.4, y, -2.8), "Brass", Enum.PartType.Ball)
	end
	part("PipeElbow", Vector3.one * 1.05, V(-3.4, 7.6, 1), "Brass", Enum.PartType.Ball)
	for index = 0, 1 do
		local wheel = part("Valve", V(1.9, 0.24, 0.24), CF(-3.4, 4, -3.5) * angles(0, 0, index * 90), "Copper")
		wheel.Color = Color3.fromRGB(150, 44, 36)
	end
	for index, x in ipairs({ -1.6, 0.2 }) do
		part("GaugeRim", V(0.4, 1.4, 1.4), CF(x, 4.4, -1.3) * angles(0, 90, 0), "Brass", Enum.PartType.Cylinder)
		part("GaugeFace", V(0.46, 1.1, 1.1), CF(x, 4.4, -1.33) * angles(0, 90, 0), "Ivory", Enum.PartType.Cylinder)
		part("GaugeNeedle", V(0.09, 0.5, 0.05), CF(x, 4.4, -1.6) * angles(0, 0, index * 50 - 60) * CF(0, 0.2, 0), "Screen")
	end
	-- Barrels
	for index, spot in ipairs({ V(6.4, 0.9, 2.6), V(4.6, 0.9, 3) }) do
		local height = 2.4 + index * 0.3
		Finish.Column(parent, "Barrel", 0.95, height, at(spot.X, spot.Y + height / 2, spot.Z), "Wood")
		for _, share in ipairs({ 0.22, 0.78 }) do
			Finish.Column(parent, "BarrelHoop", 1.02, 0.16, at(spot.X, spot.Y + height * share, spot.Z), "Iron")
		end
	end
end

-- Two hanging gas lamps on a tall iron post.
local function buildStreetLamp(parent, foot, yaw)
	local frame = CF(foot) * angles(0, yaw, 0)
	local function at(x, y)
		return (frame * CF(x, y, 0)).Position
	end
	Finish.Column(parent, "LampFoot", 1, 0.5, at(0, 0.25), "Block")
	Finish.Column(parent, "LampFootRing", 0.75, 0.5, at(0, 0.7), "Brass")
	Finish.Column(parent, "LampPost", 0.27, 11, at(0, 5.5), "Iron")
	Finish.Column(parent, "LampPostRing", 0.42, 0.3, at(0, 3.4), "Brass")
	Finish.Column(parent, "LampPostRing", 0.42, 0.3, at(0, 9.6), "Brass")
	Finish.Rod(parent, "LampArm", 0.14, at(-2.1, 10.6), at(2.1, 10.6), "Copper")
	Finish.Part(parent, "LampTip", Vector3.one * 0.7, CF(at(0, 11.3)), "Brass", Enum.PartType.Ball)
	for _, x in ipairs({ -2.1, 2.1 }) do
		Finish.Rod(parent, "LampBrace", 0.09, at(x * 0.15, 9.4), at(x * 0.75, 10.5), "Copper")
		Finish.Column(parent, "LampHood", 0.72, 0.24, at(x, 10.1), "Copper")
		Finish.Part(parent, "LampGlass", V(0.72, 1, 0.72), CF(at(x, 9.5)), "Lamp")
		Finish.Column(parent, "LampBase", 0.45, 0.2, at(x, 8.92), "Brass")
	end
	local source = Finish.Part(parent, "LampSource", Vector3.one * 0.2, CF(at(0, 9.4)), "Lamp")
	source.Transparency = 1
	source.CanCollide = false
	lamp(source, 32, 1.1)
end

local BRICKS = { Color3.fromRGB(112, 66, 52), Color3.fromRGB(94, 60, 54), Color3.fromRGB(104, 80, 66), Color3.fromRGB(84, 70, 70) }

-- A brick factory for the skyline: lit window bands, a saw-tooth roof, a tank
-- and smoking chimneys. `frame` looks toward the plaza.
local function buildFactory(parent, frame, width, depth, height, random)
	local brick = BRICKS[random:NextInteger(1, #BRICKS)]
	local function part(name, size, offset, look, shape)
		return Finish.Part(parent, name, size, frame * (typeof(offset) == "CFrame" and offset or CF(offset)), look, shape)
	end
	local body = part("FactoryWall", V(width, height, depth), V(0, height / 2, 0), "Block")
	body.Material, body.Color = Enum.Material.Brick, brick
	part("FactoryPlinth", V(width + 1.4, 3, depth + 1.4), V(0, 1.5, 0), "Block")
	part("FactoryCornice", V(width + 1.6, 1, depth + 1.6), V(0, height, 0), "Iron")
	local bays = math.max(3, math.floor(width / 9))
	for index = 0, bays do
		local pier = part("FactoryPier", V(1.3, height, 0.9), V((index / bays - 0.5) * (width - 1.3), height / 2, -depth / 2 - 0.3), "Block")
		pier.Material, pier.Color = Enum.Material.Brick, brick:Lerp(Color3.new(0, 0, 0), 0.18)
	end
	local floors = math.max(2, math.floor((height - 5) / 9))
	for level = 1, floors do
		local y = 3 + (level - 0.45) * (height - 5) / floors
		for bay = 1, bays do
			local lit = random:NextNumber() < 0.62
			local pane = part("FactoryWindow", V((width - 2) / bays - 3.2, 4.6, 0.3), V(((bay - 0.5) / bays - 0.5) * (width - 1.3), y, -depth / 2 - 0.1), lit and "Lamp" or "Screen")
			if lit then
				pane.Color = Color3.fromRGB(176, 104, 44):Lerp(Color3.fromRGB(120, 74, 38), random:NextNumber())
			end
			pane.CastShadow = false
		end
		-- One rail across all windows of a floor reads as their glazing bars.
		part("FactoryBar", V(width - 2, 0.3, 0.4), V(0, y, -depth / 2 - 0.2), "Iron")
	end
	local teeth = math.max(2, math.floor(width / 15))
	for index = 1, teeth do
		local wedge = Instance.new("WedgePart")
		wedge.Name = "FactoryRoof"
		wedge.Size = V(depth, 6, width / teeth)
		wedge.CFrame = frame * CF(((index - 0.5) / teeth - 0.5) * width, height + 3.4, 0) * angles(0, 90, 0)
		wedge.Anchored = true
		Finish.Set(wedge, "Iron")
		wedge.Parent = parent
	end
	-- Chimneys
	for index = 1, random:NextInteger(1, 2) do
		local x = (index == 1 and -1 or 1) * width * random:NextNumber(0.2, 0.36)
		local tall = random:NextNumber(18, 34)
		local foot = (frame * CF(x, height, depth * 0.2)).Position
		local stack = Finish.Column(parent, "FactoryStack", 2.2, tall, foot + V(0, tall / 2, 0), "Block")
		stack.Material, stack.Color = Enum.Material.Brick, brick:Lerp(Color3.new(0, 0, 0), 0.1)
		Finish.Column(parent, "FactoryStackBand", 2.5, 0.8, foot + V(0, tall * 0.72, 0), "Iron")
		smoke(Finish.Column(parent, "FactoryStackCap", 2.7, 1.4, foot + V(0, tall, 0), "Copper"), 2.2, 3, 7)
	end
	-- Water tank on legs, and pipes down the wall
	if random:NextNumber() < 0.6 then
		local tank = frame * CF(width * 0.05, height + 6, -depth * 0.12)
		for _, corner in ipairs({ V(-2.6, 0, -2.6), V(2.6, 0, -2.6), V(-2.6, 0, 2.6), V(2.6, 0, 2.6) }) do
			Finish.Part(parent, "TankLeg", V(0.5, 7, 0.5), tank * CF(corner + V(0, 2, 0)), "Iron")
		end
		Finish.Column(parent, "Tank", 3.8, 6, (tank * CF(0, 8, 0)).Position, "Wood")
		Finish.Column(parent, "TankHoop", 3.95, 0.4, (tank * CF(0, 6.6, 0)).Position, "Iron")
		Finish.Column(parent, "TankHoop", 3.95, 0.4, (tank * CF(0, 9.6, 0)).Position, "Iron")
		Finish.Column(parent, "TankLid", 4.2, 0.5, (tank * CF(0, 11.2, 0)).Position, "Copper")
	end
	local pipeX = width * 0.5 + 0.9
	Finish.Rod(parent, "FactoryPipe", 0.6, (frame * CF(pipeX, 0, -depth * 0.3)).Position, (frame * CF(pipeX, height * 0.86, -depth * 0.3)).Position, "Copper")
	if random:NextNumber() < 0.55 then
		gear(parent, frame * CF(-width * 0.5 + 6, height * 0.7, -depth / 2 - 0.9), 4.6, 0.8, random:NextNumber(0.2, 0.4), "Copper", 6)
	end
end

local function buildSkyline(map)
	local parent = model(map, "Skyline")
	local random = Random.new(1887)
	for _, side in ipairs({ 1, -1 }) do
		for index = -3, 3 do
			local width, depth, height = random:NextNumber(44, 66), random:NextNumber(20, 27), random:NextNumber(24, 48)
			local position = CENTER + V(index * 98 + random:NextNumber(-8, 8), -1.6, side * (443 + random:NextNumber(0, 8)))
			-- Trees that stood here make room.
			for _, piece in ipairs(map:GetDescendants()) do
				if piece:IsA("BasePart") and (string.find(piece.Name, "^tree_") or piece.Name == "Bush") then
					local offset = piece.Position - position
					if math.abs(offset.X) < width / 2 + 8 and math.abs(offset.Z) < depth / 2 + 10 then
						piece:Destroy()
					end
				end
			end
			buildFactory(parent, CFrame.lookAlong(position, V(0, 0, -side)), width, depth, height, random)
		end
	end
end

-- Benches and planters, so the open plaza has places to stop.
local function furnish(map)
	local parent = model(map, "PlazaFurniture")
	local function bench(position, yaw)
		local frame = CF(position) * angles(0, yaw, 0)
		for index = 0, 2 do
			Finish.Part(parent, "BenchSeat", V(6, 0.2, 0.52), frame * CF(0, 1.7, -0.6 + index * 0.6), "Wood")
		end
		for index = 0, 1 do
			Finish.Part(parent, "BenchBack", V(6, 0.5, 0.18), frame * CF(0, 2.5 + index * 0.7, 1.05 + index * 0.12) * angles(-10, 0, 0), "Wood")
		end
		for _, x in ipairs({ -2.5, 2.5 }) do
			Finish.Part(parent, "BenchLeg", V(0.3, 1.6, 1.8), frame * CF(x, 0.8, 0), "Iron")
			Finish.Part(parent, "BenchArm", V(0.26, 2, 0.3), frame * CF(x, 2.5, 1.2), "Iron")
			Finish.Part(parent, "BenchRest", V(0.34, 0.2, 1.7), frame * CF(x, 2.6, 0.2), "Copper")
		end
	end
	local function planter(position, size)
		Finish.Part(parent, "Planter", V(size, 1.7, size), CF(position + V(0, 0.85, 0)), "Block")
		Finish.Part(parent, "PlanterRim", V(size + 0.4, 0.3, size + 0.4), CF(position + V(0, 1.75, 0)), "Copper")
		Finish.Part(parent, "PlanterSoil", V(size - 0.5, 0.2, size - 0.5), CF(position + V(0, 1.85, 0)), "Wood").Material = Enum.Material.Ground
		for index, spot in ipairs({ V(-0.22, 0, -0.18), V(0.24, 0, 0.1), V(-0.04, 0.12, 0.25) }) do
			local bush = Finish.Part(parent, "PlanterBush", Vector3.one * size * (0.5 + index * 0.04), CF(position + V(spot.X * size, 2.3 + spot.Y * size, spot.Z * size)), "Leaves", Enum.PartType.Ball)
			bush.Color = bush.Color:Lerp(Color3.fromRGB(130, 160, 80), index * 0.08)
			bush.CanCollide = false
		end
	end
	-- The shop terrace: an engine in the middle, seats beside the shops
	buildEngine(map, V(-934, FLOOR, -98.55) + SHIFT, 90)
	for _, side in ipairs({ -1, 1 }) do
		planter(V(-908, FLOOR, -98.55 + side * 25) + SHIFT, 4.6)
		bench(V(-908, FLOOR, -98.55 + side * 15) + SHIFT, 90)
		planter(V(-908, FLOOR, -98.55 + side * 96) + SHIFT, 5)
		bench(V(-908, FLOOR, -98.55 + side * 106) + SHIFT, 90)
		buildStreetLamp(parent, V(-905, FLOOR, -98.55 + side * 32) + SHIFT, 90)
		buildStreetLamp(parent, V(-905, FLOOR, -98.55 + side * 116) + SHIFT, 90)
	end
	for _, x in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -1, 1 }) do
			planter(CENTER + V(x * 50, 0, z * 42), 5)
			bench(CENTER + V(x * 60, 0, z * 43), z == 1 and 0 or 180)
			planter(CENTER + V(x * 150, 0, z * 52), 6)
			bench(CENTER + V(x * 162, 0, z * 53), z == 1 and 0 or 180)
			planter(CENTER + V(x * 174, 0, z * 52), 6)
		end
	end
end

function Steampunk.Build(map)
	for _, spot in ipairs({ { 205, 62, 180 }, { -205, 62, 180 }, { 205, -66, 0 }, { -205, -66, 0 } }) do
		buildEngine(map, CENTER + V(spot[1], 0, spot[2]), spot[3])
	end
	local lamps = model(map, "StreetLamps")
	for _, x in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -1, 1 }) do
			for _, spot in ipairs({ { 92, 60, 0 }, { 104, 147, 0 }, { 302, 62, 90 }, { 302, 150, 90 } }) do
				buildStreetLamp(lamps, CENTER + V(spot[1] * x, 0, spot[2] * z), spot[3])
			end
		end
	end
	furnish(map)
	buildSkyline(map)
end

return Steampunk
