-- 3D cutscenes for rolled stones: meteors, digging, storms and so on.
-- Everything is built on this client only, on a stage high above the map, and
-- removed afterwards. RollReveal draws the text on top.

local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent:WaitForChild("Theme"))
local StoneIcon = require(script.Parent:WaitForChild("StoneIcon"))

local Cinematics = {}

-- Each scene is built straight above the player. A stage further away makes the
-- map's lamps take longer to come back afterwards.
local STAGE_HEIGHT = 230
local ORIGIN = Vector3.new(0, 500, 0)
-- Lights placed on a fresh stage take seconds to show up, ambient light does
-- not, so it does most of the work. The old values are put back afterwards.
local STAGE_LIGHTING = {
	Ambient = Color3.fromRGB(205, 205, 218),
	OutdoorAmbient = Color3.fromRGB(205, 205, 218),
	Brightness = 3,
	ExposureCompensation = 0.25,
	FogEnd = 100000,
}
-- The map's own lamps also take a few seconds to come back after the camera
-- returns, so brighter light fades out over that time.
local RETURN_SECONDS = 7
local RETURN_AMBIENT = Color3.fromRGB(150, 130, 135)
local SPEED = 1.35 -- how fast every scene plays; 1 is the original timing
local STONE_SCALE = 2
local STONE_REST = Vector3.new(0, 4.2, 0)
local GRAVITY = 60
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new()
local GOLD = Color3.fromRGB(255, 201, 60)
local BRASS = Color3.fromRGB(192, 138, 53)

local SOUNDS = {
	Boom = "rbxasset://sounds/impact_explosion_03.mp3",
	Splash = "rbxasset://sounds/impact_water.mp3",
	Thud = "rbxasset://sounds/action_jump_land.mp3",
	Whoosh = "rbxassetid://9120286277",
	Shimmer = "rbxassetid://1841209502",
}

-- The recordings differ a lot: the explosion is several times louder than the
-- rest. These bring them all in line with the other sounds in the game.
local LOUDNESS = { Boom = 0.3, Splash = 0.45, Thud = 0.45, Whoosh = 0.7, Shimmer = 0.8 }

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

-- Which scene each stone gets.
local SCENE_BY_STONE = {}
for scene, ids in pairs({
	Dig = { "CobbleStone", "CoalChunk", "CopperNodule", "SlateShard", "Ironstone", "RunedGranite", "ManaOre", "WorldrootEmerald", "BloodironGlyphstone", "ElderRuneheart" },
	Geyser = { "RiverPebble", "SteamOpal", "LeviathanPearlstone", "SorcererSteamglass", "SteamheartOre" },
	Geode = { "MossAgate", "SilverGeode", "EmberGeode", "PhoenixGeode", "OracleOpal", "OmniscientOpal", "ChimeraCore" },
	Crystal = { "BlueQuartz", "CobaltCrystal", "FrostCrystal", "RoyalAetherite", "MysticAetherite", "FrostRuneCrystal", "ThroneheartAetherite" },
	Meteor = { "Sunstone", "Moonstone", "DragonforgeOre", "AstralAdamant", "CelestialLodestone", "AlchemistStarstone", "EmberRuneCore", "StarfurnaceCrystal" },
	Storm = { "Stormglass", "Titanstone", "StormScribedStone", "InfiniteSkycore" },
	Forge = { "AmberGearstone", "BrassheartQuartz", "HiddenGearheart", "SovereignCogstone", "BrassTimecore", "PendulumPrism", "AutomatonSoulstone", "GrandmasterGeargem", "RuneforgeNexus", "EternityGearstone" },
	Runes = { "ChronomancerQuartz", "SpellboundCogstone", "EnchantedBrassCore", "CreatorKeystone" },
	Void = { "WhisperingVoidstone", "PhantomPrism", "EclipseFragment", "ForbiddenLodestone", "SilentSingularity" },
	Divine = { "SeraphicSunCore", "DivineGearstone", "HeavenforgedCrystal", "AetherCrownstone", "CelestialEngineHeart", "StoneboundPrime" },
}) do
	for _, id in ipairs(ids) do
		SCENE_BY_STONE[id] = scene
	end
end

---------------------------------------------------------------------------
-- Stage: the small toolkit every scene is written with.
-- Positions are relative to the stage; y = 0 is the ground.
---------------------------------------------------------------------------

-- The map's lighting, remembered the first time a scene changes it.
local mapLighting
local returnTweens = {}

local Stage = {}
Stage.__index = Stage

function Stage.new(result, power)
	local self = setmetatable({}, Stage)
	ORIGIN = workspace.CurrentCamera.Focus.Position + Vector3.new(0, STAGE_HEIGHT, 0)
	self.Folder = Instance.new("Folder")
	self.Folder.Name = "RollCinematic"
	self.Color = Config.GetMutation(result.Mutation).Color or Theme.RarityColor(result.Rarity)
	self.Power = power -- 1 to 5, bigger for rarer rolls
	self.Skipped = false
	self.Debris = {}
	self.Tweens = {}
	self.Spinners = {}
	self.Shake = 0

	self.Model = StoneIcon.CloneModel(result)
	for _, object in ipairs(self.Model:GetDescendants()) do
		if object:IsA("BasePart") then
			object.Anchored = true
			object.CanCollide = false
			object.CanQuery = false
			object.CanTouch = false
		end
	end
	self.Model:ScaleTo(self.Model:GetScale() * STONE_SCALE)

	local camera = workspace.CurrentCamera
	self.Camera = camera
	self.OldFieldOfView = camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 50
	self.PromptsWereEnabled = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	self:Look(Vector3.new(0, 7, 27), Vector3.new(0, 3, 0))

	self.Grade = Instance.new("ColorCorrectionEffect")
	self.Grade.Parent = camera

	if not mapLighting then
		mapLighting = {}
		for property in pairs(STAGE_LIGHTING) do
			mapLighting[property] = Lighting[property]
		end
	end
	for _, tween in ipairs(returnTweens) do
		tween:Cancel()
	end
	for property, value in pairs(STAGE_LIGHTING) do
		Lighting[property] = value
	end
	self.Folder.Parent = workspace

	self.Connection = RunService.RenderStepped:Connect(function(dt)
		self:Step(math.min(dt, 0.05))
	end)
	return self
end

