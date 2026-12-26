local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")

local Config = require(ReplicatedStorage.Shared.Config)
local WorldBuilder = {}

local EXTRACTOR_SCALE = 3
local EXTRACTOR_YAW = 225
local GROUND_Y = 0
local LOT_FRONT_OFFSET = 40

local function part(parent, name, size, position, color, material)
	local object = Instance.new("Part")
	object.Name = name
	object.Size = size
	object.Position = position
	object.Anchored = true
	object.CanCollide = true
	object.CanQuery = true
	object.CanTouch = true
	object.Color = color
	object.Material = material or Enum.Material.SmoothPlastic
	object.TopSurface = Enum.SurfaceType.Smooth
	object.BottomSurface = Enum.SurfaceType.Smooth
	object.Parent = parent
	return object
end

local function billboard(adornee, text, color, offset, width)
	local gui = Instance.new("BillboardGui")
	gui.Name = "WorldLabel"
	gui.Adornee = adornee
	gui.Size = UDim2.fromOffset(math.floor((width or 250) * 0.58), 36)
	gui.StudsOffsetWorldSpace = offset or Vector3.new(0, 3, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 120
	gui.Parent = adornee
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(20, 27, 42)
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Text = text
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.9
	label.TextScaled = false
	label.TextSize = 11
	label.TextWrapped = true
	label.Font = Enum.Font.Gotham
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or Color3.fromRGB(80, 210, 255)
	stroke.Thickness = 1
	stroke.Parent = label
	return gui
end

local function glow(object, color, brightness, range)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness or 1
	light.Range = range or 12
	light.Parent = object
	return light
end

local function machine(parent, name, position, color, accent)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	local body = part(model, "Body", Vector3.new(14, 7, 12), position, color, Enum.Material.Metal)
	part(model, "SolidFoundation", Vector3.new(14, 1, 12), position + Vector3.new(0, -3.5, 0), color, Enum.Material.Metal)
	part(model, "Cap", Vector3.new(16, 1, 14), position + Vector3.new(0, 4, 0), accent, Enum.Material.Metal)
	local screen = part(model, "StatusLight", Vector3.new(6, 1, 0.4), position + Vector3.new(0, 1.2, -6.15), Color3.fromRGB(80, 245, 255), Enum.Material.Neon)
	part(model, "LegA", Vector3.new(2, 2, 2), position + Vector3.new(-5, -4, -4), accent, Enum.Material.Metal)
	part(model, "LegB", Vector3.new(2, 2, 2), position + Vector3.new(5, -4, -4), accent, Enum.Material.Metal)
	local pipe = part(model, "Pipe", Vector3.new(2, 4, 2), position + Vector3.new(0, 7, 0), accent, Enum.Material.Metal)
	local coil = part(model, "Coil", Vector3.new(5, 0.8, 5), position + Vector3.new(0, 9, 0), Color3.fromRGB(120, 230, 255), Enum.Material.Neon)
	coil.Shape = Enum.PartType.Cylinder
	coil.CFrame = CFrame.new(coil.Position) * CFrame.Angles(0, 0, math.rad(90))
	glow(screen, Color3.fromRGB(80, 245, 255), 1.5, 16)
	model.PrimaryPart = body
	return model, pipe
end

local function prepareRigClip(sequence, translationScale)
	-- Studio's GLB importer stores these node poses as absolute local transforms.
	-- Roblox animation playback expects offsets from the rig's rest pose, so rebase
	-- every channel to frame zero before registering the temporary runtime clip.
	local playable = sequence:Clone()
	local keyframes = playable:GetKeyframes()
	table.sort(keyframes, function(a, b)
		return a.Time < b.Time
	end)
	if #keyframes == 0 then
		return playable
	end

	local restPoseByName = {}
	for _, descendant in ipairs(keyframes[1]:GetDescendants()) do
		if descendant:IsA("Pose") then
			restPoseByName[descendant.Name] = descendant.CFrame
		end
	end

	for _, keyframe in ipairs(keyframes) do
		local topLevelPoses = {}
		for _, child in ipairs(keyframe:GetChildren()) do
			if child:IsA("Pose") then
				table.insert(topLevelPoses, child)
			end
		end

		for _, pose in ipairs(keyframe:GetDescendants()) do
			if pose:IsA("Pose") then
				local restPose = restPoseByName[pose.Name]
				if restPose then
					local offset = restPose:Inverse() * pose.CFrame
					pose.CFrame = CFrame.new(offset.Position * translationScale) * offset.Rotation
				end
			end
		end

		-- The imported animated bones are children of RootPart.rig_root. The GLB
		-- sequences arrive flat, so restore that hierarchy for Animator binding.
		local rigRootPose = Instance.new("Pose")
		rigRootPose.Name = "rig_root"
		rigRootPose.CFrame = CFrame.identity
		rigRootPose.Weight = 0
		rigRootPose.Parent = keyframe
		for _, pose in ipairs(topLevelPoses) do
			pose.Parent = rigRootPose
		end
	end

	return playable
end

local function playRigClips(model)
	local controller = model:FindFirstChildWhichIsA("AnimationController", true)
	local clips = model:FindFirstChild("Clips", true)
	if not controller or not clips then
		model:SetAttribute("EmbeddedAnimationClipCount", 0)
		model:SetAttribute("EmbeddedAnimationsPlaying", false)
		return 0
	end
	local animator = controller:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = controller
	end

	local translationScale = model:GetAttribute("EmbeddedClipTranslationScale")
	if typeof(translationScale) ~= "number" then
		translationScale = 0.5
	end

	local played = 0
	for _, sequence in ipairs(clips:GetChildren()) do
		if sequence:IsA("KeyframeSequence") then
			local playable = prepareRigClip(sequence, translationScale)
			local ok, contentId = pcall(function()
				return KeyframeSequenceProvider:RegisterKeyframeSequence(playable)
			end)
			playable:Destroy()
			if ok and contentId then
				local animation = Instance.new("Animation")
				animation.Name = sequence.Name
				animation.AnimationId = contentId
				animation:SetAttribute("EmbeddedGlbClip", true)
				animation.Parent = controller
				local okLoad, track = pcall(function()
					return animator:LoadAnimation(animation)
				end)
				if okLoad and track then
					track.Name = sequence.Name
					track.Looped = true
					track.Priority = Enum.AnimationPriority.Action
					track:Play(0.15)
					played += 1
				end
			end
		end
	end
	model:SetAttribute("EmbeddedAnimationClipCount", played)
	model:SetAttribute("EmbeddedAnimationsPlaying", played > 0)
	model:SetAttribute("EmbeddedAnimationNormalized", played > 0)
	return played
end

WorldBuilder.PlayRigClips = playRigClips

local function placeModelOnGround(model, x, z, yaw)
	model:PivotTo(CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw or 0), 0))
	local boundsCF, boundsSize = model:GetBoundingBox()
	local shift = Vector3.new(x - boundsCF.Position.X, GROUND_Y + boundsSize.Y / 2 - boundsCF.Position.Y, z - boundsCF.Position.Z)
	model:PivotTo(model:GetPivot() + shift)
