-- 3D cutscenes for rolled stones: meteors, digging, storms and so on.
-- Everything is built on this client only, on a stage high above the map, and
-- removed afterwards. RollReveal draws the text on top.
--
-- The places (mine, foundry, temple and so on) are Blender models that live in
-- the Studio place: ReplicatedStorage.StageSets. Pieces that move are grouped.

local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage.Shared.Config)
local OreEffects = require(ReplicatedStorage.Shared.OreEffects)
local StoneThemes = require(ReplicatedStorage.Shared.StoneThemes)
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
local EMBER = Color3.fromRGB(255, 130, 45)
local LAMP = Color3.fromRGB(255, 176, 84)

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
local GLOW = "rbxasset://textures/particles/forcefield_glow_main.dds"
local VORTEX = "rbxasset://textures/particles/forcefield_vortex_main.dds"
local RING = "rbxasset://textures/particles/explosion01_shockwave_main.dds"

local rgb, V3 = Color3.fromRGB, Vector3.new

-- Where each scene happens. Sky: color of the horizon, left out in a cave or a
-- hall. Air: haze with distance. Motes: what floats around. Glows and Flames:
-- lamps and fires as { x, y, z, size }.
local PLACES = {
	Dig = {
		Set = "Mine", Ambient = rgb(232, 205, 182), Air = { rgb(120, 84, 56), 0.36 },
		Motes = { Texture = GLOW, Color = rgb(255, 205, 140), Rate = 26, Size = 0.28, Rise = 0.05, Light = 0.8 },
		Glows = { { -6, 11, -9, 8 }, { 7.5, 10.4, -9, 8 }, { -1, 10.5, -21, 8 }, { 4.5, 9, -32, 8 } },
	},
	Meteor = {
		Set = "Crater", Sky = rgb(176, 104, 132), Ambient = rgb(212, 196, 214), Air = { rgb(140, 92, 120), 0.3 },
		Motes = { Texture = SMOKE, Color = rgb(150, 128, 140), Rate = 16, Size = 0.35, Rise = 0.1, Light = 0.1 },
	},
	Geyser = {
		Set = "Springs", Sky = rgb(150, 196, 220), Ambient = rgb(218, 220, 222), Air = { rgb(160, 196, 214), 0.3 },
		Motes = { Texture = GLOW, Color = rgb(214, 255, 190), Rate = 20, Size = 0.35, Rise = 0.1, Light = 0.8 },
		Mist = { rgb(226, 244, 250), 0.35 },
	},
	Geode = {
		Set = "Cavern", Ambient = rgb(206, 200, 226), Air = { rgb(82, 72, 118), 0.34 },
		Motes = { Texture = GLOW, Color = rgb(140, 255, 214), Rate = 28, Size = 0.32, Rise = 0.2, Light = 1 },
		Mist = { rgb(150, 140, 190), 0.16 },
	},
	Crystal = {
		Set = "Crystals", Ambient = rgb(208, 212, 234), Air = { rgb(64, 78, 140), 0.32 },
		Motes = { Texture = SPARKLE, Rate = 30, Size = 0.6, Rise = 0.05, Light = 1 },
		Mist = { rgb(140, 160, 220), 0.18 },
	},
	Storm = {
		Set = "Peak", Sky = rgb(92, 106, 142), Ambient = rgb(190, 198, 222), Air = { rgb(74, 88, 124), 0.36 },
		Motes = { Texture = SMOKE, Color = rgb(150, 160, 190), Rate = 14, Size = 0.4, Rise = 0, Light = 0.1 },
		Glows = { { -15, 20.8, -11, 7 }, { 15, 20.8, -11, 7 } }, GlowColor = rgb(140, 190, 255),
		Mist = { rgb(120, 134, 170), 0.3 },
	},
	Forge = {
		Set = "Foundry", Ambient = rgb(226, 204, 190), Air = { rgb(120, 66, 40), 0.3 },
		Motes = { Texture = SPARKLE, Color = EMBER, Rate = 34, Size = 0.35, Rise = 1.6, Light = 1 },
		Glows = { { -24.6, 4.6, -10.8, 15 }, { 24.6, 4.6, -10.8, 15 }, { -15, 17, -4, 8 }, { -23, 18, -23, 20 }, { 23, 18, -23, 20 } },
	},
	Runes = {
		Set = "Circle", Sky = rgb(96, 84, 150), Ambient = rgb(200, 200, 224), Air = { rgb(78, 74, 126), 0.34 },
		Motes = { Texture = GLOW, Rate = 24, Size = 0.4, Rise = 0.5, Light = 1 },
		Flames = { { 13.4, 5, -6.3, 1.5 }, { 6.3, 5, -13.4, 1.5 }, { -6.3, 5, -13.4, 1.5 }, { -13.4, 5, -6.3, 1.5 } },
		Mist = { rgb(130, 130, 180), 0.22 },
	},
	Void = {
		Set = "Rift", Sky = rgb(74, 46, 116), Ambient = rgb(206, 194, 228), Air = { rgb(70, 46, 110), 0.3 },
		Motes = { Texture = GLOW, Rate = 24, Size = 0.4, Rise = 0.4, Light = 0.9 },
		Mist = { rgb(80, 56, 120), 0.2 },
	},
	Divine = {
		Set = "Temple", Sky = rgb(236, 196, 170), Ambient = rgb(224, 214, 222), Air = { rgb(222, 184, 176), 0.26 },
		Motes = { Texture = SPARKLE, Color = rgb(255, 226, 150), Rate = 34, Size = 0.6, Rise = -0.3, Light = 1 },
		Flames = { { 12.1, 5.7, -9.5, 1.7 }, { 3.2, 5.7, -15.1, 1.7 }, { -3.2, 5.7, -15.1, 1.7 }, { -12.1, 5.7, -9.5, 1.7 } },
	},
}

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
local mapAir
local returnTweens = {}

local Stage = {}
Stage.__index = Stage

function Stage.new(result, power, scene)
	local self = setmetatable({}, Stage)
	ORIGIN = workspace.CurrentCamera.Focus.Position + Vector3.new(0, STAGE_HEIGHT, 0)
	self.Folder = Instance.new("Folder")
	self.Folder.Name = "RollCinematic"
	self.Color = Config.GetMutation(result.Mutation).Color or Theme.RarityColor(result.Rarity)
	self.Power = power -- 1 to 5, bigger for rarer rolls
	local tint, theme = Config.GetMutation(result.Mutation).Color, StoneThemes.Get(result.Id)
	self.Theme = tint and { Element = theme.Element, Color = tint, Accent = tint:Lerp(WHITE, 0.45) } or theme
	self.Rate = ({ 0.3, 0.65, 1 })[Players.LocalPlayer:GetAttribute("Quality") or 3] or 1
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
	self.Scale = self.Model:GetScale() * STONE_SCALE
	self.Model:ScaleTo(self.Scale)

	local camera = workspace.CurrentCamera
	self.Camera = camera
	self.OldFieldOfView = camera.FieldOfView
	self.OldFrame, self.OldFocus = camera.CFrame, camera.Focus.Position
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 50
	self.PromptsWereEnabled = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	self:Look(Vector3.new(0, 7, 27), Vector3.new(0, 3, 0))

	self.Grade = Instance.new("ColorCorrectionEffect")
	self.Grade.Brightness = -1 -- black until Open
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
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air and not mapAir then
		mapAir = { Object = air, Color = air.Color, Density = air.Density, Haze = air.Haze, Decay = air.Decay }
	end
	self.Folder.Parent = workspace
	self.Place = PLACES[scene]
	self:Build(self.Place)

	self.Connection = RunService.RenderStepped:Connect(function(dt)
		self:Step(math.min(dt, 0.05))
	end)
	return self
end

-- Fades in from black. A place that was never on screen before needs a moment
-- until its models are there; the wait happens in the dark, once per place.
local shownPlaces = {}
function Stage:Open()
	if self.Set and not shownPlaces[self.Set] then
		shownPlaces[self.Set] = true
		local everything, loaded = self.Set:GetChildren(), false
		for _, template in ipairs(self.Set.Parent.Bits:GetChildren()) do
			table.insert(everything, template)
		end
		local early = Instance.new("Folder") -- the pieces that appear later on
		early.Parent = self.Folder
		for _, template in ipairs(everything) do
			if template:GetAttribute("Group") ~= "" then
				local part = template:Clone()
				part.CFrame += ORIGIN + STONE_REST
				part.Parent = early
			end
		end
		task.spawn(function()
			ContentProvider:PreloadAsync(everything)
			loaded = true
		end)
		local startedAt = os.clock()
		while not loaded and not self.Skipped and os.clock() - startedAt < 1.5 do
			RunService.RenderStepped:Wait()
		end
		self:Wait(0.6)
		early:Destroy()
	end
	self:Tween(self.Grade, 0.3, { Brightness = 0 })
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
	if self.Orbit and not self.CameraMove then
		-- While the result is on screen the camera swings around the ore and comes closer.
		self.Orbit += dt
		local near = 1 - math.exp(-self.Orbit * 0.5)
		self.CameraPosition = target + CFrame.Angles(0, math.sin(self.Orbit * 0.42) * 0.3, 0) * V3(0, 2.8 - near * 0.5, 20 - near * 2.6)
	end
	if self.Follow then
		target = self.Follow.Position - ORIGIN
		self.CameraTarget = target
	end
	local shake = self.Shake
	self.Shake = math.max(0, shake - dt * math.max(shake * 2.6, 0.4))
	local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * shake
	-- A camera held by hand is never quite still.
	local clock = os.clock()
	jitter += V3(math.sin(clock * 0.9), math.sin(clock * 1.3 + 1), 0) * 0.09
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

