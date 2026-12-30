-- Everything that moves on the shared map: the transit belts, the Event Forge,
-- the shops, the exchange scale, vents, waterfalls and trees.
--
-- The server (MapRuntime) tags moving pieces with "MapMotion" and stores their
-- rest pose. Poses are a function of the shared server clock, so all players
-- see the same thing, and are set every frame, only for pieces near the camera.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Sounds = require(ReplicatedStorage.Shared.Sounds)

local map = workspace:WaitForChild("StoneboundMap", 30)
if not map then
	warn("[MapMotion] StoneboundMap was not found")
	return
end

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local BELT_SPEED = 16 -- the map's "BeltSpeed" replaces this
local VIEW_DISTANCES = { 150, 260, 380 } -- by graphics quality
local VIEW_DISTANCE = 380
local player = game:GetService("Players").LocalPlayer
local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local TAU = math.pi * 2

local folder = Instance.new("Folder")
folder.Name = "MapVisuals"
folder.Parent = workspace

-- A smooth clock that agrees between players.
local clockOffset = workspace:GetServerTimeNow() - os.clock()
local function sharedClock()
	return os.clock() + clockOffset
end

local function ease(alpha, style, direction)
	return TweenService:GetValue(math.clamp(alpha, 0, 1), style or Enum.EasingStyle.Sine, direction or Enum.EasingDirection.InOut)
end

-- The shared clock is a huge number, and CFrames keep only seven digits: an
-- angle that is not brought back to one turn first jumps or stands still.
local function spin(angle)
	return CFrame.Angles(0, angle % TAU, 0)
end

-- Turns a piece around a point.
local function around(pivot, rotation, base)
	return CFrame.new(pivot) * rotation * CFrame.new(-pivot) * base
end

local function emitter(parent, props)
	local object = Instance.new("ParticleEmitter")
	for key, value in pairs(props) do
		object[key] = value
	end
	object.Parent = parent
	return object
end

---------------------------------------------------------------------------
-- Event Forge: a gyroscope that charges up and releases every FORGE_CYCLE
---------------------------------------------------------------------------

local FORGE_CYCLE = 14
local FORGE_CHARGE = 4 -- seconds of build-up before the release
local FORGE_PYLON = Vector3.new(15.98, -5.45, 0) -- from the crystal to the gem of a pylon, before the turn

local FORGE_AXIS = Vector3.new(1, 0.45, 0.3).Unit

-- 0 at rest, rising to 1 at the release, then falling away.
local function forgePower(now)
	local t = now % FORGE_CYCLE
	local start = FORGE_CYCLE - FORGE_CHARGE
	if t > start then
		return ((t - start) / FORGE_CHARGE) ^ 2
	end
	return math.exp(-1.6 * t)
end

-- Extra turn from the charge, as a smooth running total.
local function forgeTurn(now)
	local whole, t = math.floor(now / FORGE_CYCLE), now % FORGE_CYCLE
	local start = FORGE_CYCLE - FORGE_CHARGE
	local decay = (1 - math.exp(-1.6 * t)) / 1.6
	local charge = t > start and (t - start) ^ 3 / (3 * FORGE_CHARGE ^ 2) or 0
	local perCycle = (1 - math.exp(-1.6 * FORGE_CYCLE)) / 1.6 + FORGE_CHARGE / 3
	return whole * perCycle + math.min(decay, perCycle) + charge
end

---------------------------------------------------------------------------
-- Poses: motion name -> function(entry, now) returning a CFrame
---------------------------------------------------------------------------

local function eggShake(now)
	-- Every few seconds something inside knocks twice.
	local t = now % 7.5
	return math.exp(-3.2 * t) * math.sin(t * 21) * math.rad(7)
end

local function scaleTilt(now)
	return math.rad(6) * math.sin(now * 0.7) * (0.75 + 0.25 * math.sin(now * 0.23))
end