function Stage:Step(dt)
	local move = self.CameraMove
	if move then
		local alpha = math.min(1, (os.clock() - move.Start) / math.max(move.Time, 0.001))
		local eased = TweenService:GetValue(alpha, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		self.CameraPosition = move.FromPosition:Lerp(move.ToPosition, eased)
		self.CameraTarget = move.FromTarget:Lerp(move.ToTarget, eased)
		if alpha >= 1 then
			self.CameraMove = nil
		end
	end
	local target = self.CameraTarget
	if self.Follow then
		target = self.Follow.Position - ORIGIN
		self.CameraTarget = target
	end
	local shake = self.Shake
	self.Shake = math.max(0, shake - dt * math.max(shake * 2.6, 0.4))
	local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * shake
	self.Camera.CFrame = CFrame.lookAt(ORIGIN + self.CameraPosition + jitter, ORIGIN + target + jitter * 0.5)

	for index = #self.Debris, 1, -1 do
		local item = self.Debris[index]
		item.Life -= dt
		item.Velocity -= Vector3.new(0, GRAVITY * item.Gravity * dt, 0)
		local position = item.Part.Position - ORIGIN + item.Velocity * dt
		if position.Y < item.Part.Size.Y * 0.3 and item.Velocity.Y < 0 and item.Gravity > 0 then
			position = Vector3.new(position.X, item.Part.Size.Y * 0.3, position.Z)
			item.Velocity = Vector3.new(item.Velocity.X * 0.5, -item.Velocity.Y * 0.3, item.Velocity.Z * 0.5)
			item.Spin *= 0.4
		end
		item.Part.CFrame = CFrame.new(ORIGIN + position) * item.Part.CFrame.Rotation * CFrame.Angles(item.Spin.X * dt, item.Spin.Y * dt, item.Spin.Z * dt)
		if item.Life <= 0 then
			item.Part:Destroy()
			table.remove(self.Debris, index)
		elseif item.Life < 0.5 then
			item.Part.Transparency = math.max(item.Part.Transparency, 1 - item.Life * 2)
		end
	end

	for _, spin in ipairs(self.Spinners) do
		spin(dt)
	end
end

-- Returns at once after a skip, so the rest of a scene plays out instantly.
function Stage:Wait(seconds)
	local untilTime = os.clock() + seconds / SPEED
	while os.clock() < untilTime and not self.Skipped do
		RunService.RenderStepped:Wait()
	end
end

function Stage:Look(position, target, seconds)
	self.Follow = nil
	if seconds and not self.Skipped then
		self.CameraMove = {
			Start = os.clock(), Time = seconds / SPEED,
			FromPosition = self.CameraPosition, ToPosition = position,
			FromTarget = self.CameraTarget, ToTarget = target,
		}
	else
		self.CameraMove = nil
		self.CameraPosition, self.CameraTarget = position, target
	end
end

function Stage:Tween(object, seconds, goal, style, direction)
	if self.Destroyed then
		return -- the camera has already been handed back
	elseif self.Skipped then
		for key, value in pairs(goal) do
			object[key] = value
		end
		return
	end
	local tween = TweenService:Create(object, TweenInfo.new(seconds / SPEED, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal)
	table.insert(self.Tweens, tween)
	tween:Play()
end

function Stage:Part(size, cframe, color, material, transparency, shape)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Shape = shape or Enum.PartType.Block
	part.Size = size
	part.CFrame = cframe + ORIGIN
	part.Color = color
	part.Material = material or Enum.Material.Slate
	part.Transparency = transparency or 0
	part.Parent = self.Folder
	return part
end

function Stage:Ball(diameter, position, color, material, transparency)
	return self:Part(Vector3.one * diameter, CFrame.new(position), color, material, transparency, Enum.PartType.Ball)
end

-- An upright cylinder: a floor, pool, pillar or beam.
function Stage:Column(radius, height, position, color, material, transparency)
	return self:Part(Vector3.new(height, radius * 2, radius * 2), CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)), color, material, transparency, Enum.PartType.Cylinder)
end

function Stage:Light(position, color, range, brightness)
	local holder = self:Part(Vector3.one * 0.2, CFrame.new(position), color, Enum.Material.SmoothPlastic, 1)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Parent = holder
	return light
end

function Stage:Floor(color, material, rockColor)
	self:Column(46, 4, Vector3.new(0, -2, 0), color, material)
	for index = 1, 26 do
		local angle, distance = index * 2.4, 13 + (index * 7.3) % 28
		local size = 1.2 + (index * 1.7) % 3.4
		self:Part(Vector3.new(size * 1.3, size, size * 1.1),
			CFrame.new(math.cos(angle) * distance, size * 0.2, math.sin(angle) * distance) * CFrame.Angles(index, index * 2, index * 3),
			rockColor or color:Lerp(BLACK, 0.25), Enum.Material.Rock)
	end
	for index = 1, 50 do
		local angle = index * 2.4
		self:Ball(0.35 + (index % 3) * 0.2, Vector3.new(math.cos(angle) * 130, 8 + (index * 11) % 90, math.sin(angle) * 130), WHITE, Enum.Material.Neon)
	end
end

function Stage:Emitter(parent, texture, color, props)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture
	emitter.Color = typeof(color) == "ColorSequence" and color or ColorSequence.new(color)
	emitter.LightEmission = 0.6
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.6, 0.5), NumberSequenceKeypoint.new(1, 1),
	})
	for key, value in pairs(props or {}) do
		emitter[key] = value
	end
	emitter.Parent = parent
	return emitter
end

-- One puff of particles at a point.
function Stage:Puff(position, texture, color, count, props)
	local holder = self:Part(Vector3.one, CFrame.new(position), WHITE, Enum.Material.SmoothPlastic, 1)
	props = props or {}
	props.Enabled = false
	local emitter = self:Emitter(holder, texture, color, props)
	emitter:Emit(self.Skipped and math.floor(count / 3) or count)
end

function Stage:Dust(position, color, count, size)
	self:Puff(position, SMOKE, color, count, {
		Speed = NumberRange.new(5, 16), Lifetime = NumberRange.new(0.8, 1.8), LightEmission = 0,
		Size = NumberSequence.new(size or 4, (size or 4) * 2), Drag = 2,
	})
end

function Stage:Sparks(position, color, count)
	self:Puff(position, SPARKLE, color, count, {
		Speed = NumberRange.new(14, 38), Lifetime = NumberRange.new(0.5, 1.3), LightEmission = 1,
		Size = NumberSequence.new(1.1, 0), Drag = 2.5, Acceleration = Vector3.new(0, -14, 0),
	})
end

-- Thrown pieces that fall and bounce.
function Stage:Throw(position, count, color, options)
	options = options or {}
	if self.Skipped then
		return
	end
	for index = 1, count do
		local size = (options.Size or 1) * (0.4 + math.random())
		local angle = math.random() * math.pi * 2
		local out, up = (options.Out or 14) * (0.4 + math.random()), (options.Up or 24) * (0.5 + math.random() * 0.8)
		local part = self:Part(Vector3.new(size, size * 0.8, size * 0.9),
			CFrame.new(position) * CFrame.Angles(math.random() * 6, math.random() * 6, 0),
			index % 3 == 0 and color:Lerp(WHITE, 0.2) or color, options.Material or Enum.Material.Rock, options.Transparency)
		table.insert(self.Debris, {
			Part = part,
			Velocity = Vector3.new(math.cos(angle) * out, up, math.sin(angle) * out),
			Spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 18,
			Gravity = options.Gravity or 1,
			Life = (options.Life or 2.6) * (0.7 + math.random() * 0.5),
		})
	end
end

function Stage:Quake(amount)
	self.Shake = math.max(self.Shake, amount)
end

function Stage:Flash(color, strength)
	self.Grade.TintColor = color:Lerp(WHITE, 0.5)
	self.Grade.Brightness = strength or 0.6
	self:Tween(self.Grade, 0.6, { Brightness = 0, TintColor = WHITE })
end

-- A flat ring that races outward over the ground.
function Stage:Shockwave(color, radius, height)
	local wave = self:Column(1, 0.3, Vector3.new(0, height or 0.4, 0), color, Enum.Material.Neon, 0.25)
	self:Tween(wave, 0.7, { Size = Vector3.new(0.1, radius * 2, radius * 2), Transparency = 1 }, Enum.EasingStyle.Quart)
