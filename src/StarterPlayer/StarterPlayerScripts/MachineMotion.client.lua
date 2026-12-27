-- Moves the machines in every factory lot: gears, belts, the bucket elevator,
-- the drill, the crusher and the steam engine.
--
-- The lot model is skinned to bones named "anim_*". Each one is posed here on
-- the client, so motion is smooth, costs the server nothing, and works in a
-- published game (the clips inside the model only ever played in Studio, and
-- moved the belts backwards).
--
-- Directions use the lot's own axes: +X is toward the drill, -X toward the
-- refined bin, +Y is up. A positive turn around Z rolls the top of a wheel
-- toward -X, which is the way stones travel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local GEAR = 2.1 -- radians per second of the big gears at full speed
local ROLLER_RADIUS = 0.7
local ELEVATOR_SPEED = 3.6 -- studs per second
local IDLE = 0.2 -- how fast machines turn while they have nothing to do
local VIEW_DISTANCE = 260
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

-- { axis, radians per second }. Meshing gears turn opposite ways, and the
-- small ones twice as fast.
local EXTRACTOR_SPINS = {
	anim_auger_spin = { Y, GEAR * 2 },
	anim_drive_shaft_spin = { X, GEAR * 2 },
	anim_gear_idler_spin = { Z, GEAR * 2 },
	anim_gear_main_spin = { Z, -GEAR },
	anim_gear_lift_spin = { Z, GEAR * 2 },
	anim_flywheel_spin = { Z, -GEAR },
	anim_bin_handwheel_spin = { Z, GEAR * 0.4 },
	anim_drive_shard_spin = { Y, GEAR },
}
local REFINERY_SPINS = {
	anim_crusher_cross_shaft_spin = { Z, -GEAR * 2 },
	-- The two crusher rollers turn inward, pulling stones down between them.
	anim_crusher_roller_spin = { Z, GEAR * 2 },
	anim_crusher_roller_spin2 = { Z, -GEAR * 2 },
	anim_line_shaft_spin = { X, -GEAR * 2 },
	anim_screw_pulley_spin = { X, -GEAR * 2 },
	anim_feed_screw_spin = { Vector3.new(-0.607, 0.795, 0), GEAR * 2 },
	anim_governor_spin = { Y, GEAR * 2 },
	anim_refinery_gear_main_spin = { Z, GEAR },
	anim_refinery_gear_pinion_spin = { Z, -GEAR * 2 },
	anim_refinery_flywheel_spin = { Z, GEAR },
	anim_refinery_shard_spin = { Y, GEAR },
}
local ALWAYS_SPINS = {
	anim_platform_disc_spin = { Y, 0.9 },
	anim_conveyor_in_roller_drive_spin = { Z, Config.BeltSpeed.Raw / ROLLER_RADIUS },
	anim_conveyor_in_roller_tail_spin = { Z, Config.BeltSpeed.Raw / ROLLER_RADIUS },
	anim_conveyor_out_roller_drive_spin = { Z, Config.BeltSpeed.Refined / ROLLER_RADIUS },
	anim_conveyor_out_roller_tail_spin = { Z, Config.BeltSpeed.Refined / ROLLER_RADIUS },
}
-- { bone, axis, degrees at full swing }
local EXTRACTOR_SWINGS = { { "anim_bin_gate_swing", Z, -26 } }
local REFINERY_SWINGS = {
	{ "anim_intake_gate_swing", Z, -30 },
	{ "anim_output_gate_swing", Z, -28 },
	{ "anim_gauge_needle_swing", Z, 70 },
	{ "anim_gauge_needle_swing2", Z, 55 },
}

---------------------------------------------------------------------------

local function newBone(bone)
	return { Bone = bone, Rest = bone.WorldCFrame }
end

-- Poses a bone from its rest pose. The bones hang on a root that never moves.
local function pose(item, world)
	item.Bone.Transform = item.Rest:Inverse() * world
end

local function turned(item, axis, angle)
	return CFrame.new(item.Rest.Position) * CFrame.fromAxisAngle(axis, angle) * item.Rest.Rotation
end

