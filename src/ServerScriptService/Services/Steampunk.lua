-- The steampunk set pieces around the map: engine sets, street lamps, benches
-- and planters.
--
-- Turning pieces get the "MapMotion" tag with Motion "Turn"; clients move
-- them. Lights and smoke get the tag "Decor", so the GraphicsQuality script
-- on each client can thin them out.

local CollectionService = game:GetService("CollectionService")
local MapPieces = require(script.Parent.MapPieces)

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

Steampunk.Turning = turning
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
	local frame = CF(position) * angles(0, yaw, 0)
	local engine = MapPieces.Place(map, "Engine", frame)
	if not engine then
		return
	end
	engine.Name = "EngineSet"
	for _, piece in ipairs(engine:GetChildren()) do
		if piece:GetAttribute("Move") then
			turning(piece, frame:PointToWorldSpace(piece:GetAttribute("Pivot")), frame:VectorToWorldSpace(piece:GetAttribute("Axis")), piece:GetAttribute("Speed"))
		end
	end
	smoke(engine.Marks.Smoke, 3, 1, 4)
end

-- Two hanging gas lamps on a tall iron post.
local function buildStreetLamp(parent, foot, yaw)
	MapPieces.Place(parent, "Lamp", CF(foot) * angles(0, yaw, 0))
end

-- Benches and planters, so the open plaza has places to stop.
local function furnish(map)
	local parent = model(map, "PlazaFurniture")
	local function bench(position, yaw)
		MapPieces.Place(parent, "Bench", CF(position) * angles(0, yaw, 0))
	end
	local function planter(position, size)
		MapPieces.Place(parent, "Planter", CF(position) * angles(0, position.X * 40, 0), size / 5)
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
end

return Steampunk