end

local function createImportedExtractor(plot, offsetX)
	local models = ServerStorage:FindFirstChild("Models")
	local template = models and models:FindFirstChild("Extractor")
	if not template then
		local fallback = machine(plot, "Extractor", Vector3.new(offsetX - 16, 4, -14), Color3.fromRGB(45, 105, 190), Color3.fromRGB(80, 150, 235))
		return fallback
	end

	local clone = template:Clone()
	clone.Name = "Extractor"
	clone:ScaleTo(EXTRACTOR_SCALE)
	clone:PivotTo(CFrame.new(offsetX - 16, 0, -14) * CFrame.Angles(0, math.rad(EXTRACTOR_YAW), 0))
	clone.Parent = plot

	local lowest = math.huge
	for _, descendant in ipairs(clone:GetDescendants()) do
		if descendant:IsA("MeshPart") then
			lowest = math.min(lowest, descendant.Position.Y - descendant.Size.Y / 2)
			descendant.CanCollide = false
			descendant.CanTouch = false
		end
	end
	if lowest < math.huge then
		clone:PivotTo(clone:GetPivot() + Vector3.new(0, GROUND_Y - lowest, 0))
	end

	local boundsCFrame, boundsSize = clone:GetBoundingBox()
	local hull = part(
		plot,
		"ExtractorCollisionHull",
		Vector3.new(math.max(boundsSize.X * 0.68, 3), math.max(boundsSize.Y - 0.5, 3), math.max(boundsSize.Z - 0.5, 3)),
		boundsCFrame.Position,
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic
	)
	hull.CFrame = boundsCFrame
	hull.Transparency = 1
	hull.CanTouch = false
	hull.CastShadow = false
	hull:SetAttribute("SolidExtractorCollider", true)

	playRigClips(clone)
	return clone