local EMBLEM_STEP = 5
local poses = {
	ForgeCrystal = function(entry, now)
		local lift = Y * math.sin(now * 0.9) * 0.9 * entry.Scale
		return (entry.Base + lift) * spin(now * 0.35 + forgeTurn(now) * 1.4)
	end,
	-- Three rings around the crystal, each on its own axis.
	ForgeInnerRing = function(entry, now)
		return around(entry.Pivot, spin(now * 0.55 + forgeTurn(now) * 1.8) * CFrame.Angles(math.sin(now * 0.4) * 0.35, 0, 0), entry.Base)
	end,
	ForgeMiddleRing = function(entry, now)
		return around(entry.Pivot, CFrame.fromAxisAngle(FORGE_AXIS, (now * 0.42 + forgeTurn(now) * 1.5) % TAU), entry.Base)
	end,
	ForgeOuterRing = function(entry, now)
		return around(entry.Pivot, spin(-now * 0.4 - forgeTurn(now) * 1.6), entry.Base)
	end,
	Shard = function(entry, now)
		local phase = entry.Index * TAU / 3
		return (entry.Base + Y * (0.6 + math.sin(now * 1.3 + phase) * 0.6) * entry.Scale) * spin(now * 0.6 + phase)
	end,
	Emblem = function(entry, now)
		-- Rises, turns a quarter and drops back into its frame.
		local step, t = math.floor(now / EMBLEM_STEP), now % EMBLEM_STEP
		local turn = ease((t - 0.35) / 1.1, Enum.EasingStyle.Cubic) * math.pi / 2
		local lift = t < 0.5 and ease(t / 0.5) or 1 - ease((t - 1.35) / 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		return (entry.Base + Y * lift * 2.4 * entry.Scale) * CFrame.Angles(0, step % 4 * math.pi / 2 + turn, 0)
	end,
	Egg = function(entry, now)
		local rock = CFrame.Angles(eggShake(now), 0, math.sin(now * 0.8) * math.rad(1.6))
		return around(entry.Pivot, rock, entry.Base)
	end,
	EggScanner = function(entry, now)
		return (entry.Base + Y * math.sin(now * 0.75) * 4.2 * entry.Scale) * CFrame.Angles(math.sin(now * 0.5) * 0.05, 0, math.cos(now * 0.5) * 0.05)
	end,
	-- Clock hands and the gear work of the Steampunk module.
	Turn = function(entry, now)
		return around(entry.Pivot, CFrame.fromAxisAngle(entry.Axis, now * entry.Speed % TAU), entry.Base)
	end,
	ScaleBeam = function(entry, now)
		return entry.Base * CFrame.Angles(scaleTilt(now), 0, 0)
	end,
	ScalePan = function(entry, now)
		-- Hangs level from the end of the beam and swings a little behind it.
		local side = entry.Base.Position.Z > entry.Pivot.Z and 1 or -1
		local hook = Vector3.new(entry.Base.Position.X, entry.Pivot.Y, entry.Pivot.Z + side * 9 * entry.Scale)
		local moved = around(entry.Pivot, CFrame.Angles(scaleTilt(now), 0, 0), CFrame.new(hook)).Position
		local swing = CFrame.Angles(math.cos(now * 0.7) * math.rad(-2.5), 0, 0)
		return CFrame.new(moved) * swing * CFrame.new(-hook) * entry.Base
	end,
	Tree = function(entry, now)
		local phase = (entry.Pivot.X + entry.Pivot.Z) * 0.02
		local gust = 0.6 + 0.4 * math.sin(now * 0.21 + phase)
		local foot = entry.Pivot - Y * entry.Part.Size.Y / 2
		return around(foot, CFrame.Angles(math.sin(now * 0.9 + phase) * 0.018 * gust, 0, math.sin(now * 0.67 + phase * 1.7) * 0.022 * gust), entry.Base)
	end,
}

---------------------------------------------------------------------------
-- Extras that come with a piece the first time it loads
---------------------------------------------------------------------------

-- The shop window shows real stones from the game, on a turntable.
local FEATURED = { "Cobalt Crystal", "Mana Ore", "Sunstone" }

-- Gems: a clear shell around a glowing core, so the cut faces show.
local function makeGem(entry)
	local part = entry.Part
	local core = part:Clone()
	core:ClearAllChildren()
	for _, name in ipairs(CollectionService:GetTags(core)) do
		CollectionService:RemoveTag(core, name)
	end
	core.Size = part.Size * 0.6
	core.Material = Enum.Material.Neon
	core.CanCollide, core.CanTouch, core.CanQuery = false, false, false
	core.Parent = folder
	part.Material = Enum.Material.Glass
	part.Transparency = 0.38
	part.Reflectance = 0.12
	entry.Core = core
end

local setups = { Shard = makeGem }

function setups.Featured(entry)
	local models = ReplicatedStorage:WaitForChild("StoneModels", 30)
	local template = models and models:FindFirstChild(FEATURED[entry.Index], true)
	if not template then
		return
	end
	local stone = template:Clone()
	if stone:IsA("BasePart") then
		local model = Instance.new("Model")
		stone.Parent = model
		model.PrimaryPart = stone
		stone = model
	end
	for _, part in ipairs(stone:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
			if part.Material == Enum.Material.Glass then
				-- See-through things vanish behind the glass of the jar.
				part.Material = Enum.Material.SmoothPlastic
				part.Color = part.Color:Lerp(Color3.fromRGB(120, 165, 255), 0.18)
				part.Transparency = 0
				part.Reflectance = 0.12
			end
		end
	end
	local size = stone:GetExtentsSize()
	stone:ScaleTo(stone:GetScale() * 8.5 * entry.Scale / math.max(size.X, size.Y, size.Z))
	stone.Parent = folder
	entry.Part.LocalTransparencyModifier = 1
	entry.Stone = stone
end

function setups.Tank(entry)
	local part = entry.Part
	part.Material = Enum.Material.Neon
	part.Color = part.Color:Lerp(Color3.new(0, 0, 0), 0.45)
	-- Bubbles start at the bottom and burst before they reach the lid.
	local bottom = Instance.new("Part")
	bottom.Size = Vector3.new(4 * entry.Scale, 0.2, 4 * entry.Scale)
	bottom.Position = part.Position - Y * (part.Size.Y / 2 - 0.5 * entry.Scale)
	bottom.Transparency = 1
	bottom.Anchored = true
	bottom.CanCollide, bottom.CanTouch, bottom.CanQuery = false, false, false
	bottom.Parent = folder
	emitter(bottom, {
		Texture = SPARKLE, Rate = 12, Lifetime = NumberRange.new(1.5, 2), Speed = NumberRange.new(2.6 * entry.Scale, 4 * entry.Scale),
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(2, 2), LightEmission = 0.8,
		Size = NumberSequence.new(0.25 * entry.Scale, 0.7 * entry.Scale), Color = ColorSequence.new(Color3.fromRGB(220, 255, 250)),
	})
	Sounds.Loop(part.Position, "Bubbles")
end

function setups.Vent(entry)
	entry.Steam = emitter(entry.Part, {
		Texture = SMOKE, Rate = 0, Lifetime = NumberRange.new(1.2, 2.2), Speed = NumberRange.new(13, 20), Drag = 1.6,
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(9, 9), RotSpeed = NumberRange.new(-50, 50), Rotation = NumberRange.new(0, 360),
		Size = NumberSequence.new(1.6, 7), Transparency = NumberSequence.new(0.6, 1), Color = ColorSequence.new(Color3.fromRGB(205, 215, 225)),
	})
end

-- Lightning from the four pylons to the crystal, in short pieces.
local ARC_PIECES = 5
local function makeArcs(crystal, middle)
	local arcs = {}
	for index = 1, 4 do
		local from = crystal + CFrame.Angles(0, math.rad(45 + index * 90), 0):VectorToWorldSpace(FORGE_PYLON)
		local arc = { From = from, To = crystal, Points = {}, Beams = {} }
		for order = 0, ARC_PIECES - 1 do
			local point = Instance.new("Attachment")
			point.Parent = workspace.Terrain
			point.WorldPosition = from
			arc.Points[order] = point
		end
		arc.Points[ARC_PIECES] = middle
		for order = 1, ARC_PIECES do
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = arc.Points[order - 1], arc.Points[order]
			beam.Color = ColorSequence.new(Color3.fromRGB(214, 170, 255))
			beam.Width0, beam.Width1 = 0.28, 0.28
			beam.LightEmission, beam.LightInfluence = 1, 0
			beam.FaceCamera = true
			beam.Segments = 1
			beam.Enabled = false
			beam.Parent = folder
			arc.Beams[order] = beam
		end
		arcs[index] = arc
	end
	return arcs
end

local function moveArcs(entry, now, power)
	local step = math.floor(now * 14)
	if step == entry.ArcStep then
		return
	end
	entry.ArcStep = step
	local low = (player:GetAttribute("Quality") or 3) < 2
	for _, arc in ipairs(entry.Arcs) do
		local on = not low and power > 0.12 and math.random() < 0.3 + power * 0.6
		for order = 1, ARC_PIECES - 1 do
			if on then
				local jump = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2.6
				arc.Points[order].WorldPosition = arc.From:Lerp(arc.To, order / ARC_PIECES) + jump
			end
		end
		for _, beam in ipairs(arc.Beams) do
			beam.Enabled = on
		end
	end
end

function setups.ForgeCrystal(entry)
	makeGem(entry)
	local part = entry.Part
	local middle = Instance.new("Attachment")
	middle.Parent = part
	entry.Light = Instance.new("PointLight")
	entry.Light.Color = Color3.fromRGB(190, 130, 255)
	entry.Light.Range = 34
	entry.Light.Parent = middle
	entry.LightRest = 1.1
	entry.Arcs = makeArcs(entry.Pivot, middle)
	entry.Gather = emitter(middle, {
		Texture = SPARKLE, Rate = 45, Enabled = false, Lifetime = NumberRange.new(0.8, 1.2), Speed = NumberRange.new(-17 * entry.Scale, -13 * entry.Scale),
		Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, LightEmission = 1,
		SpreadAngle = Vector2.new(180, 180), LockedToPart = true,
		Size = NumberSequence.new(0.2, 0.9), Color = ColorSequence.new(Color3.fromRGB(214, 150, 255)),
	})
	entry.Release = emitter(middle, {
		Texture = SPARKLE, Rate = 0, Lifetime = NumberRange.new(0.9, 1.7), Speed = NumberRange.new(22 * entry.Scale, 40 * entry.Scale), Drag = 2.4,
		SpreadAngle = Vector2.new(180, 180), LightEmission = 1, Acceleration = Vector3.new(0, -9, 0),
		Size = NumberSequence.new(0.9, 0), Color = ColorSequence.new(Color3.fromRGB(226, 170, 255)),
	})
	entry.Hum = Sounds.Loop(entry.Pivot, "Energy")
end

function setups.Waterfall(entry)
	local part, toward = entry.Part, entry.Part:GetAttribute("Toward")
	if not toward then
		return
	end
	local face = part.CFrame.LookVector
	if (toward - part.Position):Dot(face) < 0 then
		face = -face
	end
	local side = Y:Cross(face)
	local front = part.Position + face * (part.Size.Z / 2 + 0.6)
	local width, half = part.Size.X, part.Size.Y / 2
	local streams = 7
	for index = 1, streams do
		-- Overlapping ribbons at different speeds, so no seam or loop shows.
		local x = ((index - 0.5) / streams - 0.5) * width * 0.92
		local ends = {}
		for order, height in ipairs({ half - 1, -half + 2 }) do
			local point = Instance.new("Attachment")
			point.Parent = workspace.Terrain
			-- Beams run along the attachment's X axis.
			point.WorldCFrame = CFrame.fromMatrix(front + side * x + Y * height + face * (index % 2 * 0.5), -Y, face:Cross(-Y))
			ends[order] = point
		end
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = ends[1], ends[2]
		beam.Texture = SMOKE
		beam.TextureMode = Enum.TextureMode.Static
		beam.TextureLength = 34 + index * 5
		beam.TextureSpeed = 0.75 + index % 3 * 0.16
		beam.Width0, beam.Width1 = width / streams * 1.7, width / streams * 2
		beam.Color = ColorSequence.new(Color3.fromRGB(190, 232, 255))
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.85, 0.35), NumberSequenceKeypoint.new(1, 0.9) })
		beam.LightEmission = 0.35
		beam.LightInfluence = 0.6
		beam.Segments = 1
		beam.CurveSize0, beam.CurveSize1 = 0, 0
		beam.Parent = folder
	end
	local mist = Instance.new("Part")
	mist.Size = Vector3.new(width, 1, 6)
	mist.CFrame = CFrame.lookAlong(front - Y * (half - 3) + face * 4, face)
	mist.Transparency = 1
	mist.Anchored = true
	mist.CanCollide, mist.CanTouch, mist.CanQuery = false, false, false
	mist.Parent = folder
	emitter(mist, {
		Texture = SMOKE, Rate = 22, Lifetime = NumberRange.new(1.5, 2.8), Speed = NumberRange.new(4, 9), Drag = 0.8,
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(50, 50), Rotation = NumberRange.new(0, 360),
		Size = NumberSequence.new(5, 14), Transparency = NumberSequence.new(0.78, 1), Color = ColorSequence.new(Color3.fromRGB(210, 238, 255)),
	})
	Sounds.Loop(mist.Position, "Waterfall")
