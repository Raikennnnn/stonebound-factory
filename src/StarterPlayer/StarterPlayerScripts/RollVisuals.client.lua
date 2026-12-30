-- The lever, the stones flashing past while a roll runs, and the stones
-- floating over the platforms afterwards, for every lot.
--
-- The server (LeverPlatformSystem) only says what happened:
--   lot "RollStartedAt", "RollSeconds", "RollPlatformsActive"
--   lot.FloatingRollResults: one "FloatingStone_<number>" per result, with
--   "Center", "Rarity", "StoneId" and, once somebody paid for it, "Bought"
-- Moving things here keeps them smooth at any frame rate and any ping.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local OreEffects = require(ReplicatedStorage.Shared.OreEffects)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local StoneThemes = require(ReplicatedStorage.Shared.StoneThemes)

local SHUFFLE_STONES = {
	"Cobble Stone", "Ember Geode", "River Pebble", "Sunstone", "Copper Nodule",
	"Blue Quartz", "Ironstone", "Eclipse Fragment", "Slate Shard", "Coal Chunk",
}
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local RING = "rbxasset://textures/particles/explosion01_shockwave_main.dds"

local STONE_HEIGHT = 3.1 -- above the pedestal; LeverPlatformSystem uses the same
local PULL_ANGLE = math.rad(-58)
local PULL_SECONDS = 0.3
local HOLD_SECONDS = 0.14
local DROP_HEIGHT = 3.2
local DROP_SECONDS = 0.26
local BUY_SECONDS = 0.5
local EFFECT_DISTANCE = 130 -- further away the ores float without their element

local folder = Instance.new("Folder")
folder.Name = "RollVisuals"
folder.Parent = workspace

local lots = {}

---------------------------------------------------------------------------
-- Effects
---------------------------------------------------------------------------

local function burst(position, props, count)
	local holder = Instance.new("Attachment")
	holder.Parent = workspace.Terrain
	holder.WorldPosition = position
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	for key, value in pairs(props) do
		emitter[key] = value
	end
	emitter.Parent = holder
	emitter:Emit(count)
	task.delay(2.5, function()
		holder:Destroy()
	end)
end

-- Dust pushed outward along the floor.
local function dustRing(position, count, speed)
	burst(position, {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(150, 146, 140)),
		Size = NumberSequence.new(0.7, 2.2),
		Transparency = NumberSequence.new(0.5, 1),
		Lifetime = NumberRange.new(0.4, 0.8),
		Speed = NumberRange.new(speed * 0.7, speed),
		Shape = Enum.ParticleEmitterShape.Cylinder,
		SpreadAngle = Vector2.new(90, 90),
		Acceleration = Vector3.new(0, 2, 0),
		Drag = 5,
	}, count)
end

local function sparks(position, color, count, speed)
	burst(position, {
		Texture = SPARKLE,
		Color = ColorSequence.new(color),
		LightEmission = 1,
		Size = NumberSequence.new(0.45, 0),
		Lifetime = NumberRange.new(0.35, 0.8),
		Speed = NumberRange.new(speed * 0.4, speed),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -16, 0),
		Drag = 2,
	}, count)
end

-- A soft ring of light that races over the platform.
local function lightRing(position, color, size)
	burst(position, {
		Texture = RING,
		Color = ColorSequence.new(color),
		LightEmission = 1,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		Size = NumberSequence.new(1, size),
		Transparency = NumberSequence.new(0.15, 1),
		Lifetime = NumberRange.new(0.6),
		Speed = NumberRange.new(0.01),
		SpreadAngle = Vector2.zero,
	}, 1)
end

-- A pillar of light over the platform when something rare lands.
local function lightPillar(position, color, tier)
	local ends = {}
	for index, height in ipairs({ 0, 14 + tier * 3 }) do
		ends[index] = Instance.new("Attachment")
		ends[index].Parent = workspace.Terrain
		ends[index].WorldPosition = position + Vector3.new(0, height, 0)
	end
	-- Several layers, narrow to wide, so the edges are soft.
	for layer = 1, 6 do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = ends[1], ends[2]
		beam.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.6 - layer * 0.08), color)
		beam.Transparency = NumberSequence.new(0.8, 1)
		beam.LightEmission, beam.LightInfluence, beam.FaceCamera, beam.Segments = 1, 0, true, 1
		beam.Width0, beam.Width1 = layer * 0.85, layer * 0.5
		beam.Parent = ends[1]
		TweenService:Create(beam, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Width0 = 0, Width1 = 0 }):Play()
	end
	task.delay(1.2, function()
		ends[1]:Destroy()
		ends[2]:Destroy()
	end)
