-- Moves the machines in every factory lot: gears, belts, the bucket lift, the
-- drill, the crusher and the steam engine.
--
-- Every moving piece says what it does in its attributes (see MachineModels):
-- Move, Axis, Speed (radians per second, degrees for swings) and Clock (which
-- machine it runs with). A piece turns around its own position. The motion runs
-- here on the client, so it is smooth and costs the server nothing.
--
-- Directions are those of the row the machines were modeled in: +X is toward the drill, -X toward the
-- refined bin, +Y is up.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local LotSpace = require(ReplicatedStorage.Shared.LotSpace)

local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local SWING = 2.1 -- radians per second of gauges and strokes at full speed
local ELEVATOR_SPEED = 3.6 -- studs per second
local IDLE = 0.2 -- how fast machines turn while they have nothing to do
local VIEW_DISTANCE = 260
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

-- Loops of buckets and slats: the marks they run between, their machine and speed.
local LOOPS = {
	{ Move = "Bucket", Clock = "Extractor", Speed = ELEVATOR_SPEED },
	{ Move = "RawSlat", Clock = "Always", Speed = Config.BeltSpeed.Raw },
	{ Move = "RefinedSlat", Clock = "Always", Speed = Config.BeltSpeed.Refined },
}

---------------------------------------------------------------------------

-- Where the pieces go this frame; they are all moved in one call.
local moved, frames = {}, {}
local function pose(item, frame)
	table.insert(moved, item.Part)
	table.insert(frames, frame)
end

local function turned(item, axis, angle)
	return CFrame.new(item.Rest.Position) * CFrame.fromAxisAngle(axis, angle) * item.Rest.Rotation
end

-- An endless belt around two wheels, from one mark to the other on its upper side.
local function newLoop(from, to, radius)
	local along = (to - from).Unit
	local side = Y:Cross(along).Unit
	local up = along:Cross(side)
	local length = (to - from).Magnitude
	local arc = math.pi * radius
	local loop = { Items = {}, Side = side, Total = 2 * (length + arc), Level = CFrame.fromMatrix(Vector3.zero, -along, up) }

	-- Place `distance` along the loop: position and how far it has turned.
	function loop:At(distance)
		distance %= self.Total
		if distance < length then
			return from + along * distance + up * radius, 0
		end
		distance -= length
		if distance < arc then
			local angle = distance / radius
			return from + along * (length + math.sin(angle) * radius) + up * math.cos(angle) * radius, angle
		end
		distance -= arc
		if distance < length then
			return from + along * (length - distance) - up * radius, math.pi
		end
		local angle = (distance - length) / radius
		return from - along * math.sin(angle) * radius - up * math.cos(angle) * radius, math.pi + angle
	end
	return loop
end

local function moveLoop(loop, travelled)
	for _, item in ipairs(loop.Items) do
		local position, angle = loop:At(item.Start + travelled)
		pose(item, CFrame.new(position) * CFrame.fromAxisAngle(loop.Side, angle) * loop.Level)
	end
end

local function emitter(parent, props)
	local object = Instance.new("ParticleEmitter")
	object.Enabled = false
	for key, value in pairs(props) do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local machines = {}