end

---------------------------------------------------------------------------
-- Things that happen at certain moments
---------------------------------------------------------------------------

local ticks = {}

function ticks.ForgeCrystal(entry, now)
	local power = forgePower(now)
	if entry.Light then
		entry.Light.Brightness = entry.LightRest * (0.8 + power * 1.6)
	end
	moveArcs(entry, now, power)
	entry.Hum.PlaybackSpeed = 0.7 + power * 0.45
	entry.Hum.Volume = 0.14 + power * 0.14
	local start = FORGE_CYCLE - FORGE_CHARGE
	entry.Gather.Enabled = now % FORGE_CYCLE > start and now % FORGE_CYCLE < FORGE_CYCLE - 0.5
	local cycle = math.floor(now / FORGE_CYCLE)
	if entry.Cycle and cycle ~= entry.Cycle then
		entry.Release:Emit(70)
		Sounds.At(entry.Pivot, "Whoosh", 2.4, 0.5)
		Sounds.At(entry.Pivot, "Chime", 0.8, 0.6)
	end
	entry.Cycle = cycle
end

function ticks.Emblem(entry, now)
	local step = math.floor((now - 1.6) / EMBLEM_STEP)
	if entry.Step and step ~= entry.Step then
		Sounds.At(entry.Pivot, "Clank", 0.7)
	end
	entry.Step = step