---------------------------------------------------------------------------
-- The place around the ore
---------------------------------------------------------------------------

-- Glowing pieces turn white unless their color is deep.
local function deep(color)
	local hue, saturation, value = color:ToHSV()
	return Color3.fromHSV(hue, saturation > 0.05 and math.max(saturation, 0.55) or saturation, value * 0.66)
end

-- A copy of one group of the set: { Parts, Rests, Sizes }. Without a name, the
-- part of the set that never moves.
function Stage:Take(name, frame, scale)
	local group = { Parts = {}, Rests = {}, Sizes = {}, Scale = 1 }
	for _, template in ipairs(self.Set and self.Set:GetChildren() or {}) do
		local look = template:GetAttribute("Look")
		-- Where a place has real flames, its modelled ones stay away.
		if template:GetAttribute("Group") == (name or "") and not (look == "Fire" and self.Place.Flames) then
			local part = template:Clone()
			if look == "Accent" then
				part.Color = deep(self.Theme.Accent)
			elseif look == "Gem" then
				part.Color = self.Theme.Color:Lerp(self.Theme.Accent, 0.35)
			end
			part.Parent = self.Folder
			table.insert(group.Parts, part)
			table.insert(group.Rests, template.CFrame)
			table.insert(group.Sizes, template.Size)
		end
	end
	self:Move(group, frame or CFrame.new(), scale)
	return group
end

function Stage:Move(group, frame, scale)
	scale = math.max(scale or group.Scale, 0.01)
	local frames = {}
	for index, rest in ipairs(group.Rests) do
		if scale ~= group.Scale then
			group.Parts[index].Size = group.Sizes[index] * scale
		end
		frames[index] = (frame * CFrame.new(rest.Position * scale) * rest.Rotation) + ORIGIN
	end
	group.Frame, group.Scale = frame, scale
	workspace:BulkMoveTo(group.Parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Moves a group while the scene goes on.
function Stage:Glide(group, frame, seconds, style, direction, scale)
	local from, fromScale, alpha = group.Frame, group.Scale, 0
	scale = scale or fromScale
	table.insert(self.Spinners, function(dt)
		if alpha < 1 then
			alpha = self.Skipped and 1 or math.min(1, alpha + dt * SPEED / seconds)
			local eased = TweenService:GetValue(alpha, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out)
			self:Move(group, from:Lerp(frame, eased), fromScale + (scale - fromScale) * eased)
		end
	end)
end

function Stage:Drop(group)
	for _, part in ipairs(group.Parts) do
		part:Destroy()
	end
	table.clear(group.Parts)
	table.clear(group.Rests)
end

function Stage:Point(position)
	return self:Part(Vector3.one, CFrame.new(position), WHITE, Enum.Material.SmoothPlastic, 1)
end

function Stage:Glow(position, color, size, strength, behind)
	return OreEffects.Glow(self:Point(position), color, size, strength, behind)
end

function Stage:Flame(position, size, color)
	local holder = self:Point(position)
	self:Emitter(holder, FIRE, ColorSequence.new(rgb(255, 214, 120), color or rgb(255, 84, 24)), {
		Rate = 34 * self.Rate, Speed = NumberRange.new(1.5, 3.5), SpreadAngle = Vector2.new(12, 12), Lifetime = NumberRange.new(0.5, 0.9),
		LightEmission = 0.8, Size = NumberSequence.new(size * 1.9, 0), Acceleration = V3(0, 3.5, 0),
	})
	OreEffects.Glow(holder, color or LAMP, size * 5.5, 0.4)
end

-- Something floating everywhere in a box around the middle.
function Stage:Fill(look, size, position)
	local holder = self:Part(size or V3(46, 18, 38), CFrame.new(position or V3(0, 9, -5)), WHITE, Enum.Material.SmoothPlastic, 1)
	local emitter = self:Emitter(holder, look.Texture, look.Color or self.Theme.Accent:Lerp(WHITE, 0.2), {
		Shape = Enum.ParticleEmitterShape.Box, Rate = look.Rate * self.Rate, Lifetime = NumberRange.new(2.5, 5), Speed = NumberRange.new(0.2, 0.9),
		Acceleration = V3(0.1, look.Rise, 0), LightEmission = look.Light, RotSpeed = NumberRange.new(-40, 40),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, look.Size), NumberSequenceKeypoint.new(0.7, look.Size * 0.8), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new(0.25),
	})
	emitter:Emit(math.floor(look.Rate * 2 * self.Rate)) -- the air is full from the first frame
	return emitter
end

function Stage:Build(place)
	for property in pairs({ Ambient = true, OutdoorAmbient = true }) do
		Lighting[property] = place.Ambient
	end
	if mapAir then
		mapAir.Object.Color, mapAir.Object.Decay, mapAir.Object.Density, mapAir.Object.Haze = place.Air[1], place.Air[1]:Lerp(BLACK, 0.4), place.Air[2], 1
	end
	local sets = ReplicatedStorage:FindFirstChild("StageSets")
	self.Set = sets and sets:FindFirstChild(place.Set)
	if not self.Set then
		self:Floor(rgb(80, 76, 84), Enum.Material.Slate) -- the place without its models
		return
	end
	self:Take()
	local drifting = {}
	for index = 1, 4 do
		for _, name in ipairs({ "Clouds" .. index, "Drift" .. index }) do
			local group = self:Take(name)
			if #group.Parts > 0 then
				table.insert(drifting, group)
			end
		end
	end
	if #drifting > 0 then
		table.insert(self.Spinners, function()
			local clock = os.clock()
			for index, group in ipairs(drifting) do
				self:Move(group, CFrame.Angles(0, math.sin(clock * 0.12 + index * 2) * 0.09, 0) + V3(0, math.sin(clock * 0.5 + index * 1.7) * 0.7, 0))
			end
		end)
	end
	local sky = place.Sky and sets:FindFirstChild("Sky")
	for _, template in ipairs(sky and sky:GetChildren() or {}) do
		local dome = template:Clone()
		dome.Color = place.Sky
		dome.CFrame += ORIGIN
		dome.Parent = self.Folder
	end
	if sky then
		for index = 1, 60 do
			local angle, height = index * 2.4, 34 + (index * 11) % 84
			local reach = 150 * math.sqrt(1 - (height / 140) ^ 2)
			self:Ball(0.45 + (index % 3) * 0.25, V3(math.cos(angle) * reach, height, math.sin(angle) * reach), WHITE, Enum.Material.Neon)
		end
	end
	self:Fill(place.Motes)
	if place.Mist then
		local ground = self:Fill({ Texture = SMOKE, Color = place.Mist[1], Rate = 9, Size = 9, Rise = 0, Light = 0.2 }, V3(60, 1, 30), V3(0, 1.4, -12))
		ground.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1 - place.Mist[2]), NumberSequenceKeypoint.new(1, 1) })
	end
	for _, spot in ipairs(place.Glows or {}) do
		self:Glow(V3(spot[1], spot[2], spot[3]), place.GlowColor or LAMP, spot[4], 0.3)
	end
	for _, spot in ipairs(place.Flames or {}) do
		self:Flame(V3(spot[1], spot[2], spot[3]), spot[4])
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

-- The model of a small piece: a rock, a splinter of crystal and so on.
function Stage:Bit(element)
	local sets = self.Set and self.Set.Parent
	for _, template in ipairs(sets and sets:FindFirstChild("Bits") and sets.Bits:GetChildren() or {}) do
		if template:GetAttribute("Group") == element and template:GetAttribute("Look") == "Gem" then
			return template
		end
	end
	return nil
end

