local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")

local Config = require(ReplicatedStorage.Shared.Config)
local LotSpace = require(ReplicatedStorage.Shared.LotSpace)
local SellBooth = require(script.Parent.SellBooth)
local RollStation = require(script.Parent.RollStation)
local Finish = require(script.Parent.Finish)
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
	gui.Size = UDim2.fromOffset(width or 250, 44)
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
	label.TextSize = 16
	label.TextWrapped = true
	label.Font = Enum.Font.GothamBold
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(10, 14, 26)
	stroke.Thickness = 2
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

local function addLotAtmosphere(plot)
	local lampCount = 0
	for _, object in ipairs(plot:GetDescendants()) do
		if object:IsA("BasePart") then
			local lowerName = string.lower(object.Name)
			local isPostLamp = lowerName:match("^lamp_orb%d*$") ~= nil
				or lowerName:match("^gate_lamp_orb%d*$") ~= nil
			if isPostLamp then
				lampCount += 1
				local light = object:FindFirstChild("LotGlow")
				if not light then
					light = Instance.new("PointLight")
					light.Name = "LotGlow"
					light.Parent = object
				end
				light.Color = Color3.fromRGB(255, 178, 96)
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
end

-- The wall lamps were bigger than a player. Shrinks each around its foot.
local function slimLamps(plot)
	local plinths = {}
	for _, piece in ipairs(plot:GetChildren()) do
		if piece:IsA("BasePart") and string.find(piece.Name, "^lamp_plinth") then
			table.insert(plinths, piece.Position - Vector3.new(0, piece.Size.Y / 2, 0))
		end
	end
	for _, piece in ipairs(plot:GetChildren()) do
		if piece:IsA("BasePart") and (string.find(piece.Name, "^lamp_plinth") or string.find(piece.Name, "^lamp_collar") or string.find(piece.Name, "^lamp_orb")) then
			for _, base in ipairs(plinths) do
				local offset = piece.Position - base
				if (offset * Vector3.new(1, 0, 1)).Magnitude < 1.5 then
					-- These pieces never move, so they can leave the lot's rig.
					for _, joint in ipairs(piece:GetChildren()) do
						if joint:IsA("JointInstance") then
							joint:Destroy()
						end
					end
					piece.Anchored = true
					piece.Size *= 0.55
					piece.CFrame = CFrame.new(base + offset * 0.55) * piece.CFrame.Rotation
					break
				end
			end
		end
	end
	-- Round domes become small square lanterns, on the gate as well.
	for _, piece in ipairs(plot:GetChildren()) do
		if piece:IsA("BasePart") and (string.find(piece.Name, "^lamp_collar") or string.find(piece.Name, "^gate_lamp_collar")) then
			piece:Destroy()
		end
	end
	for _, piece in ipairs(plot:GetChildren()) do
		if piece:IsA("BasePart") and (string.find(piece.Name, "^lamp_orb") or string.find(piece.Name, "^gate_lamp_orb")) then
			local gate = string.find(piece.Name, "^gate") ~= nil
			local drop = gate and 1.1 or 0.55
			piece.Size *= gate and 0.9 or 1.1
			piece.CFrame -= Vector3.new(0, drop, 0)
			Finish.SquareLamp(piece)
		end
	end
end