end

local PLATFORM_POSITIONS = {
	Vector3.new(-15, 0, 24),
	Vector3.new(2, 0, 24),
	Vector3.new(19, 0, 24),
	Vector3.new(-15, 0, 9),
	Vector3.new(2, 0, 9),
	Vector3.new(19, 0, 9),
}

local function tintPlatform(model, unlocked)
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.CanQuery = true
			if descendant.Name == "PlatformAnchor" then
				descendant.CanCollide = false
				descendant.CanTouch = false
				descendant.Transparency = 1
			else
				descendant.CanCollide = unlocked
				descendant.CanTouch = true
				descendant.Color = unlocked and Color3.fromRGB(38, 155, 195) or Color3.fromRGB(50, 58, 70)
				descendant.Material = Enum.Material.Metal
				descendant.Transparency = unlocked and 0.05 or math.max(descendant.Transparency, 0.25)
			end
		end
	end
end

local function createRollPlatforms(plot, offsetX)
	local folder = Instance.new("Folder")
	folder.Name = "RollPlatforms"
	folder.Parent = plot
	local models = ServerStorage:FindFirstChild("Models")
	local template = models and models:FindFirstChild("Platform")

	for index, relative in ipairs(PLATFORM_POSITIONS) do
		local center = Vector3.new(offsetX + relative.X, 0, relative.Z)
		local container
		if template then
			container = template:Clone()
			container.Name = "RollPlatform" .. index
			container:ScaleTo(0.30)
			container.Parent = folder
			placeModelOnGround(container, center.X, center.Z, 0)
		else
			container = Instance.new("Model")
			container.Name = "RollPlatform" .. index
			container.Parent = folder
			part(container, "PlatformSurface", Vector3.new(12, 1, 12), center + Vector3.new(0, 0.5, 0), Color3.fromRGB(35, 170, 210), Enum.Material.Metal)
		end

		local boundsCF, boundsSize = container:GetBoundingBox()
		local anchor = Instance.new("Part")
		anchor.Name = "PlatformAnchor"
		anchor.Size = Vector3.new(math.max(10, boundsSize.X), 0.5, math.max(10, boundsSize.Z))
		anchor.CFrame = CFrame.new(boundsCF.Position.X, GROUND_Y + 0.25, boundsCF.Position.Z)
		anchor.Anchored = true
		anchor.Transparency = 1
		anchor.CanCollide = false
		anchor.CanTouch = false
		anchor.CanQuery = true
		anchor:SetAttribute("PlatformNumber", index)
		anchor.Parent = container
		container:SetAttribute("PlatformNumber", index)
		container:SetAttribute("Unlocked", index == 1)
		tintPlatform(container, index == 1)
		if index == 1 then
			billboard(anchor, "ROLL PLATFORM 1\nCommon + Rare", Color3.fromRGB(85, 220, 255), Vector3.new(0, 3.4, 0), 230)
		else
			local lockLabel = billboard(anchor, string.format("LOCKED PLATFORM %d", index), Color3.fromRGB(145, 155, 170), Vector3.new(0, 2.6, 0), 210)
			lockLabel.Name = "LockLabel"
		end
	end
	return folder
end

local function createRollLever(plot, offsetX)
	local models = ServerStorage:FindFirstChild("Models")
	local template = models and models:FindFirstChild("Lever")
	if template then
		local clone = template:Clone()
		clone.Name = "RollLeverModel"
		clone:ScaleTo(3.2)
		clone.Parent = plot
		placeModelOnGround(clone, offsetX + 32, 15, 0)
		for _, descendant in ipairs(clone:GetDescendants()) do
			if descendant:IsA("BasePart") then
				descendant.Anchored = true
				descendant.CanCollide = true
				descendant.CanQuery = true
				descendant.CanTouch = true
			end
		end
		return clone
	end
	local model = Instance.new("Model")
	model.Name = "RollLeverModel"
	model.Parent = plot
	local base = part(model, "Thingy", Vector3.new(4, 2, 4), Vector3.new(offsetX + 32, 1, 15), Color3.fromRGB(55, 55, 65), Enum.Material.Metal)
	local arm = part(model, "Lever", Vector3.new(1, 5, 1), Vector3.new(offsetX + 32, 4.2, 15), Color3.fromRGB(235, 55, 65), Enum.Material.Neon)
	arm.CFrame = CFrame.new(arm.Position) * CFrame.Angles(0, 0, math.rad(-25))
	model.PrimaryPart = base
	return model