-- Thrown pieces that fall and bounce.
function Stage:Throw(position, count, color, options)
	options = options or {}
	local glass = options.Material == Enum.Material.Glass
	local neon = options.Material == Enum.Material.Neon
	local shape = self:Bit(options.Bit or (glass or neon) and "Crystal" or "Stone")
	if self.Skipped then
		return
	end
	for index = 1, count do
		local size = (options.Size or 1) * (0.4 + math.random())
		local angle = math.random() * math.pi * 2
		local out, up = (options.Out or 14) * (0.4 + math.random()), (options.Up or 24) * (0.5 + math.random() * 0.8)
		local frame = CFrame.new(position) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		local tone = index % 3 == 0 and color:Lerp(WHITE, 0.2) or color
		local part
		if shape then
			part = shape:Clone()
			part.Size = shape.Size * size * (glass and 1.4 or neon and 1.8 or 1.15)
			part.CFrame = frame + ORIGIN
			part.Color, part.Transparency = neon and deep(tone) or tone, options.Transparency or 0
			part.Material = neon and Enum.Material.Neon or part.Material
			part.Parent = self.Folder
		else
			part = self:Part(Vector3.new(size, size * 0.8, size * 0.9), frame, tone, options.Material or Enum.Material.Rock, options.Transparency)
		end
		-- Few pieces fly at the camera, where they would hide the ore.
		local toward = math.sin(angle) * out
		table.insert(self.Debris, {
			Part = part,
			Velocity = Vector3.new(math.cos(angle) * out, up, toward > 0 and toward * 0.3 or toward),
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
	for layer = 1, 2 do
		self:Puff(V3(0, height or 0.6, 0), RING, layer == 1 and color or WHITE, 1, {
			Speed = NumberRange.new(0.01), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.zero, LightEmission = 1,
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Lifetime = NumberRange.new(layer == 1 and 0.75 or 0.5),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, radius * 0.75), NumberSequenceKeypoint.new(1, radius) }),
			Transparency = NumberSequence.new(layer == 1 and 0.1 or 0.5, 1),
		})
	end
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