-- An endless belt around two wheels. `from` to `to` is the side facing `up`.
local function newLoop(items, from, to, up)
	local along = (to - from).Unit
	local length = (to - from).Magnitude
	local radius
	for _, item in ipairs(items) do
		local offset = item.Rest.Position - from
		local x, h = offset:Dot(along), offset:Dot(up)
		if x > 0.2 and x < length - 0.2 then
			radius = math.max(radius or 0, math.abs(h))
		end
	end
	radius = radius or ROLLER_RADIUS
	local arc = math.pi * radius
	local loop = {
		Items = items, From = from, Along = along, Up = up, Side = up:Cross(along),
		Length = length, Radius = radius, Arc = arc, Total = 2 * (length + arc),
	}

	-- Place `distance` along the loop: position and how far it has turned.
	function loop:At(distance)
		distance %= self.Total
		if distance < self.Length then
			return self.From + self.Along * distance + self.Up * self.Radius, 0
		end
		distance -= self.Length
		if distance < self.Arc then
			local angle = distance / self.Radius
			return self.From + self.Along * (self.Length + math.sin(angle) * self.Radius) + self.Up * math.cos(angle) * self.Radius, angle
		end
		distance -= self.Arc
		if distance < self.Length then
			return self.From + self.Along * (self.Length - distance) - self.Up * self.Radius, math.pi
		end
		local angle = (distance - self.Length) / self.Radius
		return self.From - self.Along * math.sin(angle) * self.Radius - self.Up * math.cos(angle) * self.Radius, math.pi + angle
	end

	-- Where each piece starts: the closest place on the loop to its rest pose.
	for _, item in ipairs(items) do
		local best = math.huge
		for step = 0, 199 do
			local distance = step / 200 * loop.Total
			local position, angle = loop:At(distance)
			local gap = (position - item.Rest.Position).Magnitude
			if gap < best then
				best = gap
				item.Start = distance
				item.StartAngle = angle
			end
		end
		item.Level = CFrame.fromAxisAngle(loop.Side, -item.StartAngle) * item.Rest.Rotation
	end
	return loop
end