end

-- Extra effects only where they are seen, and not on low graphics quality.
local function wantsEffects(position)
	return (Players.LocalPlayer:GetAttribute("Quality") or 3) > 1
		and (workspace.CurrentCamera.CFrame.Position - position).Magnitude < EFFECT_DISTANCE
end

local function setHidden(model, hidden)
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = hidden and 1 or 0
		end
	end
	if model:IsA("BasePart") then
		model.LocalTransparencyModifier = hidden and 1 or 0
	end
end

---------------------------------------------------------------------------
-- Lever
---------------------------------------------------------------------------

-- The arm, its collar and the knob turn around the pin.
local function findLever(lot)
	local model = lot:WaitForChild("RollLeverModel", 40)
	local pin = model and model:WaitForChild("lever_trunnion", 20)
	if not pin then
		return nil
	end
	local lever = { Pin = pin.Position, Axis = model:GetAttribute("Axis"), Parts = {}, StartedAt = -100, Angle = 0 }
	for _, name in ipairs({ "Lever", "lever_collar", "lever_knob" }) do
		local part = model:WaitForChild(name, 20)
		if part then
			table.insert(lever.Parts, { Part = part, Rest = part.CFrame })
		end
	end
	return lever
end

-- Eased pull, short hold, then the spring throws it back and it settles.
local function leverAngle(t)
	if t < 0 then
		return 0
	elseif t < PULL_SECONDS then
		return PULL_ANGLE * TweenService:GetValue(t / PULL_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	elseif t < PULL_SECONDS + HOLD_SECONDS then
		return PULL_ANGLE
	end
	t -= PULL_SECONDS + HOLD_SECONDS
	if t > 1.6 then
		return 0
	end
	return PULL_ANGLE * math.exp(-4.5 * t) * (math.cos(11 * t) + 4.5 / 11 * math.sin(11 * t))
end

local function moveLever(lever, now)
	local angle = leverAngle(now - lever.StartedAt)
	if angle == 0 and lever.Angle == 0 then
		return
	end
	lever.Angle = angle
	local turn = CFrame.new(lever.Pin) * CFrame.fromAxisAngle(lever.Axis, angle) * CFrame.new(-lever.Pin)
	for _, item in ipairs(lever.Parts) do
		item.Part.CFrame = turn * item.Rest
	end
end

---------------------------------------------------------------------------
-- Shuffle: one stone after another pops up from the platform, slowing down
---------------------------------------------------------------------------

local function stopShuffle(visuals, number)
	local shuffle = visuals.Shuffles[number]
	if shuffle then
		for _, stone in ipairs(shuffle.Stones) do
			stone:Destroy()
		end
		visuals.Shuffles[number] = nil
	end
end

local function startShuffle(visuals)
	local lot = visuals.Lot
	local models = ReplicatedStorage:WaitForChild("StoneModels", 10)
	if not models then
		return
	end
	local seconds = lot:GetAttribute("RollSeconds") or 2.3
	for number, anchor in pairs(visuals.Platforms) do
		stopShuffle(visuals, number)
		if number <= (lot:GetAttribute("RollPlatformsActive") or 1) then
			local shuffle = {
				Center = anchor.Position + Vector3.new(0, STONE_HEIGHT, 0),
				Glow = anchor:FindFirstChild("PlatformGlow"),
				Stones = {}, Index = number * 3, ShownAt = 0, NextAt = 0, StartedAt = os.clock(), Seconds = seconds,
			}
			for _, name in ipairs(SHUFFLE_STONES) do
				local template = models:FindFirstChild(name, true)
				if template then
					local stone = template:Clone()
					for _, part in ipairs(stone:GetDescendants()) do
						if part:IsA("BasePart") then
							part.Anchored = true
							part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
						end
					end
					if stone:IsA("BasePart") then
						stone.Anchored = true
						stone.CanCollide, stone.CanTouch, stone.CanQuery = false, false, false
					end
					setHidden(stone, true)
					stone.Parent = folder
					table.insert(shuffle.Stones, stone)
				end
			end
			if #shuffle.Stones > 0 then
				visuals.Shuffles[number] = shuffle
			end
		end
	end
end

local function moveShuffle(visuals, number, shuffle, clock)
	local elapsed = clock - shuffle.StartedAt
	if elapsed > shuffle.Seconds + 2 then
		stopShuffle(visuals, number) -- the result never came
		return
	end
	local progress = math.min(1, elapsed / shuffle.Seconds)
	if elapsed >= shuffle.NextAt and progress < 0.97 then
		if shuffle.Stone then
			setHidden(shuffle.Stone, true)
		end
		shuffle.Index = shuffle.Index % #shuffle.Stones + 1
		shuffle.Stone = shuffle.Stones[shuffle.Index]
		shuffle.ShownAt = elapsed
		shuffle.NextAt = elapsed + 0.075 + progress ^ 3 * 0.3
		setHidden(shuffle.Stone, false)
		if wantsEffects(shuffle.Center) then
			sparks(shuffle.Center, StoneThemes.Get((string.gsub(shuffle.Stone.Name, " ", ""))).Accent, 3 + math.floor(progress * 5), 9)
		end
		if number == 1 then
			Sounds.At(shuffle.Center, "Tick", 0.5 + progress * 0.5, 1.25 - progress * 0.45)
		end
	end
	local since = elapsed - shuffle.ShownAt
	local rise = math.exp(-since * 16)
	-- It holds its breath just before the result lands.
	local lift = math.max(0, progress - 0.85) / 0.15 * 0.7
	local spin = elapsed * 5 - elapsed * elapsed * 0.7
	shuffle.Stone:PivotTo(CFrame.new(shuffle.Center + Vector3.new(0, lift - rise * 0.9, 0)) * CFrame.Angles(0.2, spin, 0.12))
	if shuffle.Glow then
		shuffle.Glow.Brightness = 0.45 + rise * 0.9 + progress * 0.6
	end
end

---------------------------------------------------------------------------
-- Results
---------------------------------------------------------------------------

local function stoneRootOf(stone)
	return stone:IsA("Model") and (stone.PrimaryPart or stone:FindFirstChildWhichIsA("BasePart", true)) or stone
end

-- A stone can have over a hundred pieces, which arrive during several frames
-- while it is already moving. Each keeps its own place from the server's pose.
local function collectPieces(result)
	local rest = CFrame.new(result.Center):Inverse()
	local function add(part)
		if part:IsA("BasePart") then
			table.insert(result.Parts, part)
			table.insert(result.Offsets, rest * part.CFrame)
		end
	end
	result.Stone.DescendantAdded:Connect(add)
	add(result.Stone)
	for _, part in ipairs(result.Stone:GetDescendants()) do
		add(part)
	end
end

local function placeStone(result, frame, scale)
	local frames = table.create(#result.Parts)
	for index, offset in ipairs(result.Offsets) do
		frames[index] = frame * (scale and CFrame.new(offset.Position * scale) * offset.Rotation or offset)
	end
	workspace:BulkMoveTo(result.Parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	result.Frame = frame
end

-- The pieces of the ore's element that travel around it.
local function dropEffect(result)
	if result.Effect then
		result.Effect.Destroy()
		result.Effect = nil
	end
end

local function moveEffect(result, position, clock)
	if clock > (result.CheckAt or 0) then
		result.CheckAt = clock + 0.5
		if not wantsEffects(result.Center) then
			dropEffect(result)
		elseif not result.Effect then
			local tier = result.Rarity.Tier
			result.Effect = OreEffects.Attach(folder, StoneThemes.Get(result.Stone:GetAttribute("StoneId")), {
				Radius = 2.9, Count = math.clamp(tier + 2, 3, 7), Scale = 0.8 + math.min(tier, 8) * 0.03, Rate = 0.8 + math.min(tier, 8) * 0.08,
			})
			for _, object in ipairs(result.Effect.Holder:GetDescendants()) do
				if object:IsA("ParticleEmitter") then
					CollectionService:AddTag(object, "Decor")
				end
			end
			result.EffectAt = clock
		end
	end
	if result.Effect then
		result.Effect.Update(position, clock, TweenService:GetValue(math.min(1, (clock - result.EffectAt) / 0.6), Enum.EasingStyle.Back, Enum.EasingDirection.Out))
	end
end

local function addResult(visuals, stone)
	local number = tonumber(string.match(stone.Name, "^FloatingStone_(%d+)$"))
	local center = stone:GetAttribute("Center")
	if not number or not center then
		return
	end
	stopShuffle(visuals, number)
	local anchor = visuals.Platforms[number]
	local rarity = Config.GetRarity(stone:GetAttribute("Rarity"))
	local root = stoneRootOf(stone)
	local light = root and root:FindFirstChild("StoneLight")
	local info = stone.Parent and stone.Parent:FindFirstChild("StoneInfoAnchor_" .. number)
	local label = info and info:FindFirstChildWhichIsA("BillboardGui")
	local result = {
		Stone = stone, Center = center, Light = light, Glow = anchor and anchor:FindFirstChild("PlatformGlow"),
		StartedAt = os.clock(), Rarity = rarity, Landed = false, Turn = math.random() * 6, Parts = {}, Offsets = {},
	}
	collectPieces(result)
	if label then
		label.Enabled = false
		result.Label = label
	end
	visuals.Results[stone] = result

	stone:GetAttributeChangedSignal("Bought"):Connect(function()
		result.BoughtAt = os.clock()
		result.From = result.Frame or CFrame.new(center)
		dropEffect(result)
		Sounds.At(center, "Whoosh")
		sparks(center, rarity.Color, 14, 9)
	end)
	stone.AncestryChanged:Connect(function()
		if not stone:IsDescendantOf(workspace) and visuals.Results[stone] then
			visuals.Results[stone] = nil
			dropEffect(result)
			if not result.BoughtAt then
				dustRing(center, 8, 5) -- skipped or rerolled
			end
		end
	end)
end

local function land(visuals, result)
	result.Landed = true
	local tier = result.Rarity.Tier
	local floor = result.Center - Vector3.new(0, STONE_HEIGHT - 0.2, 0)
	dustRing(floor, 12 + tier * 3, 11 + tier * 1.5)
	sparks(result.Center, result.Rarity.Color, 8 + tier * 6, 9 + tier * 1.5)
	if wantsEffects(result.Center) then
		lightRing(floor + Vector3.new(0, 0.3, 0), result.Rarity.Color, 9 + tier * 1.5)
		if tier >= 3 then
			lightPillar(floor, result.Rarity.Color, tier)
		end
	end
	Sounds.At(result.Center, "StoneLand")
	Sounds.At(result.Center, "Chime", 0.5 + math.min(tier, 6) * 0.1, 0.9 + math.min(tier, 8) * 0.05)
	if tier >= 3 then
		Sounds.At(result.Center, "StoneSlam")
	end
	if result.Label then
		local text = result.Label:FindFirstChildWhichIsA("TextLabel")
		result.Label.Enabled = true
		if text then
			text.TextTransparency = 1
			text.Position = UDim2.fromOffset(0, 18)
			TweenService:Create(text, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { TextTransparency = 0, Position = UDim2.new() }):Play()
		end
	end
end

local function buyer(visuals)
	local player = Players:GetPlayerByUserId(visuals.Lot:GetAttribute("OwnerUserId") or 0)
	local character = player and player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function moveResult(visuals, result, clock, dt)
	local stone = result.Stone
	if result.BoughtAt then
		-- Up a little, then into the buyer's hands while it shrinks.
		local alpha = (clock - result.BoughtAt) / BUY_SECONDS
		if alpha >= 1 then
			if not result.Hidden then
				result.Hidden = true
				setHidden(stone, true)
				if result.Light then
					result.Light.Enabled = false
				end
				Sounds.At(result.Center, "Coins")
			end
			return
		end
		local root = buyer(visuals)
		local eased = alpha * alpha
		local from = result.From.Position
		local to = root and root.Position or from
		local position = from:Lerp(to, eased) + Vector3.new(0, math.sin(alpha * math.pi) * 2.2, 0)
		local scale = 1 - eased * 0.8
		if stone:IsA("Model") then
			stone:ScaleTo(scale)
		end
		placeStone(result, CFrame.new(position) * result.From.Rotation * CFrame.Angles(0, alpha * 9, 0), scale)
		return
	end

	-- A cutscene looks elsewhere for a while: land when the player can see it.
	if not result.Landed and (workspace.CurrentCamera.CFrame.Position - result.Center).Magnitude > 200 then
		result.StartedAt = clock
	end
	local age = clock - result.StartedAt
	local height
	if age < DROP_SECONDS then
		height = DROP_HEIGHT * (1 - (age / DROP_SECONDS) ^ 2)
	else
		if not result.Landed then
			land(visuals, result)
		end
		-- One soft rebound, which melts into a slow float.
		local since = age - DROP_SECONDS
		height = -math.exp(-6 * since) * math.sin(13 * since) * 0.75 + math.sin(since * 1.7) * 0.22 * math.min(1, since)
	end
	-- Spins fast on arrival and slows to a calm turn.
	result.Turn += dt * (0.55 + 9 * math.exp(-2.6 * age))
	placeStone(result, CFrame.new(result.Center + Vector3.new(0, height, 0)) * CFrame.Angles(math.rad(9), 0, math.rad(6)) * CFrame.Angles(0, result.Turn, 0))
	if result.Landed then
		moveEffect(result, result.Center + Vector3.new(0, height, 0), clock)
	end
	local flash = result.Landed and math.exp(-3.5 * (age - DROP_SECONDS)) or 0
	if result.Light then
		result.Light.Brightness = 1.1 + flash * (2 + result.Rarity.Tier * 0.6)
	end
	if result.Glow then
		result.Glow.Brightness = 0.45 + flash * 1.4
	end
end

---------------------------------------------------------------------------
-- Lots
---------------------------------------------------------------------------

local function setup(lot)
	local visuals = { Lot = lot, Platforms = {}, Shuffles = {}, Results = {} }
	local platforms = lot:WaitForChild("RollPlatforms", 40)
	if not platforms then
		return
	end
	local function addPlatform(part)
		local number = part.Name == "PlatformAnchor" and part:GetAttribute("PlatformNumber")
		if number then
			visuals.Platforms[number] = part
		end
	end
	platforms.DescendantAdded:Connect(addPlatform)
	for _, part in ipairs(platforms:GetDescendants()) do
		addPlatform(part)
	end
	lots[lot] = visuals
	lot.Destroying:Connect(function()
		for number in pairs(visuals.Platforms) do
			stopShuffle(visuals, number)
		end
		lots[lot] = nil
	end)

	lot:GetAttributeChangedSignal("RollStartedAt"):Connect(function()
		local late = math.clamp(workspace:GetServerTimeNow() - lot:GetAttribute("RollStartedAt"), 0, 1)
		if visuals.Lever then
			visuals.Lever.StartedAt = os.clock() - math.min(late, 0.1)
			Sounds.At(visuals.Lever.Pin, "LeverPull")
			task.delay(PULL_SECONDS + HOLD_SECONDS + 0.1, function()
				Sounds.At(visuals.Lever.Pin, "LeverReturn")
			end)
		end
		if visuals.Platforms[1] then
			Sounds.At(visuals.Platforms[1].Position, "Shuffle")
		end
		startShuffle(visuals)
	end)

	local function watchResults(child)
		if child.Name == "FloatingRollResults" then
			child.ChildAdded:Connect(function(stone)
				task.defer(addResult, visuals, stone)
			end)
			for _, stone in ipairs(child:GetChildren()) do
				task.defer(addResult, visuals, stone)
			end
		end
	end
	lot.ChildAdded:Connect(watchResults)
	for _, child in ipairs(lot:GetChildren()) do
		watchResults(child)
	end
	visuals.Lever = findLever(lot)
end

RunService.PreSimulation:Connect(function()
	local clock = os.clock()
	for _, visuals in pairs(lots) do
		if visuals.Lever then
			moveLever(visuals.Lever, clock)
		end
	end
end)

RunService.PreRender:Connect(function(dt)
	local clock = os.clock()
	for _, visuals in pairs(lots) do
		for number, shuffle in pairs(visuals.Shuffles) do
			moveShuffle(visuals, number, shuffle, clock)
		end
		for _, result in pairs(visuals.Results) do
			moveResult(visuals, result, clock, dt)
		end
	end
end)

local lotFolder = workspace:WaitForChild("StoneboundLots")
lotFolder.ChildAdded:Connect(setup)
for _, lot in ipairs(lotFolder:GetChildren()) do
	task.spawn(setup, lot)
end