local function setup(lot)
	if not LotSpace.WaitForMachines(lot) then
		return
	end
	-- From the row the machines were modeled in to the world.
	local facing = { Extractor = LotSpace.OfMachine(lot, "Extractor").Rotation, Refinery = LotSpace.OfMachine(lot, "Refinery").Rotation }
	local function mark(name)
		local part = lot:WaitForChild(name, 10)
		return part and part.Position or lot:GetPivot().Position
	end

	local machine = {
		Lot = lot, Center = mark("Section4"), Clocks = { Extractor = 0, Refinery = 0, Always = 0 }, Speeds = { Extractor = IDLE, Refinery = IDLE, Always = 1 },
		Spins = {}, Swings = {}, Loops = {}, Pistons = {}, Rods = {}, LastWork = -100, Made = {},
	}
	local byMove = {}
	local function add(part)
		local move = part:GetAttribute("Move")
		if not move or not part:GetAttribute("Machine") then
			return
		end
		local item = { Part = part, Rest = part.CFrame }
		local clock, axis, speed = part:GetAttribute("Clock"), part:GetAttribute("Axis"), part:GetAttribute("Speed")
		if move == "Spin" then
			table.insert(machine.Spins, { Item = item, Group = clock, Axis = axis, Speed = speed })
			if string.find(part.Name, "^flywheel_") then
				machine.WheelSpeed, machine.Wheel = speed, part.Position
			end
		elseif move == "Swing" then
			table.insert(machine.Swings, { Item = item, Group = clock, Axis = axis, Angle = math.rad(speed) })
		elseif move == "Piston" then
			table.insert(machine.Pistons, item)
		elseif move == "Rod" then
			table.insert(machine.Rods, item)
		else
			byMove[move] = byMove[move] or {}
			table.insert(byMove[move], item)
		end
	end
	for _, part in ipairs(lot:GetChildren()) do
		add(part)
	end
	for _, info in ipairs(LOOPS) do
		local pieces = byMove[info.Move]
		if pieces then
			local first = pieces[1].Part
			local loop = newLoop(mark(info.Move .. "From"), mark(info.Move .. "To"), first:GetAttribute("Radius"))
			for _, piece in ipairs(pieces) do
				piece.Start = (piece.Part:GetAttribute("Index") - 1) / piece.Part:GetAttribute("Count") * loop.Total
				table.insert(loop.Items, piece)
			end
			table.insert(machine.Loops, { Loop = loop, Clock = info.Clock, Speed = info.Speed })
		end
	end

	-- Steam engine: the pin on the flywheel drives the rod, the rod the piston.
	local rod = machine.Rods[1]
	if rod and machine.Wheel then
		local pin = mark("conrod_pin")
		local right = facing.Refinery:VectorToWorldSpace(X)
		machine.Engine = {
			Crank = math.abs((pin - machine.Wheel):Dot(right)), Right = right, Axis = facing.Refinery:VectorToWorldSpace(Z), RodLength = math.abs((rod.Rest.Position - pin):Dot(right)),
		}
	end
	machine.Piston = rod and rod.Rest.Position or machine.Center

	-- Dust, sparks and light that follow how hard a machine is working.
	local function effectPoint(name, position, color, range)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = Vector3.one * 0.5
		part.Position = position
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.Parent = workspace
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = range
		light.Brightness = 0
		light.Parent = part
		return part, light
	end
	local smoke = {
		Texture = SMOKE, Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(1.5, 4), SpreadAngle = Vector2.new(60, 60),
		Size = NumberSequence.new(0.8, 2.6), Transparency = NumberSequence.new(0.55, 1), Drag = 1.5, LightEmission = 0,
	}
	machine.Effects = {}
	-- Places are studs from the mark of a section.
	local function addEffect(group, name, section, offset, color, range, brightness, emitters)
		local part, light = effectPoint(name, mark(section) + facing[group]:VectorToWorldSpace(offset), color, range)
		local effect = { Group = group, Light = light, Brightness = brightness, Emitters = {} }
		for _, props in ipairs(emitters) do
			table.insert(effect.Emitters, emitter(part, props))
		end
		table.insert(machine.Effects, effect)
		table.insert(machine.Made, part)
	end
	local drillDust = table.clone(smoke)
	drillDust.Rate = 16
	drillDust.Color = ColorSequence.new(Color3.fromRGB(150, 124, 98))
	addEffect("Extractor", "DrillEffects", "Section1", Vector3.new(0, 1.4, 0), Color3.fromRGB(255, 176, 92), 18, 0.35, {
		drillDust,
		{ Texture = SPARKLE, Rate = 9, Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(6, 12), SpreadAngle = Vector2.new(70, 70), Size = NumberSequence.new(0.35, 0), Color = ColorSequence.new(Color3.fromRGB(255, 190, 90)), LightEmission = 1, Acceleration = Vector3.new(0, -25, 0) },
	})
	addEffect("Extractor", "GearLight", "Section2", Vector3.new(0, 11, -8), Color3.fromRGB(255, 190, 120), 24, 0.22, {})
	local crusherDust = table.clone(smoke)
	crusherDust.Rate = 14
	crusherDust.Color = ColorSequence.new(Color3.fromRGB(170, 160, 150))
	addEffect("Refinery", "CrusherEffects", "Section4", Vector3.new(0, 12.5, 0), Color3.fromRGB(255, 120, 50), 14, 0.5, {
		crusherDust,
		{ Texture = SPARKLE, Rate = 14, Lifetime = NumberRange.new(0.3, 0.8), Speed = NumberRange.new(5, 11), SpreadAngle = Vector2.new(50, 50), Size = NumberSequence.new(0.4, 0), Color = ColorSequence.new(Color3.fromRGB(255, 150, 60)), LightEmission = 1, Acceleration = Vector3.new(0, -22, 0) },
	})
	addEffect("Refinery", "EngineLight", "Section6", Vector3.new(3, 8, -6), Color3.fromRGB(255, 190, 120), 22, 0.2, {})
	-- The fire behind the boiler door.
	addEffect("Refinery", "FireLight", "Section5", Vector3.new(0, 4.6, -7.4), Color3.fromRGB(255, 122, 44), 13, 0.9, {})
	local chimney = lot:FindFirstChild("chimney_cap", true)
	machine.Steam = chimney and chimney:FindFirstChild("FactorySteam")

	-- Sounds that get louder and faster together with the machine.
	machine.Sounds = {}
	local function addLoop(group, name, place)
		local sound = Sounds.Loop(mark(place), name)
		table.insert(machine.Sounds, { Group = group, Sound = sound, Volume = sound.Volume, Speed = sound.PlaybackSpeed })
		table.insert(machine.Made, sound.Parent)
	end
	addLoop("Extractor", "Drill", "Section1")
	addLoop("Extractor", "Gears", "Section2")
	addLoop("Refinery", "Boiler", "Section5")
	addLoop("Always", "LotBelt", "RawSlatTo")
	addLoop("Always", "LotBelt", "RefinedSlatTo")

	machines[lot] = machine
	lot.Destroying:Connect(function()
		machines[lot] = nil
		for _, object in ipairs(machine.Made) do
			object:Destroy()
		end
	end)