end

function ticks.Vent(entry, now)
	-- Vents take turns: about every 11 seconds, 1.3 seconds long.
	local period = 9 + entry.Index
	local t = (now + entry.Index * 3.7) % period
	local open = t < 1.3
	if open and not entry.Open then
		Sounds.At(entry.Pivot, "SteamBurst", 0.8)
	end
	entry.Open = open
	entry.Steam.Rate = open and 34 * (1 - t / 1.3) + 6 or 0
end

function ticks.Featured(entry, now)
	if entry.Stone then
		entry.Stone:PivotTo(CFrame.new(entry.Pivot + Y * (3 + math.sin(now * 0.9 + entry.Index) * 0.35) * entry.Scale) * spin(now * 0.45 + entry.Index * 2))
	end
end

---------------------------------------------------------------------------
-- Transit belts: seams and arrows follow one closed loop, corners included
---------------------------------------------------------------------------

local SEAM_GAP = 11.5
local SEAMS_PER_ARROW = 4
local belts = {}

local function beltPart(size, color, material)
	local part = Instance.new("Part")
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Parent = folder
	return part
end

-- Position and forward direction at a distance along a rounded rectangle.
local function newLoop(center, half, radius)
	local corner = math.pi / 2 * radius
	local loop = { Length = 4 * (half.X + half.Y) + 4 * corner }
	local sides = {
		-- { side length, start, direction, corner center }
		{ half.X * 2, Vector3.new(-half.X, 0, half.Y + radius), X, Vector3.new(half.X, 0, half.Y) },
		{ half.Y * 2, Vector3.new(half.X + radius, 0, half.Y), -Z, Vector3.new(half.X, 0, -half.Y) },
		{ half.X * 2, Vector3.new(half.X, 0, -half.Y - radius), -X, Vector3.new(-half.X, 0, -half.Y) },
		{ half.Y * 2, Vector3.new(-half.X - radius, 0, -half.Y), Z, Vector3.new(-half.X, 0, half.Y) },
	}
	function loop:At(distance)
		distance %= self.Length
		for _, side in ipairs(sides) do
			if distance < side[1] then
				return center + side[2] + side[3] * distance, side[3]
			end
			distance -= side[1]
			if distance < corner then
				local turn = CFrame.Angles(0, distance / radius, 0)
				return center + side[4] + turn:VectorToWorldSpace(side[3]:Cross(Y)) * radius, turn:VectorToWorldSpace(side[3])
			end
			distance -= corner
		end
		return center + sides[1][2], X
	end
	return loop