end

local function createSellBooth(plot, offsetX)
	local model = Instance.new("Model")
	model.Name = "SellBooth"
	model.Parent = plot
	local basePos = Vector3.new(offsetX + 31, 0, -19)
	part(model, "Floor", Vector3.new(14, 0.7, 12), basePos + Vector3.new(0, 0.35, 0), Color3.fromRGB(75, 48, 31), Enum.Material.WoodPlanks)
	part(model, "Back", Vector3.new(14, 8, 1), basePos + Vector3.new(0, 4, 5.5), Color3.fromRGB(91, 55, 32), Enum.Material.WoodPlanks)
	part(model, "PostL", Vector3.new(1, 8, 1), basePos + Vector3.new(-6, 4, -5), Color3.fromRGB(122, 76, 40), Enum.Material.Wood)
	part(model, "PostR", Vector3.new(1, 8, 1), basePos + Vector3.new(6, 4, -5), Color3.fromRGB(122, 76, 40), Enum.Material.Wood)
	local counter = part(model, "Counter", Vector3.new(12, 2.5, 3), basePos + Vector3.new(0, 1.5, -3.8), Color3.fromRGB(175, 104, 46), Enum.Material.WoodPlanks)
	local roof = part(model, "Roof", Vector3.new(16, 1, 14), basePos + Vector3.new(0, 8.5, 0), Color3.fromRGB(35, 110, 135), Enum.Material.Metal)
	local sign = part(model, "Sign", Vector3.new(10, 3, 0.6), basePos + Vector3.new(0, 6, -5.7), Color3.fromRGB(25, 35, 55), Enum.Material.Wood)
	billboard(sign, "SELL REFINED STONES", Color3.fromRGB(255, 215, 80), Vector3.new(0, 0, 0), 260)
	glow(roof, Color3.fromRGB(255, 210, 70), 1.2, 14)
	model.PrimaryPart = counter
	return model
end

local function addMachineLoop(anchor, name, soundId, volume, playbackSpeed, maxDistance)
	if not anchor then return nil end
	local old = anchor:FindFirstChild(name)
	if old then old:Destroy() end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = soundId
	sound.Volume = volume
	sound.Looped = true
	sound.PlaybackSpeed = playbackSpeed
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 7
	sound.RollOffMaxDistance = maxDistance
	sound.Parent = anchor
	sound:Play()
	return sound
end

local function addLotAtmosphere(plot)
	local lampCount = 0
	for _, object in ipairs(plot:GetDescendants()) do
		if object:IsA("BasePart") then
			local lowerName = string.lower(object.Name)
			local isPostLamp = lowerName:match("^lamp_orb%d*$") ~= nil
				or lowerName:match("^gate_lamp_orb%d*$") ~= nil
			if isPostLamp then
				lampCount += 1
				object.Material = Enum.Material.Neon
				object.Color = Color3.fromRGB(255, 190, 58)
				local light = object:FindFirstChild("LotGlow")
				if not light then
					light = Instance.new("PointLight")
					light.Name = "LotGlow"
					light.Parent = object
				end
				light.Color = Color3.fromRGB(255, 184, 68)
				light.Brightness = 0.75
				light.Range = 11
				light.Shadows = false
				local phase = (lampCount % 4) * 0.16
				local pulse = TweenService:Create(
					light,
					TweenInfo.new(1.7 + phase, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
					{ Brightness = 1.05, Range = 13 }
				)
				pulse:Play()
			end
		end
	end

	local extractor = plot:FindFirstChild("Extractor")
	local refinery = plot:FindFirstChild("Refinery")
	local extractorAnchor = extractor and (extractor:FindFirstChild("Body") or extractor.PrimaryPart or extractor:FindFirstChildWhichIsA("BasePart", true))
	local refineryAnchor = refinery and (refinery:FindFirstChild("Body") or refinery.PrimaryPart or refinery:FindFirstChildWhichIsA("BasePart", true))
	addMachineLoop(extractorAnchor, "ExtractorMachinery", "rbxassetid://9112840256", 0.12, 0.92, 55)
	addMachineLoop(refineryAnchor, "RefineryMachinery", "rbxassetid://9112839293", 0.10, 1.02, 60)

	local chimney = plot:FindFirstChild("chimney_cap", true)
	if chimney and chimney:IsA("BasePart") then
		local steam = chimney:FindFirstChild("FactorySteam")
		if not steam then
			steam = Instance.new("ParticleEmitter")
			steam.Name = "FactorySteam"
			steam.Parent = chimney
		end
		steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
		steam.Color = ColorSequence.new(
			Color3.fromRGB(210, 226, 235),
			Color3.fromRGB(125, 146, 160)
		)
		steam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.48),
			NumberSequenceKeypoint.new(0.65, 0.72),
			NumberSequenceKeypoint.new(1, 1),
		})
		steam.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.8),
			NumberSequenceKeypoint.new(1, 2.6),
		})
		steam.Lifetime = NumberRange.new(1.8, 3.2)
		steam.Rate = 4
		steam.Speed = NumberRange.new(1.1, 2.1)
		steam.SpreadAngle = Vector2.new(10, 10)
		steam.Acceleration = Vector3.new(0, 0.7, 0)
		steam.Rotation = NumberRange.new(0, 360)
		steam.RotSpeed = NumberRange.new(-20, 20)
		steam.LightEmission = 0.12
	end

	plot:SetAttribute("AtmosphereLampCount", lampCount)
	plot:SetAttribute("MachineAmbienceEnabled", extractorAnchor ~= nil and refineryAnchor ~= nil)