-- The brass ring around the drill hole was imported standing upright, half
-- buried in the floor. Hide it and lay a new one flat.
local function layShaftCollar(plot)
	local collar = plot:FindFirstChild("shaft_collar", true)
	local trim = plot:FindFirstChild("shaft_collar_trim", true)
	if not collar or not trim then return end
	for _, ring in ipairs({
		{ Source = collar, Radius = 3.75, Width = 1.2, Height = 0.6, Color = Color3.fromRGB(58, 64, 104) },
		{ Source = trim, Radius = 4.5, Width = 0.45, Height = 0.4, Color = Color3.fromRGB(176, 126, 44) },
	}) do
		ring.Source.Transparency = 1
		ring.Source.CanCollide = false
		ring.Source.CanQuery = false
		ring.Source.CanTouch = false
		local segments = 24
		for index = 1, segments do
			local piece = Instance.new("Part")
			piece.Name = "ShaftCollarPiece"
			piece.Anchored = true
			piece.Size = Vector3.new(2 * math.pi * (ring.Radius + ring.Width / 2) / segments, ring.Height, ring.Width)
			piece.CFrame = CFrame.new(ring.Source.Position + Vector3.new(0, ring.Height / 2 - 0.05, 0))
				* CFrame.Angles(0, index * 2 * math.pi / segments, 0) * CFrame.new(0, 0, ring.Radius)
			piece.Color = ring.Color
			piece.Material = Enum.Material.Metal
			piece.TopSurface = Enum.SurfaceType.Smooth
			piece.BottomSurface = Enum.SurfaceType.Smooth
			piece.Parent = plot
		end
	end
end

-- Turns a finished lot, with the poses and directions its pieces remember.
local function turnLot(plot, center)
	local turn = LotSpace.Turned(center)
	plot:PivotTo(turn * plot:GetPivot())
	plot:SetAttribute("TurnedAround", center)
	for _, object in ipairs(plot:GetDescendants()) do
		for name, value in pairs(object:GetAttributes()) do
			if typeof(value) == "CFrame" then
				object:SetAttribute(name, turn * value)
			elseif name == "Axis" then
				object:SetAttribute(name, turn:VectorToWorldSpace(value))
			end
		end
	end
end

function WorldBuilder.CreateLot(lotIndex, owner)
	local offsetX = (lotIndex - 1) * Config.LotSpacing
	local lotCenterZ = 0
	local groundY = GROUND_Y
	local targetPivot = CFrame.new(offsetX, groundY, lotCenterZ)

	-- Every lot has its own pad in the map: "lot_deck", "lot_deck2" and so on.
	local turnedAround
	local suffix = lotIndex == 1 and "" or tostring(lotIndex)
	local map = workspace:FindFirstChild("StoneboundMap")
	local deck = map and map:FindFirstChild("lot_deck" .. suffix, true)
	local gate = map and map:FindFirstChild("lot_entrance_threshold" .. suffix, true)
	if deck and gate then
		groundY = deck.Position.Y + deck.Size.Y / 2
		local side = gate.Position.Z < deck.Position.Z and -1 or 1
		local target = Vector3.new(deck.Position.X, groundY, deck.Position.Z + side * LOT_FRONT_OFFSET)
		-- The design enters from -Z. Lots with the gate on the other side are
		-- built the same way and turned as a whole at the end.
		if side == 1 then
			turnedAround = target
		end
		offsetX = target.X
		lotCenterZ = target.Z
		targetPivot = CFrame.new(target)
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
	-- MachineMotion poses the bones on each client. The model's own clips
	-- (about 27,000 instances) are not used, so players need not download them.
	for _, name in ipairs({ "Clips", "InitialPoses", "AnimSaves", "AnimationController" }) do
		local unused = plot:FindFirstChild(name)
		if unused then unused:Destroy() end
	end
	plot.Name = string.format("Lot_%02d", lotIndex)

	-- The world map and factory lot share the same 4.5x Roblox scale.
	-- This keeps doors, machines, paths, and lot boundaries correctly
	-- proportioned to a standard player character.
	plot:ScaleTo(4.5)
	plot:PivotTo(targetPivot)
	Finish.Apply(plot)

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

	-- The pedestals, the console with the lever, and their pipes.
	RollStation.Build(plot)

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

	slimLamps(plot)
	SellBooth.Build(plot)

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

	layShaftCollar(plot)
	Finish.DropSmallShadows(plot)

	if turnedAround then
		turnLot(plot, turnedAround)
	end
	return plot
end

return WorldBuilder