end

local function update(machine, dt)
	local lot = machine.Lot
	local now = os.clock()
	if (lot:GetAttribute("RefineryQueue") or 0) > 0 then
		machine.LastWork = now
	end
	local wanted = {
		Extractor = lot:GetAttribute("ExtractorRunning") and 1 or IDLE,
		Refinery = now - machine.LastWork < 2.5 and 1 or IDLE,
	}
	for group, speed in pairs(wanted) do
		-- Heavy wheels take a moment to speed up and slow down.
		machine.Speeds[group] += (speed - machine.Speeds[group]) * math.min(1, dt * 1.4)
	end
	for group, speed in pairs(machine.Speeds) do
		machine.Clocks[group] += dt * speed
	end

	for _, effect in ipairs(machine.Effects) do
		local power = (machine.Speeds[effect.Group] - IDLE) / (1 - IDLE)
		effect.Light.Brightness = effect.Brightness * (0.45 + 0.55 * power) * (1 + math.sin(now * 11) * 0.06 * power)
		for _, item in ipairs(effect.Emitters) do
			item.Enabled = power > 0.5
		end
	end
	for _, loop in ipairs(machine.Sounds) do
		local speed = machine.Speeds[loop.Group]
		loop.Sound.Volume = loop.Volume * (0.25 + 0.75 * speed)
		loop.Sound.PlaybackSpeed = loop.Speed * (0.7 + 0.3 * speed)
	end
	if machine.Steam then
		machine.Steam.Rate = 2 + 5 * machine.Speeds.Refinery
	end
	-- One puff from the chimney for every stroke of the piston.
	local stroke = math.floor(machine.Clocks.Refinery * SWING / (2 * math.pi))
	if machine.Stroke and stroke ~= machine.Stroke and machine.Speeds.Refinery > 0.5 then
		if machine.Steam then
			machine.Steam:Emit(9)
		end
		Sounds.At(machine.Piston, "Chuff")
	end
	machine.Stroke = stroke

	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - machine.Center).Magnitude > VIEW_DISTANCE then
		return
	end

	local clocks = machine.Clocks
	for _, spin in ipairs(machine.Spins) do
		pose(spin.Item, turned(spin.Item, spin.Axis, clocks[spin.Group] * spin.Speed % (2 * math.pi)))
	end
	for _, swing in ipairs(machine.Swings) do
		local open = (1 - math.cos(clocks[swing.Group] * SWING)) / 2
		pose(swing.Item, turned(swing.Item, swing.Axis, swing.Angle * open))
	end
	for _, entry in ipairs(machine.Loops) do
		moveLoop(entry.Loop, clocks[entry.Clock] * entry.Speed)
	end

	local engine = machine.Engine
	if engine then
		local angle = clocks.Refinery * machine.WheelSpeed
		local rise = engine.Crank * math.sin(angle)
		local reach = math.sqrt(engine.RodLength ^ 2 - rise ^ 2)
		local slide = engine.Right * (engine.Crank * (1 - math.cos(angle)) + reach - engine.RodLength)
		for _, item in ipairs(machine.Pistons) do
			pose(item, item.Rest + slide)
		end
		for _, item in ipairs(machine.Rods) do
			pose(item, turned(item, engine.Axis, math.asin(rise / engine.RodLength)) + slide)
		end
	end
end

RunService.PreSimulation:Connect(function(dt)
	table.clear(moved)
	table.clear(frames)
	for _, machine in pairs(machines) do
		update(machine, dt)
	end
	if #moved > 0 then
		workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

local lotFolder = workspace:WaitForChild("StoneboundLots")
lotFolder.ChildAdded:Connect(setup)
for _, lot in ipairs(lotFolder:GetChildren()) do
	task.spawn(setup, lot)
end