local function moveLoop(loop, travelled)
	for _, item in ipairs(loop.Items) do
		local position, angle = loop:At(item.Start + travelled)
		pose(item, CFrame.new(position) * CFrame.fromAxisAngle(loop.Side, angle) * item.Level)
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
	local root = lot:WaitForChild("RootPart", 40)
	root = root and root:WaitForChild("rig_root", 40)
	if not root then
		warn("Machine motion needs rig_root in", lot.Name)
		return
	end
	local bones = {}
	for _, bone in ipairs(root:GetDescendants()) do
		if bone:IsA("Bone") then
			bones[bone.Name] = newBone(bone)
		end
	end
	-- The model faces backwards inside its own root.
	local facing = root.WorldCFrame.Rotation * CFrame.Angles(0, math.pi, 0)
	local function axis(vector)
		return facing:VectorToWorldSpace(vector).Unit
	end

	local machine = { Lot = lot, Center = root.WorldPosition, Clocks = { Extractor = 0, Refinery = 0, Always = 0 }, Speeds = { Extractor = IDLE, Refinery = IDLE, Always = 1 }, Spins = {}, Swings = {}, LastWork = -100 }
	local function addSpins(group, list)
		for name, data in pairs(list) do
			if bones[name] then
				table.insert(machine.Spins, { Item = bones[name], Group = group, Axis = axis(data[1]), Speed = data[2] })
			end
		end
	end
	addSpins("Extractor", EXTRACTOR_SPINS)
	addSpins("Refinery", REFINERY_SPINS)
	addSpins("Always", ALWAYS_SPINS)
	local function addSwings(group, list)
		for _, data in ipairs(list) do
			if bones[data[1]] then
				table.insert(machine.Swings, { Item = bones[data[1]], Group = group, Axis = axis(data[2]), Angle = math.rad(data[3]) })
			end
		end
	end
	addSwings("Extractor", EXTRACTOR_SWINGS)
	addSwings("Refinery", REFINERY_SWINGS)

	local function collect(prefix)
		local items = {}
		for name, item in pairs(bones) do
			if string.match(name, "^" .. prefix .. "%d+$") then
				table.insert(items, item)
			end
		end
		return items
	end
	local function place(name)
		return bones[name].Rest.Position
	end
	if bones.anim_conveyor_in_roller_drive_spin and bones.anim_conveyor_in_roller_tail_spin then
		machine.RawBelt = newLoop(collect("anim_conveyor_in_slat_"), place("anim_conveyor_in_roller_drive_spin"), place("anim_conveyor_in_roller_tail_spin"), Y)
	end
	if bones.anim_conveyor_out_roller_drive_spin and bones.anim_conveyor_out_roller_tail_spin then
		machine.RefinedBelt = newLoop(collect("anim_conveyor_out_slat_"), place("anim_conveyor_out_roller_drive_spin"), place("anim_conveyor_out_roller_tail_spin"), Y)
	end
	local lower, upper = bones.anim_elevator_sprocket_lower_spin, bones.anim_elevator_sprocket_upper_spin
	if lower and upper then
		-- Full buckets climb the upper side and empty into the bin.
		local along = (upper.Rest.Position - lower.Rest.Position).Unit
		machine.Elevator = newLoop(collect("anim_bucket_"), lower.Rest.Position, upper.Rest.Position, axis(Z):Cross(along) * -1)
		for _, sprocket in ipairs({ lower, upper }) do
			table.insert(machine.Spins, { Item = sprocket, Group = "Extractor", Axis = machine.Elevator.Side, Speed = ELEVATOR_SPEED / machine.Elevator.Radius })
		end
	end

	-- Steam engine: the pin on the flywheel drives the rod, the rod the piston.
	local pin = lot:FindFirstChild("conrod_pin")
	local wheel, piston, rod = bones.anim_refinery_flywheel_spin, bones.anim_piston_rod_slide, bones.anim_connecting_rod_swing
	if pin and wheel and piston and rod then
		local crank = (pin.Position - wheel.Rest.Position).Magnitude
		machine.Engine = {
			Piston = piston, Rod = rod, Crank = crank, Right = axis(X), Axis = axis(Z),
			RodLength = (rod.Rest.Position - pin.Position).Magnitude,
		}
	end
	machine.Piston = piston and piston.Rest.Position or root.WorldPosition
	machine.Rune = bones.anim_platform_rune_spin
	machine.Up = axis(Y)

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
	local function addEffect(group, name, bone, offset, color, range, brightness, emitters)
		if not bones[bone] then
			return
		end
		local part, light = effectPoint(name, place(bone) + facing:VectorToWorldSpace(offset), color, range)
		local effect = { Group = group, Light = light, Brightness = brightness, Emitters = {} }
		for _, props in ipairs(emitters) do
			table.insert(effect.Emitters, emitter(part, props))
		end
		table.insert(machine.Effects, effect)
		lot.Destroying:Connect(function()
			part:Destroy()
		end)
	end
	local drillDust = table.clone(smoke)
	drillDust.Rate = 16
	drillDust.Color = ColorSequence.new(Color3.fromRGB(150, 124, 98))
	addEffect("Extractor", "DrillEffects", "anim_auger_spin", Vector3.new(0, 1.4, 0), Color3.fromRGB(255, 176, 92), 18, 0.35, {
		drillDust,
		{ Texture = SPARKLE, Rate = 9, Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(6, 12), SpreadAngle = Vector2.new(70, 70), Size = NumberSequence.new(0.35, 0), Color = ColorSequence.new(Color3.fromRGB(255, 190, 90)), LightEmission = 1, Acceleration = Vector3.new(0, -25, 0) },
	})
	addEffect("Extractor", "GearLight", "anim_flywheel_spin", Vector3.new(0, 1, -6), Color3.fromRGB(255, 190, 120), 24, 0.22, {})
	local crusherDust = table.clone(smoke)
	crusherDust.Rate = 14
	crusherDust.Color = ColorSequence.new(Color3.fromRGB(170, 160, 150))
	addEffect("Refinery", "CrusherEffects", "anim_crusher_roller_spin", Vector3.new(-1, 1.6, 0), Color3.fromRGB(255, 120, 50), 14, 0.5, {
		crusherDust,
		{ Texture = SPARKLE, Rate = 14, Lifetime = NumberRange.new(0.3, 0.8), Speed = NumberRange.new(5, 11), SpreadAngle = Vector2.new(50, 50), Size = NumberSequence.new(0.4, 0), Color = ColorSequence.new(Color3.fromRGB(255, 150, 60)), LightEmission = 1, Acceleration = Vector3.new(0, -22, 0) },
	})
	addEffect("Refinery", "EngineLight", "anim_refinery_flywheel_spin", Vector3.new(4, 3, -5), Color3.fromRGB(255, 190, 120), 22, 0.2, {})
	local chimney = lot:FindFirstChild("chimney_cap", true)
	machine.Steam = chimney and chimney:FindFirstChild("FactorySteam")

	-- Sounds that get louder and faster together with the machine.
	machine.Loops = {}
	local function addLoop(group, name, bone)
		if bones[bone] then
			local sound = Sounds.Loop(place(bone), name)
			table.insert(machine.Loops, { Group = group, Sound = sound, Volume = sound.Volume, Speed = sound.PlaybackSpeed })
			lot.Destroying:Connect(function()
				sound.Parent:Destroy()
			end)
		end
	end
	addLoop("Extractor", "Drill", "anim_auger_spin")
	addLoop("Extractor", "Gears", "anim_flywheel_spin")
	addLoop("Refinery", "Boiler", "anim_crusher_roller_spin")
	addLoop("Always", "LotBelt", "anim_conveyor_in_roller_tail_spin")
	addLoop("Always", "LotBelt", "anim_conveyor_out_roller_tail_spin")

	machines[lot] = machine
	lot.Destroying:Connect(function()
		machines[lot] = nil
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
	for _, loop in ipairs(machine.Loops) do
		local speed = machine.Speeds[loop.Group]
		loop.Sound.Volume = loop.Volume * (0.25 + 0.75 * speed)
		loop.Sound.PlaybackSpeed = loop.Speed * (0.7 + 0.3 * speed)
	end
	if machine.Steam then
		machine.Steam.Rate = 2 + 5 * machine.Speeds.Refinery
	end
	-- One puff from the chimney for every stroke of the piston.
	local stroke = math.floor(machine.Clocks.Refinery * GEAR / (2 * math.pi))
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
		local open = (1 - math.cos(clocks[swing.Group] * GEAR)) / 2
		pose(swing.Item, turned(swing.Item, swing.Axis, swing.Angle * open))
	end
	if machine.RawBelt then
		moveLoop(machine.RawBelt, clocks.Always * Config.BeltSpeed.Raw)
	end
	if machine.RefinedBelt then
		moveLoop(machine.RefinedBelt, clocks.Always * Config.BeltSpeed.Refined)
	end
	if machine.Elevator then
		moveLoop(machine.Elevator, clocks.Extractor * ELEVATOR_SPEED)
	end

	local engine = machine.Engine
	if engine then
		local angle = clocks.Refinery * GEAR
		local rise = engine.Crank * math.sin(angle)
		local reach = math.sqrt(engine.RodLength ^ 2 - rise ^ 2)
		local slide = engine.Right * (engine.Crank * (1 - math.cos(angle)) + reach - engine.RodLength)
		pose(engine.Piston, engine.Piston.Rest + slide)
		pose(engine.Rod, turned(engine.Rod, engine.Axis, math.asin(rise / engine.RodLength)) + slide)
	end
	if machine.Rune then
		pose(machine.Rune, turned(machine.Rune, machine.Up, -clocks.Always * 1.8) + machine.Up * math.sin(clocks.Always * 1.6) * 0.35)
	end
end

RunService.PreSimulation:Connect(function(dt)
	for _, machine in pairs(machines) do
		update(machine, dt)
	end
end)

local lotFolder = workspace:WaitForChild("StoneboundLots")
lotFolder.ChildAdded:Connect(setup)
for _, lot in ipairs(lotFolder:GetChildren()) do
	task.spawn(setup, lot)
end