end

function Stage:Sound(key, volume, speed)
	if self.Skipped then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = SOUNDS[key]
	sound.Volume = (volume or 0.5) * LOUDNESS[key]
	sound.PlaybackSpeed = speed or 1
	sound.Parent = SoundService
	sound:Play()
	task.delay(8, function()
		sound:Destroy()
	end)
end

-- Runs step(alpha) every frame for a while.
function Stage:Animate(seconds, step, style, direction)
	local startedAt = os.clock()
	repeat
		local alpha = self.Skipped and 1 or math.min(1, (os.clock() - startedAt) * SPEED / seconds)
		step(TweenService:GetValue(alpha, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out))
		if alpha < 1 then
			RunService.RenderStepped:Wait()
		end
	until alpha >= 1
end

-- Brings the stone in and moves it from one point to its resting place.
function Stage:Present(from, seconds, style)
	self.Model.Parent = self.Folder
	self:Look(Vector3.new(0, 5.4, 20), Vector3.new(0, 2.6, 0), seconds * 1.2)
	self:Animate(seconds, function(alpha)
		self.Model:PivotTo(CFrame.new(ORIGIN + from:Lerp(STONE_REST, alpha)) * CFrame.Angles(0, (1 - alpha) * 9, 0))
	end, style or Enum.EasingStyle.Back)
end

-- Final pose, whether the scene finished, was skipped, or failed.
function Stage:Settle()
	if self.Skipped then
		for _, tween in ipairs(self.Tweens) do
			tween:Cancel()
		end
		self.Camera.FieldOfView = 50
		self.Grade.Brightness, self.Grade.Contrast, self.Grade.Saturation = 0, 0, 0
		self.Grade.TintColor = WHITE
	end
	self.Model.Parent = self.Folder
	self.Model:PivotTo(CFrame.new(ORIGIN + STONE_REST))
	if self.Skipped then
		self:Look(Vector3.new(0, 5.4, 20), Vector3.new(0, 2.6, 0))
	end
	self:Light(STONE_REST + Vector3.new(0, 1, 6), self.Color:Lerp(WHITE, 0.4), 16, 0.3)
	self:Sparks(STONE_REST, self.Color, 20 + self.Power * 14)
	self:Sound("Shimmer", 0.5)
	local startedAt = os.clock()
	table.insert(self.Spinners, function()
		local elapsed = os.clock() - startedAt
		self.Model:PivotTo(CFrame.new(ORIGIN + STONE_REST + Vector3.new(0, math.sin(elapsed * 2) * 0.2, 0)) * CFrame.Angles(0, math.sin(elapsed * 0.9) * 0.7, 0))
	end)
end

function Stage:Destroy()
	if self.Destroyed then
		return
	end
	self.Destroyed = true
	self.Skipped = true
	self.Connection:Disconnect()
	for _, tween in ipairs(self.Tweens) do
		tween:Cancel()
	end
	self.Folder:Destroy()
	self.Model:Destroy()
	self.Grade:Destroy()
	for property, value in pairs(mapLighting) do
		Lighting[property] = value
	end
	returnTweens = {}
	for _, property in ipairs({ "Ambient", "OutdoorAmbient" }) do
		Lighting[property] = RETURN_AMBIENT
		local tween = TweenService:Create(Lighting, TweenInfo.new(RETURN_SECONDS, Enum.EasingStyle.Quart, Enum.EasingDirection.In), { [property] = mapLighting[property] })
		tween:Play()
		table.insert(returnTweens, tween)
	end
	ProximityPromptService.Enabled = self.PromptsWereEnabled
	self.Camera.FieldOfView = self.OldFieldOfView
	self.Camera.CameraType = Enum.CameraType.Custom
end

---------------------------------------------------------------------------
-- Scenes. Each ends with the stone at its resting place.
---------------------------------------------------------------------------

local Scenes = {}