-- The held breath before a rare ore appears: light rushes into one point, the
-- place darkens and the camera leans in. Longer for rarer rolls.
function Stage:Gather(position, keepLens)
	if self.Power < 2 or self.Skipped then
		return
	end
	local seconds = 0.35 + self.Power * 0.16
	local holder = self:Part(Vector3.one * 26, CFrame.new(position), WHITE, Enum.Material.SmoothPlastic, 1)
	local rush = self:Emitter(holder, SPARKLE, self.Color:Lerp(WHITE, 0.3), {
		Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		Rate = (70 + self.Power * 30) * self.Rate, Speed = NumberRange.new(24, 30), SpreadAngle = Vector2.zero, Lifetime = NumberRange.new(0.4, 0.46),
		LightEmission = 1, Size = NumberSequence.new(0.3, 1.1), Transparency = NumberSequence.new(0.7, 0),
	})
	local core = self:Glow(position, self.Color, 5 + self.Power * 2, 0.8)
	core.Rate = 12
	self:Sound("Shimmer", 0.35, 1.5)
	self:Tween(self.Grade, seconds, { Brightness = -0.1, Contrast = 0.22, Saturation = -0.25 })
	if not keepLens then
		self:Tween(self.Camera, seconds, { FieldOfView = 43 })
	end
	self:Animate(seconds, function(alpha)
		self:Quake(alpha * 0.5)
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	rush.Enabled, core.Enabled = false, false
	core:Clear()
	self:Tween(self.Grade, 0.2, { Contrast = 0, Saturation = 0 })
end

-- Brings the stone in and moves it from one point to its resting place.
function Stage:Present(from, seconds, style)
	self.Model.Parent = self.Folder
	self:Tween(self.Camera, 0.35, { FieldOfView = 50 }, Enum.EasingStyle.Back)
	self:Look(Vector3.new(0, 5.4, 20), Vector3.new(0, 2.6, 0), seconds * 1.2)
	self:Animate(seconds, function(alpha)
		self.Model:ScaleTo(self.Scale * (0.3 + 0.7 * math.max(0, alpha)))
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
	self.Model:ScaleTo(self.Scale)
	self.Model:PivotTo(CFrame.new(ORIGIN + STONE_REST))
	if self.Skipped then
		self:Look(Vector3.new(0, 5.4, 20), Vector3.new(0, 2.6, 0))
	end
	self:Light(STONE_REST + Vector3.new(0, 1, 6), self.Color:Lerp(WHITE, 0.4), 16, 0.3)
	self:Sparks(STONE_REST, self.Color, 20 + self.Power * 14)
	self:Sound("Shimmer", 0.5)
	self:Shockwave(self.Color, 12 + self.Power * 3, 0.8)
	self:Glow(STONE_REST, self.Color:Lerp(self.Theme.Accent, 0.4), 11 + self.Power, 0.3, 4)
	-- Rays behind rare ores, more for rarer ones.
	local rays = self:Point(STONE_REST - V3(0, 0, 3))
	local middle = Instance.new("Attachment")
	middle.Parent = rays
	for index = 1, self.Power >= 2 and 4 + self.Power * 2 or 0 do
		local angle, long = index * 2.4, 9 + self.Power + index % 3 * 2.5
		local tip = Instance.new("Attachment")
		tip.Position = V3(math.cos(angle), math.sin(angle), 0) * long
		tip.Parent = rays
		local ray = Instance.new("Beam")
		ray.Attachment0, ray.Attachment1 = middle, tip
		ray.Width0, ray.Width1 = 0.2, 1.6 + index % 3 * 0.7
		ray.Color = ColorSequence.new(self.Color:Lerp(WHITE, 0.35), self.Color)
		ray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(0.45, 0.8), NumberSequenceKeypoint.new(1, 1) })
		ray.LightEmission, ray.LightInfluence, ray.FaceCamera, ray.Segments = 1, 0, true, 1
		ray.Parent = rays
	end
	local around = OreEffects.Attach(self.Folder, self.Theme, { Radius = 4, Count = 3 + self.Power, Scale = 1.15, Rate = 1.6 * self.Rate })
	local startedAt = os.clock()
	if not self.CameraMove then
		self:Look(V3(0, 5.4, 20), V3(0, 2.6, 0), 0.4)
	end
	self.Orbit = 0
	table.insert(self.Spinners, function()
		local elapsed = os.clock() - startedAt
		local center = ORIGIN + STONE_REST + V3(0, math.sin(elapsed * 1.7) * 0.25, 0)
		self.Model:PivotTo(CFrame.new(center) * CFrame.Angles(math.sin(elapsed * 1.1) * 0.06, elapsed * 0.55, math.sin(elapsed * 0.8) * 0.05))
		rays.CFrame = CFrame.new(ORIGIN + STONE_REST - V3(0, 0, 3)) * CFrame.Angles(0, 0, elapsed * 0.16)
		around.Update(center, os.clock(), TweenService:GetValue(math.min(1, elapsed / 0.6), Enum.EasingStyle.Back, Enum.EasingDirection.Out))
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
	if mapAir then
		for _, property in ipairs({ "Color", "Density", "Haze", "Decay" }) do
			mapAir.Object[property] = mapAir[property]
		end
	end
	returnTweens = {}
	for _, property in ipairs({ "Ambient", "OutdoorAmbient" }) do
		Lighting[property] = RETURN_AMBIENT
		local tween = TweenService:Create(Lighting, TweenInfo.new(RETURN_SECONDS, Enum.EasingStyle.Quart, Enum.EasingDirection.In), { [property] = mapLighting[property] })
		tween:Play()
		table.insert(returnTweens, tween)
	end
	ProximityPromptService.Enabled = self.PromptsWereEnabled
	-- Back to where the player was looking, also if they were moved meanwhile.
	local character = Players.LocalPlayer.Character
	local head = character and character:FindFirstChild("Head")
	self.Camera.FieldOfView = self.OldFieldOfView
	self.Camera.CFrame = self.OldFrame + (head and (head.Position - self.OldFocus) or Vector3.zero)
	self.Camera.CameraType = Enum.CameraType.Custom
end

---------------------------------------------------------------------------
-- Scenes. Each ends with the stone at its resting place.
---------------------------------------------------------------------------

local Scenes = {}

-- A glowing crack that zigzags outward over the ground.
local function crack(stage, turn, length, width, color)
	local here, heading = V3(0, 0.32, 0), turn
	for piece = 1, 4 do
		heading = turn + (piece % 2 == 0 and 0.5 or -0.4) * (0.6 + math.random() * 0.6)
		local step = V3(math.cos(heading), 0, math.sin(heading)) * length / 4
		stage:Part(V3(width * (1.15 - piece * 0.24), 0.1, step.Magnitude + 0.1), CFrame.lookAt(here, here + step) * CFrame.new(0, 0, -step.Magnitude / 2), color or stage.Power == 1 and EMBER or stage.Color, Enum.Material.Neon)
		here += step
	end
end

function Scenes.Dig(stage)
	local dirt = Color3.fromRGB(128, 90, 60)
	stage:Look(V3(10, 6, 19), V3(0, 3, 0))
	stage:Look(V3(7, 4.6, 16), V3(0, 2, 0), 2.6)

	-- A pickaxe that swings by itself, turning around the end of its handle.
	local pick = stage:Take("Pick")
	local function pose(angle)
		stage:Move(pick, CFrame.new(6.6, 1.2, 0) * CFrame.Angles(0, 0, math.rad(angle)))
	end
	pose(-15)
	stage:Wait(0.25)
	for strike = 1, 3 do
		stage:Animate(0.26, function(alpha) pose(-15 - 25 * alpha) end)
		stage:Animate(0.13, function(alpha) pose(-40 + 118 * alpha) end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		stage:Sound("Thud", 0.9, 0.8 + strike * 0.1)
		stage:Quake(0.5 + strike * 0.35)
		stage:Dust(V3(0, 1, 0), dirt, 12, 2.5)
		stage:Sparks(V3(0, 0.8, 0), LAMP, 10 + strike * 5)
		stage:Throw(V3(0, 0.5, 0), 7 + strike * 3, dirt, { Material = Enum.Material.Ground, Out = 8, Up = 17, Size = 0.8 })
		-- The mine answers: grit trickles from the roof.
		for side = -1, 1, 2 do
			stage:Dust(V3(side * (5 + strike * 3), 19, -6 - strike * 3), dirt, 5, 1.6)
			stage:Throw(V3(side * (6 + strike * 2), 18, -7), 3, dirt, { Out = 3, Up = 1, Size = 0.6 })
		end
		-- Light leaks out of longer cracks with each hit.
		for index = 1, 4 do
			crack(stage, strike * 0.7 + index * math.pi / 2, 2.2 + strike * 1.5, 0.3)
		end
		stage:Glow(V3(0, 0.8, 0), stage.Color, 3 + strike * 3, 0.35)
		stage:Animate(0.2, function(alpha) pose(78 - 93 * alpha) end)
	end
	stage:Glide(pick, CFrame.new(16, 5, 4) * CFrame.Angles(0, 0.6, -2), 0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

	-- Pieces of ground lift off, then it bursts.
	stage:Gather(V3(0, 1.5, 0))
	stage:Drop(pick)
	stage:Sound("Boom", 0.5, 1.2)
	stage:Quake(1.6)
	stage:Flash(stage.Color, 0.3)
	stage:Shockwave(stage.Color, 26)
	stage:Dust(V3(0, 1, 0), dirt, 30, 4)
	stage:Throw(V3(0, 1, 0), 26 + stage.Power * 6, dirt, { Material = Enum.Material.Ground, Out = 15, Up = 30, Size = 1.2 })
	stage:Throw(V3(0, 1, 0), 8, stage.Theme.Accent, { Material = Enum.Material.Glass, Out = 11, Up = 26, Size = 0.5 })
	stage:Present(V3(0, -4, 0), 0.8)
end

function Scenes.Meteor(stage)
	local rock = Color3.fromRGB(106, 98, 112)
	-- A rock with a molten core, wrapped in its own fire. Moves with ball.Fly.
	local function fireball(size, from)
		local holder = stage:Point(from)
		local ball = { Holder = holder, Group = stage:Take("Meteor", CFrame.new(from), size / 2) }
		stage:Emitter(holder, FIRE, ColorSequence.new(rgb(255, 200, 100), rgb(255, 70, 16)), {
			Rate = 110 * stage.Rate, Speed = NumberRange.new(0, 3), Lifetime = NumberRange.new(0.4, 0.8), LightEmission = 1, Size = NumberSequence.new(size * 1.35, 0), ZOffset = -size * 0.6,
		})
		stage:Emitter(holder, SMOKE, rgb(120, 104, 110), {
			Rate = 60 * stage.Rate, Speed = NumberRange.new(0, 2), Lifetime = NumberRange.new(1.2, 2.4), LightEmission = 0, Size = NumberSequence.new(size, size * 2.4), ZOffset = -size,
		})
		stage:Emitter(holder, SPARKLE, rgb(255, 210, 130), {
			Rate = 50 * stage.Rate, Speed = NumberRange.new(2, 9), Lifetime = NumberRange.new(0.8, 1.8), LightEmission = 1, Size = NumberSequence.new(size * 0.22, 0),
		})
		OreEffects.Glow(holder, EMBER, size * 5, 0.45, size)
		function ball.Fly(position, turn)
			holder.Position = ORIGIN + position
			stage:Move(ball.Group, CFrame.new(position) * CFrame.Angles(turn, turn * 0.6, 0))
		end
		function ball.Destroy()
			stage:Drop(ball.Group)
			holder:Destroy()
		end
		return ball
	end

	-- Small ones come first, more of them for a rarer ore.
	stage:Look(V3(5, 3, 26), V3(-10, 15, -40))
	stage:Look(V3(3, 3.4, 27), V3(-14, 26, -40), 1.4)
	for index = 1, 2 + stage.Power do
		local side = index % 2 == 0 and 1 or -1
		local start = V3(side * 20 - 50, 75, -70 - index * 8)
		local small = fireball(2.2, start)
		local hit = V3(side * (17 + index * 3), 1.5, -20 - index * 3)
		local launched = os.clock()
		table.insert(stage.Spinners, function()
			local alpha = (os.clock() - launched) * SPEED / 0.9
			if small and alpha < 1 then
				small.Fly(start:Lerp(hit, alpha), alpha * 7)
			end
		end)
		task.delay(0.9 / SPEED, function()
			if not stage.Destroyed then
				small.Destroy()
				small = nil
				stage:Dust(hit, EMBER, 8, 3)
				stage:Sparks(hit, EMBER, 14)
				stage:Throw(hit, 5, rock, { Out = 8, Up = 14 })
				stage:Quake(0.4)
			end
		end)
		stage:Wait(0.2)
	end

	local from, to = V3(-38, 62, -84), V3(0, 1, 0)
	local meteor = fireball(8, from)
	stage.Follow = meteor.Holder
	stage:Sound("Whoosh", 0.9, 0.9)
	stage:Animate(1.6, function(alpha)
		meteor.Fly(from:Lerp(to, alpha), alpha * 7)
		stage:Quake(alpha * 0.9)
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	meteor.Destroy()

	-- Impact: the ground is thrown up into a rim, lava runs into the cracks.
	stage:Look(V3(3, 9, 30), V3(0, 3, 0))
	stage:Sound("Boom", 1, 0.8)
	stage:Flash(rgb(255, 190, 110), 0.8)
	stage:Quake(3 + stage.Power * 0.5)
	stage:Shockwave(rgb(255, 190, 110), 50)
	stage:Throw(V3(0, 1, 0), 34 + stage.Power * 8, rock, { Out = 26, Up = 36, Size = 1.5 })
	stage:Puff(V3(0, 2, 0), FIRE, rgb(255, 150, 60), 60, {
		Speed = NumberRange.new(10, 30), Lifetime = NumberRange.new(0.4, 1), LightEmission = 1, Size = NumberSequence.new(5, 0), Drag = 3,
	})
	stage:Dust(V3(0, 2, 0), rgb(150, 130, 134), 40, 6)
	local rim = stage:Take("Rim", CFrame.new(0, -3, 0), 0.6)
	stage:Glide(rim, CFrame.new(), 0.3, Enum.EasingStyle.Back, nil, 1)
	local lava = stage:Take("Lava", CFrame.new(), 0.1)
	stage:Glide(lava, CFrame.new(), 0.9, Enum.EasingStyle.Quart, nil, 1)
	stage:Glow(V3(0, 1.5, 0), EMBER, 22, 0.45)
	stage:Fill({ Texture = SPARKLE, Color = EMBER, Rate = 46, Size = 0.5, Rise = 3, Light = 1 }, V3(34, 1, 26), V3(0, 1, 0))
	for index = 1, 5 do
		local angle = index * 1.3
		stage:Flame(V3(math.cos(angle) * (10 + index), 1, math.sin(angle) * 9 - 3), 1.2)
	end
	stage:Wait(0.7)
	stage:Gather(V3(0, 1.5, 0))
	stage:Flash(stage.Color, 0.4)
	stage:Sparks(V3(0, 1, 0), EMBER, 40)
	stage:Present(V3(0, 0.5, 0), 1)
end

function Scenes.Geyser(stage)
	local water = Color3.fromRGB(86, 190, 235)
	stage:Look(V3(-9, 8, 24), V3(0, 2, -2))
	stage:Look(V3(-6, 6, 21), V3(0, 1, 0), 1.6)
	local boil = stage:Fill({ Texture = GLOW, Color = WHITE, Rate = 50, Size = 0.6, Rise = 3, Light = 0.4 }, V3(7, 0.5, 7), V3(0, 0.5, 0))
	for index = 1, 3 do
		stage:Shockwave(WHITE, 8 + index * 5, 0.6)
		stage:Puff(V3(0, 0.6, 0), SMOKE, WHITE, 8 * index, {
			Speed = NumberRange.new(2, 6), Lifetime = NumberRange.new(0.5, 1), Size = NumberSequence.new(1, 2),
		})
		stage:Throw(V3(0, 0.6, 0), 4 * index, water, { Bit = "Water", Transparency = 0.15, Out = 5, Up = 9 + index * 4, Size = 0.4 })
		stage:Quake(0.25 * index)
		stage:Sound("Splash", 0.3 + index * 0.1, 1.5 - index * 0.2)
		stage:Wait(0.4)
	end
	stage:Gather(V3(0, 1.5, 0))
	stage:Look(V3(0, 4, 26), V3(0, 9, 0), 0.5)
	stage:Sound("Splash", 1, 0.7)
	stage:Sound("Boom", 0.4, 1.4)
	stage:Quake(1.8)
	stage:Shockwave(WHITE, 30, 0.7)
	-- The spout shoots up out of the pool, winding around itself.
	local jet, crown = stage:Take("Jet", CFrame.new(0, -20, 0)), stage:Take("Crown", CFrame.new(), 0.2)
	for _, part in ipairs(jet.Parts) do
		part.Transparency = 0.12
	end
	local spout = { Height = -20, Turn = 0, Crown = 0.2 }
	table.insert(stage.Spinners, function(dt)
		if #jet.Parts > 0 then
			spout.Turn -= dt * 9
			stage:Move(jet, CFrame.new(0, spout.Height, 0) * CFrame.Angles(0, spout.Turn, 0))
			stage:Move(crown, CFrame.new(0, 0.3 - (1 - math.min(spout.Crown, 1)) * 2, 0) * CFrame.Angles(0, spout.Turn * 0.1, 0), spout.Crown)
		end
	end)
	task.spawn(function()
		stage:Animate(0.4, function(alpha)
			spout.Height = -20 + 20.4 * alpha
			spout.Crown = 0.2 + 0.95 * alpha
		end, Enum.EasingStyle.Back)
	end)
	-- Foam shoots up inside, spray falls all around.
	local nozzle = stage:Point(V3(0, 0.6, 0))
	local foam = stage:Emitter(nozzle, SMOKE, WHITE, {
		Rate = 60 * stage.Rate, Speed = NumberRange.new(38, 56), SpreadAngle = Vector2.new(9, 9), Lifetime = NumberRange.new(0.6, 1), Size = NumberSequence.new(1.6, 4), Acceleration = V3(0, -46, 0), LightEmission = 0.3,
	})
	local spray = stage:Emitter(nozzle, GLOW, water:Lerp(WHITE, 0.6), {
		Rate = 170 * stage.Rate, Speed = NumberRange.new(28, 46), SpreadAngle = Vector2.new(22, 22), Lifetime = NumberRange.new(1, 1.7), Size = NumberSequence.new(0.7, 0.3), Acceleration = V3(0, -52, 0),
	})
	stage:Throw(V3(0, 2, 0), 30 + stage.Power * 8, water, { Bit = "Water", Transparency = 0.15, Out = 12, Up = 40, Size = 0.6 })
	stage.Model.Parent = stage.Folder
	stage:Animate(0.7, function(alpha)
		stage.Model:PivotTo(CFrame.new(ORIGIN + V3(0, -4 + alpha * 24, 0)) * CFrame.Angles(alpha * 9, alpha * 5, 0))
	end, Enum.EasingStyle.Quart)
	spray.Enabled, foam.Enabled, boil.Enabled = false, false, false
	task.spawn(function()
		stage:Animate(0.55, function(alpha)
			spout.Height = 0.4 - 24 * alpha
			spout.Crown = math.max(0.05, 1.15 - 2.2 * alpha)
		end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		stage:Drop(jet)
		stage:Drop(crown)
	end)
	stage:Throw(V3(0, 14, 0), 24, water, { Bit = "Water", Transparency = 0.15, Out = 9, Up = 6, Size = 0.5 })
	-- A fine rain comes down after it.
	stage:Fill({ Texture = GLOW, Color = water:Lerp(WHITE, 0.7), Rate = 60, Size = 0.25, Rise = -9, Light = 0.5 }, V3(26, 2, 20), V3(0, 18, 0))
	stage:Present(V3(0, 20, 0), 1.1, Enum.EasingStyle.Bounce)
	stage:Shockwave(WHITE, 20, 0.7)
	stage:Sound("Splash", 0.5, 1.2)
end

function Scenes.Geode(stage)
	local rock = Color3.fromRGB(104, 98, 120)
	stage:Look(V3(8, 5, 23), V3(0, 18, 0))
	-- Light falls through the hole in the roof.
	local shaft = stage:Point(V3(0, 31, 0))
	stage:Emitter(shaft, GLOW, rgb(214, 220, 255), {
		Rate = 40 * stage.Rate, Speed = NumberRange.new(9, 13), EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(9, 9), Lifetime = NumberRange.new(2.2, 2.8), Size = NumberSequence.new(0.35), LightEmission = 1,
	}):Emit(40)
	local rest = V3(0, 4.2, 0)
	local halves = { stage:Take("HalfL", CFrame.new(0, 46, 0)), stage:Take("HalfR", CFrame.new(0, 46, 0)) }
	local function pose(frame)
		for _, half in ipairs(halves) do
			stage:Move(half, frame)
		end
	end
	stage:Look(V3(6, 6, 24), V3(0, 4, 0), 0.7)
	stage:Animate(0.6, function(alpha)
		pose(CFrame.new(rest + V3(0, 42 * (1 - alpha), 0)) * CFrame.Angles((1 - alpha) * -5, 0, 0))
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	stage:Sound("Boom", 0.7, 1)
	stage:Quake(2.2)
	stage:Shockwave(WHITE, 30)
	stage:Dust(V3(0, 1, 0), rock, 34, 4)
	stage:Throw(V3(0, 0.5, 0), 16, rock, { Out = 18, Up = 14 })
	stage:Throw(V3(0, 26, 0), 12, rock, { Out = 14, Up = 2 }) -- from the roof
	stage:Wait(0.5)

	-- Each shake opens the seam and lets more light out.
	local light = stage:Glow(rest, stage.Theme.Accent, 9, 0.7)
	for shake = 1, 3 do
		stage:Sound("Thud", 1, 0.7 + shake * 0.15)
		stage:Quake(0.6 + shake * 0.3)
		stage:Sparks(rest, stage.Theme.Accent, 12 + shake * 10)
		stage:Dust(V3(0, 1, 2), rock, 6, 2)
		light.Size = NumberSequence.new(9 + shake * 4)
		stage:Animate(0.4, function(alpha)
			local sway = CFrame.Angles(math.sin(alpha * 22) * 0.05 * shake, 0, math.cos(alpha * 19) * 0.05 * shake)
			for index, half in ipairs(halves) do
				stage:Move(half, CFrame.new(rest) * sway * CFrame.new((index * 2 - 3) * 0.12 * shake, 0, 0))
			end
		end, Enum.EasingStyle.Linear)
		stage:Wait(0.12)
	end
	stage:Gather(rest)
	light.Enabled = false
	stage:Sound("Boom", 0.9, 1.1)
	stage:Flash(stage.Color, 0.7)
	stage:Quake(2.6)
	stage:Shockwave(stage.Color, 38)
	-- It falls open and shows the crystals inside.
	for index, half in ipairs(halves) do
		local side = index * 2 - 3
		stage:Glide(half, CFrame.new(side * 7.6, 3.6, -2.6) * CFrame.Angles(0, side * math.rad(62), side * -0.12), 0.7, Enum.EasingStyle.Back)
	end
	stage:Throw(rest, 26 + stage.Power * 6, rock, { Out = 24, Up = 22, Size = 1.1 })
	stage:Throw(rest, 22, stage.Theme.Accent, { Out = 20, Up = 26, Size = 0.5, Material = Enum.Material.Glass })
	stage:Dust(rest, rock, 18, 4)
	stage:Present(rest, 0.7)
end

function Scenes.Crystal(stage)
	stage:Look(V3(12, 10, 28), V3(0, 3, 0))
	stage:Look(V3(7, 7, 26), V3(0, 3, 0), 1.6)
	-- A crystal that shoots up. Returns its group.
	local function spike(position, lean, width, height)
		local base = CFrame.new(position) * lean * CFrame.Angles(0, math.random() * 6, 0)
		local group = stage:Take("Spike" .. math.random(1, 3))
		for index, part in ipairs(group.Parts) do
			part.Color = part.Color:Lerp(WHITE, math.random() * 0.3)
			local full, rest = group.Sizes[index], group.Rests[index]
			local wide, tall = width / 2.4, height / 10
			local size = V3(full.X * wide, full.Y * tall, full.Z * wide)
			local center = V3(rest.Position.X * wide, rest.Position.Y * tall, rest.Position.Z * wide)
			part.Size = V3(size.X, 0.1, size.Z)
			part.CFrame = base + ORIGIN
			stage:Tween(part, 0.28, { Size = size, CFrame = base * CFrame.new(center) + ORIGIN }, Enum.EasingStyle.Back)
		end
		return group.Parts
	end
	local front = {}
	-- Rings of crystal close in on the middle.
	for ring = 4, 1, -1 do
		local radius = ring * 3.6
		for index = 1, 5 + ring * 2 do
			local angle = index * 2 * math.pi / (5 + ring * 2) + ring
			local position = V3(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			local height = 3.4 + (4 - ring) * 1.4 + math.random() * 2
			if position.Z > 5 then
				height *= 0.5
			end
			local parts = spike(position, CFrame.Angles(math.sin(angle) * 0.35, 0, -math.cos(angle) * 0.35), 1.5 + math.random() * 1.1, height)
			if ring <= 2 or position.Z > 0 or math.abs(position.X) < 6 then
				for _, part in ipairs(parts) do
					table.insert(front, part)
				end
			end
			if index % 3 == 0 then
				stage:Sparks(position + V3(0, 1, 0), stage.Theme.Accent, 6)
			end
		end
		stage:Quake(0.9)
		stage:Sound("Thud", 0.8, 1.7 - ring * 0.15)
		stage:Wait(0.28)
	end
	stage:Look(V3(0, 6, 24), V3(0, 4, 0), 0.8)
	local cocoon = spike(V3(), CFrame.new(), 7, 13)
	for index = 1, 5 do
		local angle = index * 2 * math.pi / 5
		for _, part in ipairs(spike(V3(math.cos(angle) * 2, 0, math.sin(angle) * 2), CFrame.Angles(math.sin(angle) * 0.25, 0, -math.cos(angle) * 0.25), 4, 9)) do
			table.insert(cocoon, part)
		end
	end
	stage:Sound("Whoosh", 0.5, 1.3)
	stage:Wait(0.45)
	stage:Glow(V3(0, 5, 0), stage.Theme.Accent, 18, 0.5)
	for _, part in ipairs(cocoon) do
		part.Material = Enum.Material.Neon
		stage:Tween(part, 0.5, { Color = stage.Color:Lerp(WHITE, 0.6) })
	end
	stage:Animate(0.4, function(alpha) stage:Quake(alpha * 1.2) end)
	stage:Gather(V3(0, 5, 0))
	for _, part in ipairs(cocoon) do
		part:Destroy()
	end
	-- Everything in front of and right behind the stone shatters with it.
	for _, part in ipairs(front) do
		stage:Tween(part, 0.3, { Transparency = 1, Size = part.Size * 0.6 })
	end
	stage:Sound("Boom", 0.6, 1.7)
	stage:Flash(stage.Color, 0.6)
	stage:Quake(2)
	stage:Shockwave(stage.Color, 34)
	stage:Throw(V3(0, 5, 0), 44 + stage.Power * 10, stage.Theme.Accent, { Material = Enum.Material.Glass, Transparency = 0.1, Out = 22, Up = 18, Size = 0.8 })
	-- Glittering splinters stay in the air.
	stage:Fill({ Texture = SPARKLE, Rate = 16, Size = 0.6, Rise = -0.6, Light = 1 }, V3(30, 10, 14), V3(0, 9, -9))
	stage:Present(V3(0, 5, 0), 0.6)
end

function Scenes.Storm(stage)
	local ground = Color3.fromRGB(92, 98, 122)
	stage:Look(V3(-8, 5, 33), V3(0, 13, 0))
	stage:Look(V3(-4, 5, 32), V3(0, 11, 0), 2.4)
	local rain = stage:Part(V3(60, 1, 44), CFrame.new(3, 27, 0), WHITE, Enum.Material.SmoothPlastic, 1)
	stage:Emitter(rain, SPARKLE, rgb(170, 196, 255), {
		Rate = 340 * stage.Rate, Speed = NumberRange.new(60, 70), Lifetime = NumberRange.new(0.45), EmissionDirection = Enum.NormalId.Bottom, Acceleration = V3(-26, 0, 0),
		SpreadAngle = Vector2.new(2, 2), Size = NumberSequence.new(0.25), Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(-2),
	})
	stage:Fill({ Texture = RING, Color = rgb(170, 196, 255), Rate = 40, Size = 0.7, Rise = 0, Light = 0.5 }, V3(36, 0.2, 24), V3(0, 0.5, 2)).Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	local boltColor = stage.Theme.Accent:Lerp(rgb(170, 205, 255), 0.6)
	-- A jagged line of light with side branches. Fades by itself.
	local function arc(from, target, width, steps, wild)
		local previous, pieces = from, {}
		local holder = stage:Point(V3())
		local function joint(position)
			local point = Instance.new("Attachment")
			point.Parent = holder
			point.WorldPosition = ORIGIN + position
			return point
		end
		-- A thin white core inside a soft glow.
		local function line(a, b, thick)
			local first, last = joint(a), joint(b)
			for layer = 1, 2 do
				local beam = Instance.new("Beam")
				beam.Attachment0, beam.Attachment1 = first, last
				beam.Width0 = thick * (layer == 1 and 1 or 3.4)
				beam.Width1 = beam.Width0
				beam.Color = ColorSequence.new(layer == 1 and WHITE or boltColor)
				beam.Transparency = NumberSequence.new(layer == 1 and 0 or 0.84)
				beam.LightEmission, beam.LightInfluence, beam.FaceCamera, beam.Segments = 1, 0, true, 1
				beam.Parent = holder
				table.insert(pieces, beam)
			end
		end
		for step = 1, steps do
			local point = from:Lerp(target, step / steps)
			if step < steps then
				point += V3(math.random() - 0.5, (math.random() - 0.5) * 0.4, math.random() - 0.5) * wild
				if step % 3 == 0 then
					line(point, point + V3(math.random(-4, 4), -3 * width - 1, math.random(-3, 2)), width * 0.4)
				end
			end
			line(previous, point, width)
			previous = point
		end
		for _, piece in ipairs(pieces) do
			stage:Tween(piece, 0.35, { Width0 = 0, Width1 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end
	local function bolt(target, width)
		arc(target + V3(math.random(-8, 8), 34 - target.Y, math.random(-6, 2)), target, width, 9, 5)
		stage:Flash(boltColor, 0.2 + width * 0.25)
		stage:Quake(width * 1.6)
		stage:Sound("Boom", 0.35 + width * 0.3, 1.7 - width * 0.5)
		stage:Sparks(target + V3(0, 0.5, 0), boltColor, 26)
		if target.Y < 2 then
			stage:Throw(target, 7, ground, { Out = 9, Up = 17 })
			stage:Dust(target, ground, 6, 2.5)
		end
	end
	stage:Wait(0.4)
	-- The two lightning catchers fill up, one strike after another.
	for index = 1, 3 + stage.Power do
		local side = index % 2 == 0 and 1 or -1
		bolt(V3(side * 15, 25.5, -11), 0.45)
		for spark = 1, 2 do
			arc(V3(side * 15, 20.8, -11), V3(side * (15 + math.random(-4, 4)), 12, -11 + math.random(-3, 5)), 0.14, 5, 2)
		end
		stage:Wait(0.4 - index * 0.03)
	end
	-- They discharge into each other, then into the ground between them.
	for _ = 1, 3 do
		arc(V3(-15, 20.8, -11), V3(15, 20.8, -11), 0.4, 12, 4)
		stage:Sound("Boom", 0.3, 2)
		stage:Quake(0.6)
		stage:Wait(0.16)
	end
	stage:Look(V3(0, 5, 25), V3(0, 4, 0), 0.4)
	stage:Gather(V3(0, 3, 0))
	arc(V3(-15, 20.8, -11), V3(-0.5, 0.5, 0), 0.7, 9, 4)
	arc(V3(15, 20.8, -11), V3(0.5, 0.5, 0), 0.7, 9, 4)
	bolt(V3(), 1.3)
	stage:Shockwave(boltColor, 40)
	stage:Throw(V3(), 26, ground, { Out = 18, Up = 28, Size = 1.2 })
	for index = 1, 6 do
		crack(stage, index * math.pi / 3, 6, 0.28, deep(boltColor))
	end
	stage:Glow(V3(0, 1, 0), boltColor, 16, 0.4)
	stage:Present(V3(0, 0, 0), 0.7)
	-- The catchers keep crackling behind the ore.
	local nextArc = 0
	table.insert(stage.Spinners, function()
		if os.clock() > nextArc and not stage.Destroyed then
			nextArc = os.clock() + 0.35 + math.random() * 0.7
			local side = math.random(0, 1) * 2 - 1
			arc(V3(side * 15, 20.8, -11), V3(side * (15 + math.random(-5, 3)), 11, -8), 0.14, 5, 2)
		end
	end)
end

function Scenes.Forge(stage)
	stage:Look(V3(11, 9, 28), V3(-2, 8, -4))
	stage:Look(V3(6, 7, 27), V3(0, 6, 0), 1.6)
	local gears = {
		{ Group = stage:Take("GearA"), Center = V3(-13, 6, -9), Speed = 0.8 },
		{ Group = stage:Take("GearB"), Center = V3(13, 6, -9), Speed = -0.8 },
		{ Group = stage:Take("GearC"), Center = V3(-1, 12, -14), Speed = -0.6 },
	}
	table.insert(stage.Spinners, function(dt)
		for _, item in ipairs(gears) do
			item.Angle = (item.Angle or 0) + item.Speed * dt
			stage:Move(item.Group, CFrame.new(item.Center) * CFrame.Angles(0, 0, item.Angle))
		end
	end)
	stage:Take("Anvil")
	-- Molten metal drips from the ladle, steam leaves the pipes.
	stage:Emitter(stage:Point(V3(-15, 12, -4)), GLOW, ColorSequence.new(rgb(255, 210, 110), EMBER), {
		Rate = 30 * stage.Rate, Speed = NumberRange.new(0, 1), SpreadAngle = Vector2.new(8, 8), Lifetime = NumberRange.new(0.8, 1), LightEmission = 1, Size = NumberSequence.new(0.9, 0.4), Acceleration = V3(0, -24, 0),
	})
	for side = -1, 1, 2 do
		stage:Emitter(stage:Point(V3(side * 12, 8.6, -22.6)), SMOKE, rgb(235, 225, 218), {
			Rate = 14 * stage.Rate, Speed = NumberRange.new(4, 7), SpreadAngle = Vector2.new(10, 10), Lifetime = NumberRange.new(1, 1.8), LightEmission = 0.1, Size = NumberSequence.new(0.8, 4), Transparency = NumberSequence.new(0.55, 1),
		})
		stage:Emitter(stage:Point(V3(side * 25, 3.5, -11.5)), FIRE, ColorSequence.new(rgb(255, 214, 120), rgb(255, 84, 24)), {
			Rate = 30 * stage.Rate, Speed = NumberRange.new(1, 3), Lifetime = NumberRange.new(0.5, 0.9), LightEmission = 1, Size = NumberSequence.new(3.4, 0), Acceleration = V3(0, 4, 0),
		})
	end
	local ingot = stage:Take("Ingot", CFrame.new(0, 2, 0))
	local heat = stage:Glow(V3(0, 3, 0), EMBER, 9, 0.5)
	local head = stage:Take("Head", CFrame.new(0, 24, 0))
	local function press(y)
		stage:Move(head, CFrame.new(0, y, 0))
	end
	stage:Sound("Whoosh", 0.4, 0.8)
	stage:Animate(0.6, function(alpha) press(24 - 8 * alpha) end)
	local slams = 3 + math.min(stage.Power - 1, 2)
	for slam = 1, slams do
		for index, item in ipairs(gears) do
			item.Speed = (index == 1 and 1 or -1) * (0.8 + slam * 0.9)
		end
		stage:Animate(0.34, function(alpha) press((slam == 1 and 16 or 6 + 10 * alpha)) end)
		stage:Animate(0.11, function(alpha) press(16 - 12.4 * alpha) end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		stage:Sound("Boom", 0.5, 1.6)
		stage:Sound("Thud", 1, 0.6)
		stage:Quake(1.1 + slam * 0.3)
		stage:Flash(rgb(255, 170, 80), 0.14)
		stage:Shockwave(EMBER, 16 + slam * 3, 3)
		stage:Sparks(V3(0, 3.4, 2), rgb(255, 190, 90), 46)
		stage:Throw(V3(0, 3.4, 0), 12, rgb(255, 160, 60), { Material = Enum.Material.Neon, Bit = "Water", Size = 0.3, Out = 18, Up = 18, Life = 1.2 })
		stage:Dust(V3(0, 24, -6), rgb(120, 96, 84), 5, 2)
		for _, part in ipairs(ingot.Parts) do
			if part.Material == Enum.Material.Neon then
				part.Color = part.Color:Lerp(deep(stage.Theme.Color), 0.4)
			end
		end
		stage:Animate(0.12, function(alpha) press(3.6 + 2.4 * alpha) end)
	end
	stage:Glide(head, CFrame.new(0, 24, 0), 0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	stage:Gather(V3(0, 3.4, 0))
	heat.Enabled = false
	stage:Flash(stage.Color, 0.6)
	stage:Shockwave(stage.Color, 34, 2.4)
	stage:Sparks(V3(0, 3, 0), LAMP, 60)
	stage:Drop(ingot)
	stage:Sound("Whoosh", 0.4, 1.6)
	stage:Puff(V3(0, 3, 0), SMOKE, WHITE, 26, { Speed = NumberRange.new(6, 14), Lifetime = NumberRange.new(0.8, 1.5), Size = NumberSequence.new(2, 5), Drag = 2 })
	for index, item in ipairs(gears) do
		item.Speed = index == 1 and 0.9 or -0.9
	end
	stage:Present(V3(0, 3, 0), 0.8)
end

function Scenes.Runes(stage)
	stage:Look(V3(0, 20, 22), V3(0, 0, 0))
	stage:Look(V3(0, 10, 26), V3(0, 3, 0), 2.4)
	local circle = {}
	-- The circle draws itself, ring by ring.
	for ring = 1, 3 do
		local radius, segments = ring * 3.4, 12 + ring * 6
		local length = 2 * math.pi * radius / segments
		stage:Sound("Whoosh", 0.25, 1.2 + ring * 0.25)
		for segment = 1, segments do
			local base = CFrame.Angles(0, segment * 2 * math.pi / segments, 0) * CFrame.new(0, 0.98, radius)
			table.insert(circle, stage:Part(V3(length, 0.12, 0.2), base, stage.Color, Enum.Material.Neon))
			if segment % 3 == 0 and ring < 3 then
				table.insert(circle, stage:Part(V3(0.14, 0.12, 3.2), base * CFrame.new(0, 0, 1.7) * CFrame.Angles(0, (segment % 2 - 0.5) * 0.9, 0), stage.Color:Lerp(WHITE, 0.4), Enum.Material.Neon))
			end
			if segment % 3 == 0 then
				stage:Sparks((base * CFrame.new(0, 0.3, 0)).Position, stage.Color, 3)
				stage:Wait(0.02)
			end
		end
	end
	stage:Fill({ Texture = GLOW, Color = stage.Color, Rate = 44, Size = 0.5, Rise = 2.4, Light = 1 }, V3(20, 0.4, 20), V3(0, 1, 0))
	-- Glyph stones rise, orbit faster and faster, then collide.
	local glyphs, orbit = {}, { Radius = 11, Height = -2, Speed = 0.6, Angle = 0 }
	for index = 1, 8 do
		glyphs[index] = stage:Take("Glyph")
	end
	table.insert(stage.Spinners, function(dt)
		orbit.Angle += orbit.Speed * dt
		for index, group in ipairs(glyphs) do
			local angle = orbit.Angle + index * math.pi / 4
			stage:Move(group, CFrame.Angles(0, angle, 0) * CFrame.new(0, orbit.Height + math.sin(angle * 2) * 0.5, orbit.Radius) * CFrame.Angles(0, 0, math.sin(angle * 3) * 0.12))
		end
	end)
	stage:Animate(0.8, function(alpha)
		orbit.Height = -2 + 7 * alpha
		orbit.Speed = 0.6 + alpha * 3
	end)
	stage:Sound("Whoosh", 0.7, 1)
	stage:Look(V3(0, 6, 24), V3(0, 4, 0), 1.1)
	stage:Animate(1.1, function(alpha)
		orbit.Radius = 11 - 9 * alpha
		orbit.Speed = 3.6 + alpha * 16
		stage:Quake(alpha)
	end, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	stage:Gather(V3(0, 5, 0))
	for _, group in ipairs(glyphs) do
		stage:Drop(group)
	end
	table.clear(glyphs)
	stage:Sound("Boom", 0.7, 1.3)
	stage:Flash(stage.Color, 0.8)
	stage:Quake(2.2)
	stage:Shockwave(stage.Color, 40, 1.2)
	stage:Shockwave(WHITE, 24, 4)
	for _, part in ipairs(circle) do
		stage:Tween(part, 1, { Transparency = 0.55 })
	end
	stage:Throw(V3(0, 5, 0), 20, rgb(122, 114, 144), { Material = Enum.Material.Slate, Size = 0.8, Out = 20, Up = 14 })
	stage:Throw(V3(0, 5, 0), 26, stage.Color, { Material = Enum.Material.Neon, Size = 0.35, Out = 20, Up = 14, Gravity = 0.3 })
	stage:Present(V3(0, 5, 0), 0.6)
	-- The stones that did not break circle slowly above.
	orbit.Radius, orbit.Height, orbit.Speed = 9, 11, 0.35
	for index = 1, 8 do
		glyphs[index] = stage:Take("Glyph", CFrame.new(0, -20, 0), 0.8)
	end
end

function Scenes.Void(stage)
	stage:Look(V3(-6, 6, 33), V3(0, 8, 0))
	stage:Look(V3(0, 7, 30), V3(0, 7, 0), 2.2)
	local center = V3(0, 8, 0)
	-- A black hole with matter spiralling into it.
	local spin = { Angle = 0, Scale = 0.02 }
	local hole = stage:Take("Hole", CFrame.new(center), 0.02)
	local inner, outer = stage:Take("DiscIn", CFrame.new(center), 0.02), stage:Take("DiscOut", CFrame.new(center), 0.02)
	local tilt = CFrame.new(center) * CFrame.Angles(math.rad(20), 0, math.rad(12))
	table.insert(stage.Spinners, function(dt)
		spin.Angle += dt
		stage:Move(hole, CFrame.new(center), spin.Scale)
		stage:Move(inner, tilt * CFrame.Angles(0, spin.Angle * 3.4, 0), spin.Scale)
		stage:Move(outer, tilt * CFrame.Angles(0, spin.Angle * 1.9, 0), spin.Scale)
	end)
	local halo = stage:Glow(center, stage.Theme.Accent, 22, 0.55, 5)
	local swirl = stage:Emitter(stage:Point(center), VORTEX, stage.Theme.Accent, {
		Rate = 7, Speed = NumberRange.new(0), Lifetime = NumberRange.new(0.9, 1.3), LockedToPart = true, LightEmission = 1, RotSpeed = NumberRange.new(-240, -160),
		Size = NumberSequence.new(17, 5), ZOffset = -4, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.6), NumberSequenceKeypoint.new(1, 1) }),
	})
	local pull = stage:Part(Vector3.one * 34, CFrame.new(center), WHITE, Enum.Material.SmoothPlastic, 1)
	local dust = stage:Emitter(pull, SPARKLE, stage.Theme.Accent:Lerp(WHITE, 0.3), {
		Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		Rate = 90 * stage.Rate, Speed = NumberRange.new(15, 18), SpreadAngle = Vector2.new(14, 14), Lifetime = NumberRange.new(0.8, 0.95), LightEmission = 1, Size = NumberSequence.new(0.2, 0.8),
	})
	stage:Sound("Whoosh", 0.8, 0.5)
	stage:Tween(stage.Grade, 1.4, { Saturation = -0.35, Contrast = 0.2 })
	stage:Animate(1.4, function(alpha)
		spin.Scale = 0.02 + alpha
		stage:Quake(alpha * 0.4)
	end, Enum.EasingStyle.Back)
	-- The ground is torn up and pulled in.
	stage:Tween(stage.Camera, 2, { FieldOfView = 62 })
	for wave = 1, 3 + math.min(stage.Power, 3) do
		if stage.Skipped then
			break
		end
		for index = 1, 9 do
			local angle = wave + index * 0.7
			local from = V3(math.cos(angle) * 20, 0, math.sin(angle) * 14 - 3)
			local shape, chunk = stage:Bit("Stone"), nil
			if shape then
				chunk = shape:Clone()
				chunk.Size = shape.Size * (1 + math.random() * 2.2)
				chunk.CFrame = CFrame.new(ORIGIN + from) * CFrame.Angles(index, wave, 0)
				chunk.Color = rgb(96, 78, 130)
				chunk.Parent = stage.Folder
			else
				chunk = stage:Part(Vector3.one, CFrame.new(from), rgb(96, 78, 130))
			end
			stage:Tween(chunk, 0.75 + math.random() * 0.3, {
				CFrame = CFrame.new(ORIGIN + center) * CFrame.Angles(5, 4, 3), Size = Vector3.one * 0.05,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
			if index % 3 == 0 then
				stage:Dust(from, rgb(110, 90, 150), 3, 2)
			end
		end
		stage:Quake(0.6 + wave * 0.15)
		stage:Wait(0.3)
	end
	-- Implosion, a moment of nothing, then everything comes back out.
	halo.Enabled, swirl.Enabled, dust.Enabled = false, false, false
	halo:Clear()
	swirl:Clear()
	stage:Animate(0.3, function(alpha) spin.Scale = 1.02 - alpha end, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
	stage:Drop(hole)
	stage:Drop(inner)
	stage:Drop(outer)
	stage:Wait(0.2)
	stage:Gather(center, true)
	stage:Tween(stage.Grade, 0.3, { Saturation = 0, Contrast = 0 })
	stage:Sound("Boom", 1, 0.6)
	stage:Flash(stage.Color, 0.8)
	stage:Quake(3.2)
	stage:Shockwave(stage.Color, 50, 8)
	stage:Shockwave(WHITE, 34, 0.9)
	stage:Throw(center, 24, rgb(96, 78, 130), { Material = Enum.Material.Slate, Size = 1.1, Out = 28, Up = 12, Gravity = 0.35 })
	stage:Throw(center, 34, stage.Theme.Accent, { Material = Enum.Material.Neon, Size = 0.35, Out = 28, Up = 12, Gravity = 0.2 })
	-- A thin ring of what is left keeps turning around the ore.
	local rest = stage:Take("DiscOut", CFrame.new(STONE_REST), 0.02)
	stage:Glide(rest, CFrame.new(STONE_REST), 0.9, Enum.EasingStyle.Back, nil, 0.75)
	table.insert(stage.Spinners, function()
		stage:Move(rest, CFrame.new(STONE_REST) * CFrame.Angles(math.rad(14), 0, math.rad(9)) * CFrame.Angles(0, os.clock() * 0.6, 0))
	end)
	stage:Present(center, 0.9)
end

function Scenes.Divine(stage)
	stage:Look(V3(0, 3, 26), V3(0, 14, 0))
	stage:Look(V3(0, 3, 26), V3(0, 22, 0), 0.9)
	stage:Sound("Whoosh", 0.4, 0.6)
	local beams = {}
	-- Shafts of light with soft edges: many wide, faint layers.
	local shaft = stage:Point(V3())
	local low, high = Instance.new("Attachment"), Instance.new("Attachment")
	low.Parent, high.Parent = shaft, shaft
	high.Position = V3(0, 70, 0)
	for index = 1, 9 do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = low, high
		beam.Width0, beam.Width1 = 0, 0
		beam.Color = ColorSequence.new(GOLD:Lerp(WHITE, 0.75 - index * 0.06))
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.06, 0.87), NumberSequenceKeypoint.new(0.6, 0.91), NumberSequenceKeypoint.new(1, 1) })
		beam.LightEmission, beam.LightInfluence, beam.FaceCamera, beam.Segments = 1, 0, true, 24 -- transparency is only read at the segments
		beam.Parent = shaft
		stage:Tween(beam, 0.6 + index * 0.05, { Width0 = index * 1.25, Width1 = index * 0.7 }, Enum.EasingStyle.Quart)
		beams[index] = beam
	end
	local pool = stage:Glow(V3(0, 1, 0), GOLD, 20, 0.4)
	local motes = stage:Part(V3(26, 1, 20), CFrame.new(0, 26, 0), WHITE, Enum.Material.SmoothPlastic, 1)
	stage:Emitter(motes, SPARKLE, GOLD:Lerp(WHITE, 0.4), {
		Rate = 70 * stage.Rate, Speed = NumberRange.new(5, 9), Lifetime = NumberRange.new(2, 3.5), EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(25, 25), Size = NumberSequence.new(0.7, 0), LightEmission = 1,
	})
	stage:Wait(0.9)

	-- Halos ride down with the stone.
	local halos, state = {}, { Height = 46, Angle = 0, Upright = 0 }
	for ring = 1, 1 + math.min(stage.Power, 2) do
		halos[ring] = stage:Take("Halo", CFrame.new(0, 46, 0), 0.8 + ring * 0.24)
	end
	table.insert(stage.Spinners, function(dt)
		state.Angle += dt * 1.1
		for ring, halo in ipairs(halos) do
			local way = ring % 2 == 0 and -1 or 1
			local around = CFrame.new(0, state.Height, 0) * CFrame.Angles(0, state.Angle * way * 0.6, 0)
				* CFrame.Angles(math.rad(ring * 14 - 20), 0, math.rad(ring * 11 - 18)) * CFrame.Angles(0, state.Angle * way, 0)
			if state.Upright > 0 then
				-- Around the ore they would hide it, so they end up behind it.
				local behind = CFrame.new(0, state.Height, -2.6 - ring * 0.9) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, state.Angle * way * 0.5, 0)
				around = around:Lerp(behind, state.Upright)
			end
			stage:Move(halo, around, 0.8 + ring * 0.24)
		end
	end)
	stage.Model.Parent = stage.Folder
	stage:Look(V3(0, 5.4, 24), V3(0, 4, 0), 2.6)
	stage:Sound("Shimmer", 0.4, 0.8)
	stage:Animate(2.6, function(alpha)
		state.Height = 46 + (STONE_REST.Y - 46) * alpha
		stage.Model:PivotTo(CFrame.new(ORIGIN + V3(0, state.Height, 0)) * CFrame.Angles(0, (1 - alpha) * 8, 0))
	end, Enum.EasingStyle.Sine)
	state.Height = STONE_REST.Y
	stage:Gather(STONE_REST)
	stage:Flash(GOLD, 0.6)
	stage:Sound("Boom", 0.5, 0.7)
	stage:Quake(1.4)
	stage:Shockwave(GOLD, 46)
	stage:Shockwave(WHITE, 26, 4)
	stage:Sparks(STONE_REST, GOLD, 60)
	for _, beam in ipairs(beams) do
		stage:Tween(beam, 0.8, { Width0 = 0, Width1 = 0 })
	end
	pool.Enabled = false
	stage:Animate(0.55, function(alpha) state.Upright = alpha end, Enum.EasingStyle.Back)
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
		-- The places load one after another once the game itself is running.
		task.wait(12)
		local sets = ReplicatedStorage:WaitForChild("StageSets", 60)
		for _, set in ipairs(sets and sets:GetChildren() or {}) do
			ContentProvider:PreloadAsync(set:GetChildren())
			task.wait(0.5)
		end
	end)
end

-- Starts a scene. Returns a handle with Skip(), Destroy(), and Finished, or
-- nil when the stone has no model.
function Cinematics.Play(result, power)
	if not StoneIcon.HasModel(result) then
		return nil
	end
	local scene = SCENE_BY_STONE[result.Id] or "Dig"
	local stage = Stage.new(result, power, scene)
	local handle = { Finished = false }
	function handle.Skip()
		stage.Skipped = true
	end
	function handle.Destroy()
		stage:Destroy()
	end
	task.spawn(function()
		local ok, message = pcall(function()
			stage:Open()
			Scenes[scene](stage)
		end)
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