end

local function buildBelts()
	local center = map:GetAttribute("BeltCenter")
	while not center do
		map:GetAttributeChangedSignal("BeltCenter"):Wait()
		center = map:GetAttribute("BeltCenter")
	end
	task.wait() -- the other loop attributes arrive with it
	BELT_SPEED = map:GetAttribute("BeltSpeed") or BELT_SPEED
	local half, width = map:GetAttribute("BeltHalf"), map:GetAttribute("BeltWidth")
	for _, lane in ipairs({ { map:GetAttribute("BeltOuterRadius"), 1 }, { map:GetAttribute("BeltInnerRadius"), -1 } }) do
		local loop = newLoop(center, half, lane[1])
		local arrows = math.floor(loop.Length / (SEAM_GAP * SEAMS_PER_ARROW) + 0.5)
		local belt = { Loop = loop, Sign = lane[2], Gap = loop.Length / (arrows * SEAMS_PER_ARROW), Seams = {} }
		for index = 0, arrows * SEAMS_PER_ARROW - 1 do
			local seam = { Start = index * belt.Gap, Middle = loop:At(index * belt.Gap), Bar = beltPart(Vector3.new(width - 1, 0.06, 0.45), Color3.fromRGB(74, 80, 102), Enum.Material.SmoothPlastic) }
			if index % SEAMS_PER_ARROW == 0 then
				seam.Arrow = {}
				for order, side in ipairs({ -1, 1 }) do
					seam.Arrow[order] = { Part = beltPart(Vector3.new(0.75, 0.08, 3.6), Color3.fromRGB(176, 128, 62), Enum.Material.Metal), Side = side }
				end
			end
			table.insert(belt.Seams, seam)
		end
		table.insert(belts, belt)
	end
	-- One quiet motor sound in the middle of each side.
	local reach = (map:GetAttribute("BeltOuterRadius") + map:GetAttribute("BeltInnerRadius")) / 2
	for _, offset in ipairs({ Vector3.new(0, 0, half.Y + reach), Vector3.new(0, 0, -half.Y - reach), Vector3.new(half.X + reach, 0, 0), Vector3.new(-half.X - reach, 0, 0) }) do
		Sounds.Loop(center + offset, "TransitBelt")
	end