end

local function driveAnimNodes(model)
	local nodes = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d.Name:match("^anim_") and (d:IsA("BasePart") or d:IsA("Bone")) then
			local mode = "spin"
			if d.Name:find("swing") then mode = "swing" end
			if d.Name:find("slide") then mode = "slide" end
			if d.Name:find("bucket") or d.Name:find("slat") then mode = "translate" end
			local motor = nil
			local motorC0 = nil
			if d:IsA("BasePart") then
				for _, c in ipairs(d:GetChildren()) do
					if c:IsA("Motor6D") and c.Part1 == d then
						motor = c
						motorC0 = c.C0
						break
					end
				end
			end
			table.insert(nodes, {
				Target = d,
				IsBone = d:IsA("Bone"),
				Motor = motor,
				MotorC0 = motorC0,
				Origin = d:IsA("Bone") and d.Transform or d.CFrame,
				Mode = mode,
				Speed = 1 + math.random() * 0.3,
				Phase = math.random() * math.pi * 2,
			})
		end
	end
	if #nodes == 0 then return end

	local connection
	connection = RunService.Heartbeat:Connect(function()
		if not model.Parent then
			connection:Disconnect()
			return
		end
		local t = os.clock()
		for _, n in ipairs(nodes) do
			if not n.Target or not n.Target.Parent then continue end
			local motion
			if n.Mode == "spin" then
				motion = CFrame.Angles(0, t * n.Speed * 2, 0)
			elseif n.Mode == "swing" then
				motion = CFrame.Angles(0, math.sin(t * n.Speed * 1.5 + n.Phase) * math.rad(25), 0)
			elseif n.Mode == "slide" then
				motion = CFrame.new(0, math.sin(t * n.Speed * 2 + n.Phase) * 0.65, 0)
			else
				motion = CFrame.new(math.cos(t * n.Speed + n.Phase) * 0.35, math.sin(t * n.Speed + n.Phase) * 0.35, 0)
			end
			if n.IsBone then
				n.Target.Transform = n.Origin * motion
			elseif n.Motor then
				-- Parts joined by Motor6D: drive C0 instead of CFrame,
				-- otherwise the physics engine overrides our CFrame.
				n.Motor.C0 = n.MotorC0 * motion
			else
				n.Target.CFrame = n.Origin * motion
			end
		end
	end)
end