function Scenes.Dig(stage)
	local dirt = Color3.fromRGB(104, 74, 48)
	stage:Floor(Color3.fromRGB(74, 104, 52), Enum.Material.Grass, Color3.fromRGB(92, 94, 100))
	stage:Column(6.5, 0.4, Vector3.new(0, 0.05, 0), dirt, Enum.Material.Ground)
	stage:Look(Vector3.new(9, 5, 17), Vector3.new(0, 1.5, 0))

	-- A pickaxe that swings by itself, turning around the end of its handle.
	local pick = {}
	local function piece(size, offset, color, material)
		table.insert(pick, { Part = stage:Part(size, CFrame.new(), color, material), Offset = offset })
	end
	piece(Vector3.new(0.55, 7, 0.55), CFrame.new(0, 3.5, 0), Color3.fromRGB(122, 78, 42), Enum.Material.Wood)
	piece(Vector3.new(2.6, 0.75, 0.75), CFrame.new(-1.2, 6.8, 0) * CFrame.Angles(0, 0, math.rad(12)), Color3.fromRGB(170, 180, 195), Enum.Material.Metal)
	piece(Vector3.new(2.6, 0.75, 0.75), CFrame.new(1.2, 6.8, 0) * CFrame.Angles(0, 0, math.rad(-12)), Color3.fromRGB(170, 180, 195), Enum.Material.Metal)
	local function pose(angle)
		for _, item in ipairs(pick) do
			item.Part.CFrame = CFrame.new(ORIGIN + Vector3.new(6.6, 1.2, 0)) * CFrame.Angles(0, 0, math.rad(angle)) * item.Offset
		end
	end
	pose(-15)
	stage:Wait(0.25)
	for strike = 1, 3 do
		stage:Animate(0.26, function(alpha) pose(-15 - 25 * alpha) end)
		stage:Animate(0.13, function(alpha) pose(-40 + 118 * alpha) end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		stage:Sound("Thud", 0.9, 0.8 + strike * 0.1)
		stage:Quake(0.5 + strike * 0.35)
		stage:Dust(Vector3.new(0, 1, 0), dirt, 12, 2.5)
		stage:Throw(Vector3.new(0, 0.5, 0), 7 + strike * 3, dirt, { Material = Enum.Material.Ground, Out = 8, Up = 17 })
		-- Light leaks out of longer cracks with each hit.
		for crack = 1, 4 do
			local angle = strike * 0.7 + crack * math.pi / 2
			local length = 1.5 + strike * 1.1
			stage:Part(Vector3.new(0.16, 0.12, length), CFrame.new(0, 0.28, 0) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, length / 2), stage.Color, Enum.Material.Neon)
		end
		stage:Animate(0.2, function(alpha) pose(78 - 93 * alpha) end)
	end
	for _, item in ipairs(pick) do
		stage:Tween(item.Part, 0.3, { Transparency = 1 })
	end

	-- The ground swells, then bursts.
	local mound = stage:Ball(2, Vector3.new(0, -1, 0), dirt, Enum.Material.Ground)
	stage:Tween(mound, 0.6, { Size = Vector3.one * 7 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	stage:Quake(1)
	stage:Wait(0.6)
	mound:Destroy()
	stage:Sound("Boom", 0.5, 1.2)
	stage:Quake(1.6)
	stage:Flash(stage.Color, 0.3)
	stage:Dust(Vector3.new(0, 1, 0), dirt, 34, 4)
	stage:Throw(Vector3.new(0, 1, 0), 26 + stage.Power * 6, dirt, { Material = Enum.Material.Ground, Out = 15, Up = 30, Size = 1.5 })
	stage:Present(Vector3.new(0, -4, 0), 0.8)
end

function Scenes.Meteor(stage)
	local rock = Color3.fromRGB(70, 66, 74)
	stage:Floor(rock, Enum.Material.Slate)
	local function fireball(size, from)
		local ball = stage:Ball(size, from, stage.Color:Lerp(Color3.fromRGB(255, 130, 40), 0.5), Enum.Material.Neon)
		stage:Emitter(ball, FIRE, ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(255, 80, 20)), {
			Rate = 130, Speed = NumberRange.new(0, 3), Lifetime = NumberRange.new(0.5, 1), LightEmission = 1, Size = NumberSequence.new(size * 1.5, 0),
		})
		stage:Emitter(ball, SMOKE, Color3.fromRGB(90, 80, 80), {
			Rate = 60, Speed = NumberRange.new(0, 2), Lifetime = NumberRange.new(1, 2), LightEmission = 0, Size = NumberSequence.new(size, size * 2.2),
		})
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 150, 60), 60, 5
		light.Parent = ball
		return ball
	end

	-- Rare meteors bring a shower with them.
	stage:Look(Vector3.new(5, 3, 26), Vector3.new(-14, 26, -40))
	for index = 1, stage.Power do
		local side = index % 2 == 0 and 1 or -1
		local small = fireball(1.2, Vector3.new(side * 20 - 50, 75, -70 - index * 8))
		stage:Tween(small, 0.9, { Position = ORIGIN + Vector3.new(side * (18 + index * 3), 0, -30 - index * 4) }, Enum.EasingStyle.Linear)
		task.delay(0.9 / SPEED, function()
			if not stage.Destroyed then
				small:Destroy()
				stage:Dust(Vector3.new(side * (18 + index * 3), 1, -30 - index * 4), Color3.fromRGB(255, 140, 70), 8, 3)
				stage:Quake(0.4)
			end
		end)
		stage:Wait(0.22)
	end

	local from, to = Vector3.new(-38, 62, -84), Vector3.new(0, 1, 0)
	local meteor = fireball(8, from)
	stage.Follow = meteor
	stage:Sound("Whoosh", 0.9, 0.9)
	stage:Animate(1.6, function(alpha)
		meteor.CFrame = CFrame.new(ORIGIN + from:Lerp(to, alpha)) * CFrame.Angles(alpha * 14, alpha * 9, 0)
		stage:Quake(alpha * 0.9)
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	meteor:Destroy()

	-- Impact.
	stage:Look(Vector3.new(3, 9, 30), Vector3.new(0, 3, 0))
	stage:Sound("Boom", 1, 0.8)
	stage:Flash(Color3.fromRGB(255, 190, 110), 1)
	stage:Quake(3 + stage.Power * 0.5)
	stage:Shockwave(Color3.fromRGB(255, 190, 110), 44)
	stage:Throw(Vector3.new(0, 1, 0), 40 + stage.Power * 8, rock, { Out = 26, Up = 36, Size = 1.8 })
	stage:Puff(Vector3.new(0, 2, 0), FIRE, Color3.fromRGB(255, 150, 60), 60, {
		Speed = NumberRange.new(10, 30), Lifetime = NumberRange.new(0.4, 1), LightEmission = 1, Size = NumberSequence.new(5, 0), Drag = 3,
	})
	stage:Dust(Vector3.new(0, 2, 0), Color3.fromRGB(110, 100, 100), 46, 6)
	for index = 1, 16 do
		local slab = CFrame.Angles(0, index * math.pi / 8, 0) * CFrame.new(0, 0.5, 7.5) * CFrame.Angles(math.rad(-38), 0, math.rad((index % 3 - 1) * 9))
		stage:Part(Vector3.new(3.4, 1.4, 4 + index % 3), slab, rock:Lerp(BLACK, 0.2), Enum.Material.Rock)
	end
	stage:Column(5.6, 0.3, Vector3.new(0, 0.1, 0), Color3.fromRGB(255, 96, 30), Enum.Material.Neon, 0.1)
	stage:Wait(0.9)
	stage:Present(Vector3.new(0, 0.5, 0), 1)
end

function Scenes.Geyser(stage)
	local water = Color3.fromRGB(70, 170, 235)
	stage:Floor(Color3.fromRGB(196, 176, 132), Enum.Material.Sand, Color3.fromRGB(120, 124, 132))
	stage:Column(11, 0.5, Vector3.new(0, 0.05, 0), water, Enum.Material.Glass, 0.25)
	stage:Light(Vector3.new(0, 3, 0), water, 24, 0.5)
	stage:Look(Vector3.new(-7, 6, 21), Vector3.new(0, 1, 0))
	for index = 1, 3 do
		stage:Shockwave(WHITE, 5 + index * 2, 0.45)
		stage:Puff(Vector3.new(0, 0.6, 0), SMOKE, WHITE, 8 * index, {
			Speed = NumberRange.new(2, 6), Lifetime = NumberRange.new(0.5, 1), Size = NumberSequence.new(1, 2),
		})
		stage:Quake(0.25 * index)
		stage:Sound("Splash", 0.3 + index * 0.1, 1.5 - index * 0.2)
		stage:Wait(0.45)
	end
	stage:Look(Vector3.new(0, 4, 26), Vector3.new(0, 9, 0), 0.5)
	stage:Sound("Splash", 1, 0.7)
	stage:Sound("Boom", 0.4, 1.4)
	stage:Quake(1.8)
	local jet = stage:Column(2.4, 1, Vector3.new(0, 0, 0), water:Lerp(WHITE, 0.45), Enum.Material.Glass, 0.3)
	stage:Tween(jet, 0.35, { Size = Vector3.new(26, 5, 5), Position = ORIGIN + Vector3.new(0, 13, 0) }, Enum.EasingStyle.Quart)
	local spray = stage:Emitter(jet, SMOKE, water:Lerp(WHITE, 0.7), {
		Rate = 160, Speed = NumberRange.new(8, 20), Lifetime = NumberRange.new(0.6, 1.3), Size = NumberSequence.new(2, 5), Acceleration = Vector3.new(0, -30, 0),
	})
	stage:Throw(Vector3.new(0, 2, 0), 40 + stage.Power * 8, water, { Material = Enum.Material.Glass, Transparency = 0.25, Out = 12, Up = 40, Size = 0.8 })
	stage.Model.Parent = stage.Folder
	stage:Animate(0.7, function(alpha)
		stage.Model:PivotTo(CFrame.new(ORIGIN + Vector3.new(0, -4 + alpha * 24, 0)) * CFrame.Angles(alpha * 9, alpha * 5, 0))
	end, Enum.EasingStyle.Quart)
	spray.Enabled = false
	stage:Tween(jet, 0.6, { Size = Vector3.new(1, 3, 3), Position = ORIGIN, Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	stage:Throw(Vector3.new(0, 14, 0), 24, water, { Material = Enum.Material.Glass, Transparency = 0.25, Out = 9, Up = 6, Size = 0.6 })
	stage:Present(Vector3.new(0, 20, 0), 1.1, Enum.EasingStyle.Bounce)
end

function Scenes.Geode(stage)
	local rock = Color3.fromRGB(82, 78, 86)
	stage:Floor(Color3.fromRGB(96, 88, 80), Enum.Material.Rock)
	stage:Look(Vector3.new(8, 5, 23), Vector3.new(0, 16, 0))
	local boulder = StoneIcon.CloneModel({ Name = "Coal Chunk" })
	for _, part in ipairs(boulder:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.Color = part.Color:Lerp(rock, 0.75)
		end
	end
	boulder:ScaleTo(boulder:GetScale() * 4)
	boulder.Parent = stage.Folder
	local rest = Vector3.new(0, 4.2, 0)
	stage:Look(Vector3.new(6, 6, 24), Vector3.new(0, 4, 0), 0.7)
	stage:Animate(0.6, function(alpha)
		boulder:PivotTo(CFrame.new(ORIGIN + rest + Vector3.new(0, 42 * (1 - alpha), 0)) * CFrame.Angles(alpha * 3, 0, alpha * 2))
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	stage:Sound("Boom", 0.7, 1)
	stage:Quake(2.2)
	stage:Dust(Vector3.new(0, 1, 0), rock, 34, 4)
	stage:Throw(Vector3.new(0, 0.5, 0), 16, rock, { Out = 18, Up = 14 })
	stage:Wait(0.5)

	-- Each shake lets more light out.
	local beams = {}
	local landed = CFrame.new(ORIGIN + rest) * CFrame.Angles(3, 0, 2)
	for crack = 1, 3 do
		stage:Sound("Thud", 1, 0.7 + crack * 0.15)
		stage:Quake(0.6 + crack * 0.3)
		for ray = 1, 3 + crack do
			local direction = CFrame.Angles(0, ray * 2.4 + crack, 0) * CFrame.Angles(math.rad(ray * 23 % 70 - 10), 0, 0)
			local beam = stage:Part(Vector3.new(0.25, 0.25, 1), CFrame.new(rest) * direction, stage.Color, Enum.Material.Neon, 0.2)
			table.insert(beams, beam)
			local length = 9 + crack * 3
			stage:Tween(beam, 0.3, { Size = Vector3.new(0.5, 0.5, length), CFrame = CFrame.new(ORIGIN + rest) * direction * CFrame.new(0, 0, -length / 2) })
		end
		stage:Animate(0.4, function(alpha)
			boulder:PivotTo(landed * CFrame.Angles(math.sin(alpha * 22) * 0.07 * crack, 0, math.cos(alpha * 19) * 0.07 * crack))
		end, Enum.EasingStyle.Linear)
		stage:Wait(0.16)
	end
	boulder:Destroy()
	for _, beam in ipairs(beams) do
		stage:Tween(beam, 0.35, { Transparency = 1 })
	end
	stage:Sound("Boom", 0.9, 1.1)
	stage:Flash(stage.Color, 0.9)
	stage:Quake(2.6)
	stage:Shockwave(stage.Color, 34)
	stage:Throw(rest, 44 + stage.Power * 8, rock, { Out = 24, Up = 22, Size = 2 })
	stage:Throw(rest, 20, stage.Color, { Out = 20, Up = 26, Size = 0.6, Material = Enum.Material.Neon })
	stage:Dust(rest, rock, 24, 4)
	stage:Present(rest, 0.7)
end

function Scenes.Crystal(stage)
	stage:Floor(Color3.fromRGB(58, 66, 92), Enum.Material.Slate)
	stage:Look(Vector3.new(10, 9, 27), Vector3.new(0, 1, 0))
	-- A sharp four-sided spike that shoots up. Returns its parts.
	local function spike(position, lean, width, height)
		local base = CFrame.new(position) * lean * CFrame.Angles(0, math.rad(45), 0)
		local color = stage.Color:Lerp(WHITE, math.random() * 0.3)
		local parts = {}
		for quarter = 0, 3 do
			local function pose(tall)
				return base * CFrame.new(0, tall / 2 - 0.2, 0) * CFrame.Angles(0, math.rad(quarter * 90), 0) * CFrame.new(-width / 4, 0, width / 4)
			end
			local part = Instance.new("CornerWedgePart")
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
			part.Color = quarter % 2 == 0 and color or color:Lerp(BLACK, 0.22)
			part.Material = Enum.Material.Glass
			part.Transparency = 0.08
			part.Size = Vector3.new(width / 2, 0.1, width / 2)
			part.CFrame = pose(0.1) + ORIGIN
			part.Parent = stage.Folder
			stage:Tween(part, 0.28, { Size = Vector3.new(width / 2, height, width / 2), CFrame = pose(height) + ORIGIN }, Enum.EasingStyle.Back)
			parts[quarter + 1] = part
		end
		return parts
	end
	local front = {}
	-- Rings of crystal close in on the middle.
	for ring = 4, 1, -1 do
		local radius = ring * 3.6
		for index = 1, 5 + ring * 2 do
			local angle = index * 2 * math.pi / (5 + ring * 2) + ring
			local position = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			local height = 3.4 + (4 - ring) * 1.4 + math.random() * 2
			if position.Z > 5 then
				height *= 0.55
			end
			local parts = spike(position, CFrame.Angles(math.sin(angle) * 0.35, 0, -math.cos(angle) * 0.35), 1.5 + math.random() * 1.1, height)
			if ring <= 2 or position.Z > 0 then
				for _, part in ipairs(parts) do
					table.insert(front, part)
				end
			end
		end
		stage:Quake(0.9)
		stage:Sound("Thud", 0.8, 1.7 - ring * 0.15)
		stage:Wait(0.3)
	end
	stage:Look(Vector3.new(0, 6, 24), Vector3.new(0, 4, 0), 0.8)
	local cocoon = spike(Vector3.zero, CFrame.new(), 7, 13)
	for index = 1, 5 do
		local angle = index * 2 * math.pi / 5
		for _, part in ipairs(spike(Vector3.new(math.cos(angle) * 2, 0, math.sin(angle) * 2), CFrame.Angles(math.sin(angle) * 0.25, 0, -math.cos(angle) * 0.25), 4, 9)) do
			table.insert(cocoon, part)
		end
	end
	stage:Sound("Whoosh", 0.5, 1.3)
	stage:Wait(0.55)
	for _, part in ipairs(cocoon) do
		part.Material = Enum.Material.Neon
		stage:Tween(part, 0.5, { Color = WHITE })
	end
	stage:Animate(0.55, function(alpha) stage:Quake(alpha * 1.2) end)
	for _, part in ipairs(cocoon) do
		part:Destroy()
	end
	-- Everything between the camera and the stone shatters with it.
	for _, part in ipairs(front) do
		stage:Tween(part, 0.3, { Transparency = 1, Size = part.Size * 0.6 })
	end
	stage:Sound("Boom", 0.6, 1.7)
	stage:Flash(stage.Color, 0.8)
	stage:Quake(2)
	stage:Shockwave(stage.Color, 30)
	stage:Throw(Vector3.new(0, 5, 0), 50 + stage.Power * 10, stage.Color, { Material = Enum.Material.Glass, Transparency = 0.1, Out = 22, Up = 18, Size = 1.1 })
	stage:Present(Vector3.new(0, 5, 0), 0.6)
end

function Scenes.Storm(stage)
	stage:Floor(Color3.fromRGB(52, 56, 74), Enum.Material.Slate)
	stage:Look(Vector3.new(-6, 5, 32), Vector3.new(0, 12, 0))
	for index = 1, 26 do
		local angle = index * 2.4
		local radius = (index * 1.9) % 26
		local cloud = stage:Ball(11 + index % 5 * 2, Vector3.new(math.cos(angle) * radius, 32 + index % 4 * 1.5, math.sin(angle) * radius - 6), Color3.fromRGB(46, 48, 62), Enum.Material.SmoothPlastic)
		stage:Tween(cloud, 4, { Position = cloud.Position + Vector3.new(3, 0, 0) }, Enum.EasingStyle.Linear)
	end
	local rain = stage:Part(Vector3.new(50, 1, 40), CFrame.new(0, 28, 0), WHITE, Enum.Material.SmoothPlastic, 1)
	stage:Emitter(rain, SPARKLE, Color3.fromRGB(160, 190, 255), {
		Rate = 260, Speed = NumberRange.new(60, 70), Lifetime = NumberRange.new(0.45), EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(2, 2), Size = NumberSequence.new(0.25), Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(-2),
	})
	local boltColor = stage.Color:Lerp(Color3.fromRGB(170, 205, 255), 0.6)
	local function bolt(target, width)
		local from = target + Vector3.new(math.random(-8, 8), 32, math.random(-6, 2))
		local pieces, previous = {}, from
		for step = 1, 9 do
			local point = from:Lerp(target, step / 9)
			if step < 9 then
				point += Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 5
			end
			local length = (point - previous).Magnitude
			table.insert(pieces, stage:Part(Vector3.new(width, width, length), CFrame.lookAt(previous, point) * CFrame.new(0, 0, -length / 2), boltColor, Enum.Material.Neon))
			previous = point
		end
		for _, piece in ipairs(pieces) do
			stage:Tween(piece, 0.35, { Transparency = 1, Size = Vector3.new(0.05, 0.05, piece.Size.Z) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
		stage:Flash(boltColor, 0.25 + width * 0.35)
		stage:Quake(width * 1.6)
		stage:Sound("Boom", 0.35 + width * 0.3, 1.7 - width * 0.5)
		stage:Sparks(target + Vector3.new(0, 0.5, 0), boltColor, 26)
		stage:Throw(target, 7, Color3.fromRGB(60, 62, 78), { Out = 9, Up = 17 })
	end
	stage:Wait(0.5)
	for index = 1, 3 + stage.Power do
		local side = index % 2 == 0 and 1 or -1
		bolt(Vector3.new(side * (13 - index), 0, -7 + index), 0.45)
		stage:Wait(0.42 - index * 0.035)
	end
	stage:Look(Vector3.new(0, 5, 25), Vector3.new(0, 4, 0), 0.4)
	stage:Wait(0.45)
	bolt(Vector3.new(-1, 0, 0), 0.7)
	bolt(Vector3.new(1, 0, 0), 0.7)
	bolt(Vector3.zero, 1.5)
	stage:Shockwave(boltColor, 36)
	stage:Throw(Vector3.zero, 26, Color3.fromRGB(60, 62, 78), { Out = 18, Up = 28, Size = 1.4 })
	stage:Present(Vector3.new(0, 0, 0), 0.7)
end

local function gear(stage, center, radius, color)
	local pieces = {}
	local function add(size, offset, tint, shape)
		table.insert(pieces, { Part = stage:Part(size, CFrame.new(), tint, Enum.Material.Metal, 0, shape), Offset = offset })
	end
	local disc = CFrame.Angles(0, math.rad(90), 0)
	add(Vector3.new(1.2, radius * 2, radius * 2), disc, color, Enum.PartType.Cylinder)
	add(Vector3.new(1.4, radius * 1.3, radius * 1.3), disc, color:Lerp(BLACK, 0.55), Enum.PartType.Cylinder)
	add(Vector3.new(1.6, radius * 0.6, radius * 0.6), disc, color, Enum.PartType.Cylinder)
	for tooth = 1, 12 do
		add(Vector3.new(radius * 0.26, radius * 0.34, 1.1), CFrame.Angles(0, 0, tooth * math.pi / 6) * CFrame.new(0, radius * 1.1, 0), color)
	end
	local object = { Angle = 0, Center = center, Speed = 0 }
	table.insert(stage.Spinners, function(dt)
		object.Angle += object.Speed * dt
		local base = CFrame.new(ORIGIN + object.Center) * CFrame.Angles(0, 0, object.Angle)
		for _, piece in ipairs(pieces) do
			piece.Part.CFrame = base * piece.Offset
		end
	end)
	return object
end

function Scenes.Forge(stage)
	stage:Floor(Color3.fromRGB(62, 54, 52), Enum.Material.DiamondPlate, Color3.fromRGB(74, 60, 50))
	stage:Light(Vector3.new(0, 3, 6), Color3.fromRGB(255, 130, 50), 24, 0.5)
	stage:Look(Vector3.new(7, 7, 28), Vector3.new(0, 6, 0))
	local gears = {
		gear(stage, Vector3.new(-13, -10, -9), 7, BRASS),
		gear(stage, Vector3.new(13, -10, -9), 7, BRASS),
		gear(stage, Vector3.new(-3, -12, -14), 9, Color3.fromRGB(120, 92, 56)),
	}
	stage:Sound("Whoosh", 0.4, 0.8)
	stage:Animate(0.8, function(alpha)
		gears[1].Center = Vector3.new(-13, -10 + 16 * alpha, -9)
		gears[2].Center = Vector3.new(13, -10 + 16 * alpha, -9)
		gears[3].Center = Vector3.new(-1, -12 + 24 * alpha, -14)
		stage:Quake(0.35)
	end, Enum.EasingStyle.Back)
	stage:Part(Vector3.new(8, 2, 5), CFrame.new(0, 1, 0), Color3.fromRGB(70, 74, 84), Enum.Material.Metal)
	local ingot = stage:Part(Vector3.new(4.5, 1.6, 2.6), CFrame.new(0, 2.8, 0), Color3.fromRGB(255, 120, 40), Enum.Material.Neon)
	local head = stage:Part(Vector3.new(7, 4.5, 5), CFrame.new(0, 17, 0), Color3.fromRGB(94, 98, 110), Enum.Material.Metal)
	local shaft = stage:Part(Vector3.new(2, 26, 2), CFrame.new(0, 32, 0), BRASS, Enum.Material.Metal)
	local function press(y)
		head.CFrame = CFrame.new(ORIGIN + Vector3.new(0, y + 2.25, 0))
		shaft.CFrame = CFrame.new(ORIGIN + Vector3.new(0, y + 17, 0))
	end
	for slam = 1, 3 + math.min(stage.Power - 1, 2) do
		for index, item in ipairs(gears) do
			item.Speed = (index == 2 and -1 or 1) * (0.8 + slam * 0.9)
		end
		stage:Animate(0.34, function(alpha) press(6 + 10 * alpha) end)
		stage:Animate(0.11, function(alpha) press(16 - 12.4 * alpha) end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		stage:Sound("Boom", 0.5, 1.6)
		stage:Sound("Thud", 1, 0.6)
		stage:Quake(1.1 + slam * 0.3)
		stage:Flash(Color3.fromRGB(255, 170, 80), 0.2)
		stage:Sparks(Vector3.new(0, 3.4, 2), Color3.fromRGB(255, 190, 90), 40)
		stage:Throw(Vector3.new(0, 3.4, 0), 12, Color3.fromRGB(255, 160, 60), { Material = Enum.Material.Neon, Size = 0.35, Out = 18, Up = 18, Life = 1.2 })
		ingot.Color = ingot.Color:Lerp(stage.Color, 0.45)
		stage:Animate(0.12, function(alpha) press(3.6 + 2.4 * alpha) end)
	end
	stage:Flash(stage.Color, 0.9)
	stage:Shockwave(stage.Color, 30, 2.4)
	ingot:Destroy()
	stage:Sound("Whoosh", 0.4, 1.6)
	stage:Tween(head, 0.6, { Position = ORIGIN + Vector3.new(0, 32, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	stage:Tween(shaft, 0.6, { Position = ORIGIN + Vector3.new(0, 47, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	stage:Puff(Vector3.new(0, 3, 0), SMOKE, WHITE, 26, { Speed = NumberRange.new(6, 14), Lifetime = NumberRange.new(0.8, 1.5), Size = NumberSequence.new(2, 5), Drag = 2 })
	stage:Present(Vector3.new(0, 3, 0), 0.8)
end

function Scenes.Runes(stage)
	stage:Floor(Color3.fromRGB(44, 38, 66), Enum.Material.Slate)
	stage:Light(Vector3.new(0, 5, 3), stage.Color, 26, 0.4)
	stage:Look(Vector3.new(0, 20, 20), Vector3.new(0, 0, 0))
	stage:Look(Vector3.new(0, 11, 26), Vector3.new(0, 2, 0), 2.4)
	local circle = {}
	-- The circle draws itself, ring by ring.
	for ring = 1, 3 do
		local radius, segments = ring * 3.4, 12 + ring * 6
		local length = 2 * math.pi * radius / segments
		stage:Sound("Whoosh", 0.25, 1.2 + ring * 0.25)
		for segment = 1, segments do
			local base = CFrame.Angles(0, segment * 2 * math.pi / segments, 0) * CFrame.new(0, 0.2, radius)
			table.insert(circle, stage:Part(Vector3.new(length, 0.2, 0.28), base, stage.Color, Enum.Material.Neon))
			if segment % 3 == 0 and ring < 3 then
				table.insert(circle, stage:Part(Vector3.new(0.2, 0.2, 3.2), base * CFrame.new(0, 0, 1.7) * CFrame.Angles(0, (segment % 2 - 0.5) * 0.9, 0), stage.Color:Lerp(WHITE, 0.4), Enum.Material.Neon))
			end
			if segment % 3 == 0 then
				stage:Wait(0.02)
			end
		end
	end
	-- Glyph stones rise, orbit faster and faster, then collide.
	local glyphs, orbit = {}, { Radius = 11, Height = 0, Speed = 0.6, Angle = 0 }
	for index = 1, 8 do
		glyphs[index] = {
			stage:Part(Vector3.new(1.5, 2.3, 0.5), CFrame.new(0, -5, 0), Color3.fromRGB(70, 62, 98), Enum.Material.Slate),
			stage:Part(Vector3.new(0.25, 1.5, 0.6), CFrame.new(0, -5, 0), stage.Color, Enum.Material.Neon),
			stage:Part(Vector3.new(0.9, 0.25, 0.6), CFrame.new(0, -5, 0), stage.Color, Enum.Material.Neon),
		}
	end
	table.insert(stage.Spinners, function(dt)
		orbit.Angle += orbit.Speed * dt
		for index, group in ipairs(glyphs) do
			local angle = orbit.Angle + index * math.pi / 4
			local cframe = CFrame.new(ORIGIN) * CFrame.Angles(0, angle, 0) * CFrame.new(0, orbit.Height + math.sin(angle * 2) * 0.5, orbit.Radius)
			group[1].CFrame = cframe
			group[2].CFrame = cframe
			group[3].CFrame = cframe * CFrame.new(0, index % 3 * 0.4 - 0.4, 0) * CFrame.Angles(0, 0, index * 0.8)
		end
	end)
	stage:Animate(0.8, function(alpha)
		orbit.Height = 5 * alpha
		orbit.Speed = 0.6 + alpha * 3
	end)
	stage:Sound("Whoosh", 0.7, 1)
	stage:Look(Vector3.new(0, 6, 24), Vector3.new(0, 4, 0), 1.1)
	stage:Animate(1.1, function(alpha)
		orbit.Radius = 11 - 10 * alpha
		orbit.Speed = 3.6 + alpha * 16
		stage:Quake(alpha)
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, group in ipairs(glyphs) do
		for _, part in ipairs(group) do
			part:Destroy()
		end
	end
	table.clear(glyphs)
	stage:Sound("Boom", 0.7, 1.3)
	stage:Flash(stage.Color, 1)
	stage:Quake(2.2)
	stage:Shockwave(stage.Color, 36)
	stage:Shockwave(WHITE, 24, 4)
	for _, part in ipairs(circle) do
		stage:Tween(part, 1, { Transparency = 0.8 })
	end
	stage:Throw(Vector3.new(0, 5, 0), 34, stage.Color, { Material = Enum.Material.Neon, Size = 0.5, Out = 20, Up = 14, Gravity = 0.3 })
	stage:Present(Vector3.new(0, 5, 0), 0.6)
end

function Scenes.Void(stage)
	stage:Floor(Color3.fromRGB(34, 28, 48), Enum.Material.Slate)
	stage:Look(Vector3.new(0, 7, 30), Vector3.new(0, 7, 0))
	local center = Vector3.new(0, 8, 0)
	local hole = stage:Ball(0.4, center, BLACK, Enum.Material.SmoothPlastic)
	local halo = stage:Ball(0.5, center, stage.Color, Enum.Material.Neon, 0.75)
	-- Swirling dust ring.
	local dust, spin = {}, { Angle = 0, Scale = 0.1 }
	for index = 1, 60 do
		dust[index] = stage:Part(Vector3.new(0.9, 0.16, 0.16), CFrame.new(center), index % 3 == 0 and WHITE or stage.Color, Enum.Material.Neon, 0.15)
	end
	table.insert(stage.Spinners, function(dt)
		spin.Angle += dt * 3.2
		for index, part in ipairs(dust) do
			local radius = (4.4 + index % 6 * 0.75) * spin.Scale
			part.CFrame = CFrame.new(ORIGIN + center) * CFrame.Angles(math.rad(20), 0, math.rad(12)) * CFrame.Angles(0, spin.Angle * (7 / (4 + index % 6)) + index * 2.4, 0) * CFrame.new(0, 0, radius)
		end
	end)
	stage:Sound("Whoosh", 0.8, 0.5)
	stage:Tween(hole, 1.4, { Size = Vector3.one * 6 }, Enum.EasingStyle.Back)
	stage:Tween(halo, 1.4, { Size = Vector3.one * 7.4 }, Enum.EasingStyle.Back)
	stage:Tween(stage.Grade, 1.4, { Saturation = -0.6, Contrast = 0.25 })
	stage:Animate(1.4, function(alpha)
		spin.Scale = 0.1 + alpha * 1.1
		stage:Quake(alpha * 0.4)
	end)
	-- The ground is torn up and pulled in.
	stage:Tween(stage.Camera, 2, { FieldOfView = 66 })
	for wave = 1, 3 + math.min(stage.Power, 3) do
		if stage.Skipped then
			break
		end
		for index = 1, 9 do
			local angle = wave + index * 0.7
			local from = Vector3.new(math.cos(angle) * 20, 0, math.sin(angle) * 14 - 3)
			local chunk = stage:Part(Vector3.one * (0.8 + math.random() * 1.8), CFrame.new(from), Color3.fromRGB(58, 48, 78), Enum.Material.Rock)
			stage:Tween(chunk, 0.75 + math.random() * 0.3, {
				CFrame = CFrame.new(ORIGIN + center) * CFrame.Angles(5, 4, 3), Size = Vector3.one * 0.05,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		end
		stage:Quake(0.6 + wave * 0.15)
		stage:Wait(0.3)
	end
	-- Implosion, a moment of nothing, then everything comes back out.
	stage:Tween(hole, 0.3, { Size = Vector3.one * 0.05 }, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
	stage:Tween(halo, 0.3, { Size = Vector3.one * 0.05 }, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
	stage:Animate(0.3, function(alpha) spin.Scale = 1.2 * (1 - alpha) end, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
	for _, part in ipairs(dust) do
		part:Destroy()
	end
	table.clear(dust)
	hole:Destroy()
	halo:Destroy()
	stage:Wait(0.45)
	stage:Tween(stage.Camera, 0.3, { FieldOfView = 50 })
	stage:Tween(stage.Grade, 0.3, { Saturation = 0, Contrast = 0 })
	stage:Sound("Boom", 1, 0.6)
	stage:Flash(stage.Color, 1)
	stage:Quake(3.2)
	stage:Shockwave(stage.Color, 44, 8)
	stage:Shockwave(WHITE, 30, 0.4)
	stage:Throw(center, 50, stage.Color, { Material = Enum.Material.Neon, Size = 0.5, Out = 28, Up = 12, Gravity = 0.2 })
	stage:Present(center, 0.9)
end

function Scenes.Divine(stage)
	stage:Floor(Color3.fromRGB(92, 84, 120), Enum.Material.Marble, Color3.fromRGB(120, 108, 140))
	stage:Look(Vector3.new(0, 3, 26), Vector3.new(0, 24, 0))
	for index = 1, 34 do
		local angle, radius = index * 2.4, 9 + (index * 3.1) % 30
		stage:Ball(6 + index % 5, Vector3.new(math.cos(angle) * radius, -1.5, math.sin(angle) * radius - 14), Color3.fromRGB(118, 112, 152), Enum.Material.SmoothPlastic)
	end
	stage:Sound("Whoosh", 0.4, 0.6)
	local beams = {}
	for index, radius in ipairs({ 1.6, 3.4, 5.6 }) do
		local beam = stage:Column(0.05, 90, Vector3.new(0, 45, 0), GOLD:Lerp(WHITE, 0.8 - index * 0.2), Enum.Material.Neon, 0.45 + index * 0.15)
		stage:Tween(beam, 0.9, { Size = Vector3.new(90, radius * 2, radius * 2) }, Enum.EasingStyle.Quart)
		beams[index] = beam
	end
	local motes = stage:Part(Vector3.new(26, 1, 20), CFrame.new(0, 26, 0), WHITE, Enum.Material.SmoothPlastic, 1)
	stage:Emitter(motes, SPARKLE, GOLD:Lerp(WHITE, 0.4), {
		Rate = 60, Speed = NumberRange.new(5, 9), Lifetime = NumberRange.new(2, 3.5), EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(25, 25), Size = NumberSequence.new(0.7, 0), LightEmission = 1,
	})
	stage:Wait(0.9)

	-- Halos ride down with the stone.
	local halos, state = {}, { Height = 46, Angle = 0 }
	for ring = 1, 1 + math.min(stage.Power, 3) do
		for segment = 1, 24 do
			local radius = 3.4 + ring * 1.3
			table.insert(halos, {
				Part = stage:Part(Vector3.new(2 * math.pi * radius / 24 * 1.05, 0.22, 0.4), CFrame.new(0, 46, 0), ring % 2 == 0 and WHITE or GOLD, Enum.Material.Neon),
				Offset = CFrame.Angles(math.rad(ring * 14 - 20), 0, math.rad(ring * 11 - 18)) * CFrame.Angles(0, segment * math.pi / 12, 0) * CFrame.new(0, 0, radius),
			})
		end
	end
	table.insert(stage.Spinners, function(dt)
		state.Angle += dt * 1.1
		for _, halo in ipairs(halos) do
			halo.Part.CFrame = CFrame.new(ORIGIN + Vector3.new(0, state.Height, 0)) * CFrame.Angles(0, state.Angle, 0) * halo.Offset
		end
	end)
	stage.Model.Parent = stage.Folder
	stage:Look(Vector3.new(0, 5.4, 24), Vector3.new(0, 4, 0), 2.6)
	stage:Sound("Shimmer", 0.4, 0.8)
	stage:Animate(2.6, function(alpha)
		state.Height = 46 + (STONE_REST.Y - 46) * alpha
		stage.Model:PivotTo(CFrame.new(ORIGIN + Vector3.new(0, state.Height, 0)) * CFrame.Angles(0, (1 - alpha) * 8, 0))
	end, Enum.EasingStyle.Sine)
	state.Height = STONE_REST.Y
	stage:Flash(GOLD, 0.7)
	stage:Sound("Boom", 0.5, 0.7)
	stage:Quake(1.4)
	stage:Shockwave(GOLD, 40)
	stage:Sparks(STONE_REST, GOLD, 60)
	for index, beam in ipairs(beams) do
		stage:Tween(beam, 0.8, { Transparency = 0.9 + index * 0.025 })
	end
	for _, halo in ipairs(halos) do
		stage:Tween(halo.Part, 1.2, { Transparency = 0.82 })
	end
	stage:Present(STONE_REST, 0.4)
end

---------------------------------------------------------------------------

function Cinematics.Preload()
	local sounds = {}
	for _, id in pairs(SOUNDS) do
		local sound = Instance.new("Sound")
		sound.SoundId = id
		table.insert(sounds, sound)
	end
	task.spawn(function()
		ContentProvider:PreloadAsync(sounds)
	end)
end

-- Starts a scene. Returns a handle with Skip(), Destroy(), and Finished, or
-- nil when the stone has no model.
function Cinematics.Play(result, power)
	if not StoneIcon.HasModel(result) then
		return nil
	end
	local stage = Stage.new(result, power)
	local handle = { Finished = false }
	function handle.Skip()
		stage.Skipped = true
	end
	function handle.Destroy()
		stage:Destroy()
	end
	task.spawn(function()
		local ok, message = pcall(Scenes[SCENE_BY_STONE[result.Id] or "Dig"], stage)
		if not stage.Destroyed then
			if not ok then
				warn("Roll cinematic failed:", message)
				stage.Skipped = true
			end
			stage:Settle()
		end
		handle.Finished = true
	end)
	return handle
end

return Cinematics