end
task.spawn(buildBelts)

local function moveBelts(now, eye, parts, frames)
	for _, belt in ipairs(belts) do
		-- Seams only ever move on to the next seam's place, so far ones can rest.
		-- Arrows need a full arrow gap.
		local travel = now * BELT_SPEED % (belt.Gap * SEAMS_PER_ARROW)
		local short = travel % belt.Gap
		for _, seam in ipairs(belt.Seams) do
			if (seam.Middle - eye).Magnitude < VIEW_DISTANCE then
				local position, forward = belt.Loop:At(seam.Start + belt.Sign * short)
				table.insert(parts, seam.Bar)
				table.insert(frames, CFrame.lookAlong(position + Y * 0.02, forward))
				if seam.Arrow then
					position, forward = belt.Loop:At(seam.Start + belt.Sign * travel + belt.Gap / 2)
					local base = CFrame.lookAlong(position + Y * 0.06, forward * belt.Sign)
					for _, wing in ipairs(seam.Arrow) do
						table.insert(parts, wing.Part)
						table.insert(frames, base * CFrame.new(wing.Side * 1.05, 0, 0) * CFrame.Angles(0, wing.Side * math.rad(40), 0))
					end
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Every frame
---------------------------------------------------------------------------

local entries = {}

local function added(part)
	local motion = part:GetAttribute("Motion")
	if entries[part] or not motion then
		return
	end
	local entry = {
		Part = part, Motion = motion, Base = part:GetAttribute("Base"), Pivot = part:GetAttribute("Pivot"),
		Index = part:GetAttribute("Index"), Pose = poses[motion], Scale = part:GetAttribute("Scale") or 1, Axis = part:GetAttribute("Axis"), Speed = part:GetAttribute("Speed"),
	}
	if setups[motion] then
		task.spawn(function()
			setups[motion](entry)
			entry.Tick = ticks[motion]
		end)
	else
		entry.Tick = ticks[motion]
	end
	entries[part] = entry