function WorldBuilder.CreateLot(lotIndex, owner)
	local offsetX = (lotIndex - 1) * Config.LotSpacing
	local lotCenterZ = 0
	local groundY = GROUND_Y
	local targetPivot = CFrame.new(offsetX, groundY, lotCenterZ)

	-- Lot 1 occupies the authored first lot pad in the imported world map.
	-- Other map pads remain empty until multiplayer expansion is enabled.
	if lotIndex == 1 then
		local map = workspace:FindFirstChild("StoneboundMap")
		local deck = map and map:FindFirstChild("lot_deck", true)
		if deck and deck:IsA("BasePart") then
			groundY = deck.Position.Y + deck.Size.Y / 2
			local targetPosition = Vector3.new(deck.Position.X, groundY, deck.Position.Z)
			local entrance = map:FindFirstChild("lot_entrance_threshold", true)
			if entrance and entrance:IsA("BasePart") then
				local towardEntrance = Vector3.new(
					entrance.Position.X - deck.Position.X,
					0,
					entrance.Position.Z - deck.Position.Z
				)
				if towardEntrance.Magnitude > 0.001 then
					targetPosition += towardEntrance.Unit * LOT_FRONT_OFFSET
				end
			end
			offsetX = targetPosition.X
			lotCenterZ = targetPosition.Z
			targetPivot = CFrame.new(targetPosition)
		end
	end

	-- Clone the imported hand-designed lot model.
	local template = ServerStorage:FindFirstChild("Models")
	template = template and template:FindFirstChild("PlayerLot")
	if not template then
		warn("[WorldBuilder] ServerStorage.Models.PlayerLot missing — falling back to empty model")
		local empty = Instance.new("Model")
		empty.Name = string.format("Lot_%02d", lotIndex)
		return empty
	end

	local plot = template:Clone()
	plot.Name = string.format("Lot_%02d", lotIndex)

	-- The world map and factory lot share the same 4.5x Roblox scale.
	-- This keeps doors, machines, paths, and lot boundaries correctly
	-- proportioned to a standard player character.
	plot:ScaleTo(4.5)
	plot:PivotTo(targetPivot)

	-- Ground the designed terrain slab at y=0. The auger intentionally
	-- extends below it, so using the model's absolute lowest mesh would
	-- leave the playable lot floating several studs above the baseplate.
	local groundReference = plot:FindFirstChild("terrain", true) or plot:FindFirstChild("plot_base", true)
	if groundReference and groundReference:IsA("BasePart") then
		local groundBottom = groundReference.Position.Y - groundReference.Size.Y / 2
		plot:PivotTo(plot:GetPivot() + Vector3.new(0, groundY - groundBottom, 0))
	else
		local lowest = math.huge
		for _, d in ipairs(plot:GetDescendants()) do
			if d:IsA("MeshPart") and d.Transparency < 1 then
				lowest = math.min(lowest, d.Position.Y - d.Size.Y / 2)
			end
		end
		if lowest < math.huge then
			plot:PivotTo(plot:GetPivot() + Vector3.new(0, groundY - lowest, 0))
		end
	end

	-- The imported GLB is a single Motor6D assembly. Anchoring its root
	-- keeps the whole lot solid without preventing Bone animation.
	local rigRoot = plot:FindFirstChild("RootPart", true)
	if rigRoot and rigRoot:IsA("BasePart") then
		rigRoot.Anchored = true
		rigRoot.CanCollide = false
		rigRoot.CanTouch = false
		rigRoot.CanQuery = false
	else
		for _, d in ipairs(plot:GetDescendants()) do
			if d:IsA("BasePart") then d.Anchored = true end
		end
	end

	-- Lot attributes the services expect.
	plot:SetAttribute("LotIndex", lotIndex)
	plot:SetAttribute("OwnerUserId", owner.UserId)
	plot:SetAttribute("OwnerName", owner.DisplayName)
	plot:SetAttribute("PlatformCount", 1)

	-- === Map designed nodes → gameplay names ===
	-- The services (MaterialService, Main.server) look up children by
	-- these exact names. The designed lot uses descriptive names, so we
	-- alias the ones that matter.

	local function find(name)
		return plot:FindFirstChild(name, true)
	end

	-- Roll lever: preserve the GLB rig while exposing the exact
	-- gameplay names used by MaterialService and LeverPlatformSystem.
	local leverBase = find("lever_base") or find("lever_trunnion") or find("lever_shaft")
	local leverArm = find("lever_shaft") or find("lever_knob")
	if leverBase and leverArm then
		local leverWrapper = Instance.new("Model")
		leverWrapper.Name = "RollLeverModel"
		leverWrapper:SetAttribute("UsesEmbeddedAnimation", false)
		leverWrapper:SetAttribute("UsesMotorAnimation", true)
		leverWrapper.Parent = plot

		local leverParts = {}
		for _, partName in ipairs({"lever_base", "lever_base_cap", "lever_knob", "lever_shaft", "lever_trunnion", "lever_handle"}) do
			local piece = plot:FindFirstChild(partName, true)
			if piece and piece:IsA("BasePart") then table.insert(leverParts, piece) end
		end
		for _, piece in ipairs(leverParts) do piece.Parent = leverWrapper end

		leverBase.Name = "Thingy"
		leverBase.CanCollide = true
		leverBase.CanQuery = true
		leverBase.CanTouch = true
		leverArm.Name = "Lever"
		leverArm.CanQuery = true

		local prompt = leverBase:FindFirstChildOfClass("ProximityPrompt") or Instance.new("ProximityPrompt")
		prompt.Name = "PullPrompt"
		prompt.ActionText = "Pull Lever"
		prompt.ObjectText = "Roll Platform"
		prompt.HoldDuration = 0.35
		prompt.MaxActivationDistance = 14
		prompt.RequiresLineOfSight = false
		prompt.Parent = leverBase

		-- Wire lever swing animation: move anim_lever_swing into the
		-- wrapper and re-chain the shaft/knob Motor6Ds through it so
		-- driveAnimNodes makes the lever oscillate.
		local leverPivot = plot:FindFirstChild("anim_lever_swing", true)
		if leverPivot and leverPivot:IsA("BasePart") then
			leverPivot.Parent = leverWrapper
			-- Re-point Lever (shaft) and knob motors through the pivot.
			for _, part in ipairs({ leverArm, find("lever_knob") }) do
				if not part then continue end
				local motor
				for _, c in ipairs(part:GetChildren()) do
					if c:IsA("Motor6D") then motor = c break end
				end
				if motor then
					motor.Part0 = leverPivot
					motor.C0 = leverPivot.CFrame:Inverse() * part.CFrame
					motor.C1 = CFrame.new()
				end
			end
		end
	end

	-- Active roll platform.
	local platform = find("active_platform_disc") or find("roll_platform_active")
	if platform then
		-- Create a wrapper Model named RollPlatform1 so createRollPlatforms
		-- logic can find it. Put the disc and rim inside.
		local wrapper = Instance.new("Model")
		wrapper.Name = "RollPlatform1"
		wrapper.Parent = plot
		platform.Parent = wrapper
		platform.Name = "PlatformAnchor"
		local rim = find("active_platform_rim")
		if rim then rim.Parent = wrapper end
		platform:SetAttribute("PlatformNumber", 1)
		wrapper:SetAttribute("PlatformId", 1)
		wrapper:SetAttribute("PlatformNumber", 1)
		wrapper:SetAttribute("Unlocked", true)
		platform.CanCollide = true
		platform.CanTouch = true
		platform.CanQuery = true
	end

	-- Future locked platforms.
	local futurePads = {
		{ "platform_east_pad", 2 },
		{ "platform_west_pad", 3 },
		{ "platform_south_pad", 4 },
		{ "platform_southeast_pad", 5 },
		{ "platform_southwest_pad", 6 },
	}
	local platforms = Instance.new("Folder")
	platforms.Name = "RollPlatforms"
	platforms.Parent = plot
	-- Move the active platform wrapper into the folder.
	local rp1 = plot:FindFirstChild("RollPlatform1")
	if rp1 then rp1.Parent = platforms end
	for _, info in ipairs(futurePads) do
		local pad = find(info[1])
		if pad then
			local w = Instance.new("Model")
			w.Name = "RollPlatform" .. info[2]
			w:SetAttribute("PlatformId", info[2])
			w:SetAttribute("PlatformNumber", info[2])
			w:SetAttribute("Unlocked", false)
			pad.Parent = w
			pad.Name = "PlatformAnchor"
			pad:SetAttribute("PlatformNumber", info[2])
			pad.CanCollide = true
			pad.CanQuery = true
			pad.CanTouch = true
			w.Parent = platforms
		end
	end

	-- Extractor gameplay wrapper. The imported lot is intentionally flat,
	-- so this wrapper collects the belt marker, a stable machine pivot,
	-- and simple invisible collision hulls around the large moving rig.
	local extractor = Instance.new("Model")
	extractor.Name = "Extractor"
	extractor.Parent = plot
	local deck = find("conveyor_in_belt") or find("conv_deck") or find("conveyor_out_belt")
	if deck and deck:IsA("BasePart") then
		deck.Name = "conv_deck"
		deck.Parent = extractor
	end

	local extractorCore = find("auger_shaft") or find("shaft_lining") or find("house_floor")
	if extractorCore and extractorCore:IsA("BasePart") then
		local body = Instance.new("Part")
		body.Name = "Body"
		body.Size = Vector3.new(1, 1, 1)
		body.CFrame = extractorCore.CFrame
		body.Transparency = 1
		body.Anchored = true
		body.CanCollide = false
		body.CanTouch = false
		body.CanQuery = false
		body.Parent = extractor
		extractor.PrimaryPart = body
		-- Visible imported MeshParts provide exact collision; broad invisible
		-- hulls are intentionally omitted so collision follows the model.

	end

	-- Refinery: create a wrapper so MaterialService can set attributes.
	local refineryGear = find("refinery_gear_main_blank") or find("refinery_gear_main_boss")
	local refinery
	if refineryGear then
		refinery = Instance.new("Model")
		refinery.Name = "Refinery"
		refinery.Parent = plot
		-- We leave the gear in place; the refinery is just a named anchor.
		local refAnchor = Instance.new("Part")
		refAnchor.Name = "Body"
		refAnchor.Size = Vector3.new(1, 1, 1)
		refAnchor.Transparency = 1
		refAnchor.Anchored = true
		refAnchor.CanCollide = false
		refAnchor.Position = refineryGear.Position
		refAnchor.Parent = refinery
	else
		refinery = Instance.new("Model")
		refinery.Name = "Refinery"
		refinery.Parent = plot
	end
	refinery:SetAttribute("SecondsPerStone", Config.RefineryQueue.SecondsPerStone)

	-- Refinery output tray (refined stones pile here).
	local refinedPickup = find("refined_pickup_pad")
	if refinedPickup then
		local tray = Instance.new("Part")
		tray.Name = "RefineryOutputTray"
		tray.Size = Vector3.new(7, 1.2, 7)
		tray.Position = refinedPickup.Position + Vector3.new(0, 0.6, 0)
		tray.Anchored = true
		tray.Transparency = 1
		tray.CanCollide = false
		tray.Parent = plot
		tray:SetAttribute("RefineryOutput", true)
	end

	-- Ore pickup (collection pad — MaterialService builds the prompt here).
	local orePickup = find("ore_pickup_pad")
	if orePickup then
		orePickup.Name = "OrePickupAnchor"
		orePickup.CanTouch = true
		orePickup.CanQuery = true
	end

	-- Refinery deposit pad.
	local depositPad = find("refinery_deposit_pad")
	if depositPad then
		depositPad.Name = "RefineryDepositAnchor"
		depositPad.CanTouch = true
		depositPad.CanQuery = true
	end

	-- Spawn at the entrance.
	local entrance = find("entrance_threshold") or find("entrance_walkway")
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "FactorySpawn"
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.CanTouch = false
	spawn.CanQuery = false
	spawn.Neutral = true
	spawn.Transparency = 1
	spawn.Duration = 0
	if entrance then
		spawn.Position = Vector3.new(entrance.Position.X, entrance.Position.Y + 1, entrance.Position.Z - 6)
	else
		spawn.Position = Vector3.new(offsetX, groundY + 1, lotCenterZ)
	end
	spawn.Parent = plot

	-- Make every visible piece of the imported lot solid. Mesh collision
	-- fidelity is authored on the template as PreciseConvexDecomposition;
	-- this runtime pass preserves exact model-sized collision on every clone.
	local solidPartCount = 0
	for _, descendant in ipairs(plot:GetDescendants()) do
		if descendant:IsA("BasePart") and descendant ~= rigRoot and descendant.Transparency < 1 then
			descendant.CanCollide = true
			descendant.CanQuery = true
			descendant.CanTouch = true
			descendant.CollisionGroup = "Default"
			solidPartCount += 1
		end
	end
	plot:SetAttribute("SolidVisiblePartCount", solidPartCount)
	plot:SetAttribute("UsesExactModelCollision", true)

	addLotAtmosphere(plot)

	-- Owner sign billboard on the entrance.
	if entrance then
		billboard(entrance, string.format("%s'S FACTORY", string.upper(owner.DisplayName)),
			Color3.fromRGB(100, 225, 255), Vector3.new(0, 6, 0), 320)
	end

	-- Start every animation clip embedded in the imported GLB. If Studio
	-- cannot register those temporary clips, fall back to procedural Bone
	-- motion so the machinery never appears dead.
	task.defer(function()
		local played = playRigClips(plot)
		if played == 0 then driveAnimNodes(plot) end
	end)

	return plot
end

return WorldBuilder