end
CollectionService:GetInstanceAddedSignal("MapMotion"):Connect(added)
for _, part in ipairs(CollectionService:GetTagged("MapMotion")) do
	added(part)
end

local lights = {}
local function addLight(object)
	if object:IsA("PointLight") and (object.Name == "MapLifeGlow" or object.Name == "MapAmbientGlow") and object.Parent then
		local parent = object.Parent
		lights[object] = { Brightness = object.Brightness, Parent = parent, Phase = parent:IsA("BasePart") and (parent.Position.X + parent.Position.Z) * 0.013 or 0 }
	end
end
map.DescendantAdded:Connect(addLight)
for _, object in ipairs(map:GetDescendants()) do
	addLight(object)
end

RunService.PreRender:Connect(function()
	VIEW_DISTANCE = VIEW_DISTANCES[player:GetAttribute("Quality") or 3]
	local now = sharedClock()
	local eye = workspace.CurrentCamera.CFrame.Position
	local parts, frames = {}, {}
	for part, entry in pairs(entries) do
		if part.Parent and (entry.Pivot - eye).Magnitude < VIEW_DISTANCE then
			if entry.Pose then
				local frame = entry.Pose(entry, now)
				table.insert(parts, part)
				table.insert(frames, frame)
				if entry.Core then
					table.insert(parts, entry.Core)
					table.insert(frames, frame)
				end
			end
			if entry.Tick then
				entry.Tick(entry, now)
			end
		end
	end
	moveBelts(now, eye, parts, frames)
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)

	for light, info in pairs(lights) do
		if light.Parent and info.Parent:IsA("BasePart") and (info.Parent.Position - eye).Magnitude < VIEW_DISTANCE then
			light.Brightness = info.Brightness * (0.9 + math.sin(now * 1.35 + info.Phase) * 0.1)
		end
	end
end)
