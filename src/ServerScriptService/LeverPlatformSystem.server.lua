local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RollingService = require(ServerScriptService.Services.RollingService)
local PlayerDataService = require(ServerScriptService.Services.PlayerDataService)
local ProgressionService = require(ServerScriptService.Services.ProgressionService)

local remotes = ReplicatedStorage:WaitForChild("StoneboundRemotes")
local StateUpdated = remotes:WaitForChild("StateUpdated")

local ROLL_DURATION = 3.25
local REROLL_COOLDOWN = 5
local SHUFFLE_FINAL_WINDOW = 0.24
local registeredLots = setmetatable({}, { __mode = "k" })

local function rarityColor(rarityName)
	return Config.GetRarity(rarityName).Color
end

local function commaNumber(value)
	local text = string.format("%.0f", value or 0)
	local changed
	repeat
		text, changed = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
	until changed == 0
	return text
end

local function hasUniqueTrait(traits)
	for _, trait in ipairs(traits or {}) do
		if trait.IsUnique == true then
			return true
		end
	end
	return false
end

local function announceState(player)
	if player and player.Parent then
		StateUpdated:FireClient(
			player,
			PlayerDataService.Snapshot(player),
			ProgressionService.GetUpgradeCost(player),
			ProgressionService.GetPlatformStates(player)
		)
	end
end

local COMMON_VISUAL_NAMES = {
	"Cobble Stone",
	"River Pebble",
	"Coal Chunk",
	"Copper Nodule",
	"Slate Shard",
	"Ironstone",
}

local function visualParts(visual)
	if visual:IsA("BasePart") then
		return { visual }
	end
	local parts = {}
	for _, descendant in ipairs(visual:GetDescendants()) do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
		end
	end
	return parts
end

local function visualRootPart(visual)
	if visual:IsA("BasePart") then return visual end
	if visual:IsA("Model") then
		return visual.PrimaryPart or visual:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function setVisualCFrame(visual, target)
	if visual:IsA("Model") then
		visual:PivotTo(target)
	elseif visual:IsA("BasePart") then
		visual.CFrame = target
	end
end

local function prepareVisual(visual)
	for _, part in ipairs(visualParts(visual)) do
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = true
		part.Massless = true
	end
end

local function templateHasRenderableMesh(template)
	local meshCount = 0
	local function check(instance)
		if not instance:IsA("MeshPart") then return true end
		meshCount += 1
		return instance.MeshId ~= ""
	end

	if not check(template) then return false end
	for _, descendant in ipairs(template:GetDescendants()) do
		if not check(descendant) then return false end
	end
	return meshCount > 0
end

local function stoneTemplate(result)
	local stones = ServerStorage:FindFirstChild("Models")
	stones = stones and stones:FindFirstChild("Stones")
	local common = stones and stones:FindFirstChild("Common")
	if not common then return nil end
	local displayName = result and (result.Name or result.DisplayName)
	if displayName then
		local direct = common:FindFirstChild(displayName)
		if direct and templateHasRenderableMesh(direct) then return direct end
	end
	local stoneId = result and result.Id
	if stoneId then
		for _, candidate in ipairs(common:GetChildren()) do
			if candidate:GetAttribute("StoneId") == stoneId and templateHasRenderableMesh(candidate) then
				return candidate
			end
		end
	end
	return nil
end

local FALLBACK_STYLES = {
	["Cobble Stone"] = {
		Base = Color3.fromRGB(95, 105, 119),
		Accent = Color3.fromRGB(134, 145, 157),
		Material = Enum.Material.Cobblestone,
		Scale = Vector3.new(1, 0.9, 1),
	},
	["River Pebble"] = {
		Base = Color3.fromRGB(84, 119, 139),
		Accent = Color3.fromRGB(140, 174, 184),
		Material = Enum.Material.SmoothPlastic,
		Scale = Vector3.new(1.15, 0.58, 0.92),
	},
	["Coal Chunk"] = {
		Base = Color3.fromRGB(25, 28, 35),
		Accent = Color3.fromRGB(57, 63, 75),
		Material = Enum.Material.Slate,
		Scale = Vector3.new(1, 0.92, 0.88),
		Blocky = true,
	},
	["Copper Nodule"] = {
		Base = Color3.fromRGB(143, 77, 45),
		Accent = Color3.fromRGB(214, 126, 67),
		Material = Enum.Material.Metal,
		Scale = Vector3.new(1.03, 0.86, 0.95),
	},
	["Slate Shard"] = {
		Base = Color3.fromRGB(54, 70, 86),
		Accent = Color3.fromRGB(100, 123, 139),
		Material = Enum.Material.Slate,
		Scale = Vector3.new(1.2, 0.48, 0.94),
		Blocky = true,
	},
	["Ironstone"] = {
		Base = Color3.fromRGB(72, 70, 67),
		Accent = Color3.fromRGB(151, 82, 48),
		Material = Enum.Material.Rock,
		Scale = Vector3.new(1, 0.88, 0.96),
	},
}

local function createFallbackStone(result)
	local displayName = result and (result.Name or result.DisplayName) or "Stone"
	local style = FALLBACK_STYLES[displayName] or FALLBACK_STYLES["Cobble Stone"]
	local model = Instance.new("Model")
	model:SetAttribute("FallbackStoneVisual", true)
	model:SetAttribute("PreserveStonePalette", true)
	model:SetAttribute("FallbackReason", "Imported mesh has no permanent MeshId")

	local function addPiece(name, size, offset, rotation, color, isAccent)
		local piece = Instance.new("Part")
		piece.Name = name
		piece.Shape = style.Blocky and Enum.PartType.Block or Enum.PartType.Ball
		piece.Size = size * style.Scale
		piece.CFrame = CFrame.new(offset) * CFrame.Angles(
			math.rad(rotation.X),
			math.rad(rotation.Y),
			math.rad(rotation.Z)
		)
		piece.Color = color
		piece.Material = style.Material
		piece.Reflectance = style.Material == Enum.Material.Metal and 0.18 or 0
		piece.Parent = model
		if isAccent then
			piece:SetAttribute("StoneAccent", true)
		end
		return piece
	end

	local core = addPiece(
		"Core",
		Vector3.new(2.35, 2.2, 2.15),
		Vector3.zero,
		Vector3.new(8, 18, -6),
		style.Base,
		false
	)
	addPiece(
		"LobeA",
		Vector3.new(1.45, 1.28, 1.5),
		Vector3.new(0.72, 0.16, 0.45) * style.Scale,
		Vector3.new(-16, 28, 19),
		style.Base,
		false
	)
	addPiece(
		"LobeB",
		Vector3.new(1.2, 1.36, 1.28),
		Vector3.new(-0.68, -0.08, 0.3) * style.Scale,
		Vector3.new(21, -14, -17),
		style.Accent,
		true
	)
	addPiece(
		"LobeC",
		Vector3.new(1.02, 0.94, 1.1),
		Vector3.new(0.12, 0.52, -0.68) * style.Scale,
		Vector3.new(-11, 36, 13),
		style.Accent,
		true
	)
	model.PrimaryPart = core
	return model
end

local function createStoneVisual(result, visualName, parent)
	local template = stoneTemplate(result)
	local visual
	if template then
		visual = template:Clone()
	else
		visual = createFallbackStone(result)
	end
	visual.Name = visualName
	prepareVisual(visual)
	visual.Parent = parent
	return visual
end

local function setStoneAppearance(stone, result)
	local preservePalette = stone:IsA("Model") and (
		stone:GetAttribute("ImportedFromGLB") == true
		or stone:GetAttribute("PreserveStonePalette") == true
	)
	local mutation = result.Mutation or "None"
	local tint
	if mutation == "Steam-Charged" then
		tint = Color3.fromRGB(100, 220, 255)
	elseif mutation == "Gold" then
		tint = Color3.fromRGB(255, 194, 45)
	elseif mutation == "Arcane" then
		tint = Color3.fromRGB(155, 75, 255)
	elseif mutation == "Clockwork" then
		tint = Color3.fromRGB(205, 125, 45)
	elseif mutation == "Runeforged" then
		tint = Color3.fromRGB(255, 65, 35)
	elseif mutation == "Aetherbound" then
		tint = Color3.fromRGB(120, 235, 255)
	end

	for _, part in ipairs(visualParts(stone)) do
		if not preservePalette then
			part.Color = tint or rarityColor(result.Rarity)
			part.Material = Enum.Material.Neon
		elseif tint then
			part.Color = tint
		end
		if mutation == "Polished" then
			part.Material = Enum.Material.SmoothPlastic
			part.Reflectance = 0.45
		elseif mutation == "Gold" or mutation == "Clockwork" then
			part.Material = Enum.Material.Metal
			part.Reflectance = 0.35
		elseif mutation == "Runeforged" then
			part.Material = Enum.Material.CrackedLava
		elseif mutation == "Aetherbound" then
			part.Transparency = 0.12
		end
	end

	local root = visualRootPart(stone)
	if root and mutation == "Steam-Charged" then
		local smoke = Instance.new("Smoke")
		smoke.Color = Color3.fromRGB(155, 225, 255)
		smoke.Opacity = 0.25
		smoke.RiseVelocity = 2
		smoke.Size = 2
		smoke.Parent = root
	end
end

local function registerLot(lot)
	if registeredLots[lot] then return end
	local ownerUserId = lot:GetAttribute("OwnerUserId")
	if not ownerUserId then return end

	local leverModel = lot:FindFirstChild("RollLeverModel")
	local leverBase = leverModel and (leverModel:FindFirstChild("Thingy", true) or leverModel:FindFirstChildWhichIsA("BasePart", true))
	local leverArm = leverModel and leverModel:FindFirstChild("Lever", true)
	if not leverBase or not leverArm then
		leverBase = lot:FindFirstChild("RollLever", true)
		leverArm = lot:FindFirstChild("Handle", true)
	end

	local platformFolder = lot:FindFirstChild("RollPlatforms")
	local platformEntries = {}
	if platformFolder then
		for _, descendant in ipairs(platformFolder:GetDescendants()) do
			if descendant:IsA("BasePart") and descendant.Name == "PlatformAnchor" then
				local number = descendant:GetAttribute("PlatformNumber")
				if number then
					platformEntries[number] = {
						Anchor = descendant,
						Model = descendant.Parent,
					}
				end
			end
		end
	end
	if not platformEntries[1] then
		local oldPlatform = lot:FindFirstChild("PebblePlatform", true)
		if oldPlatform then
			platformEntries[1] = { Anchor = oldPlatform, Model = oldPlatform.Parent }
		end
	end
	if not leverBase or not leverArm or not platformEntries[1] then
		warn("Stonebound lever station could not be registered for", lot:GetFullName())
		return
	end
	registeredLots[lot] = true

	local leverPivotPart = leverModel and leverModel:FindFirstChild("lever_trunnion", true)
	leverPivotPart = leverPivotPart or leverBase
	local leverPivot = leverPivotPart.Position
	local leverAxis = leverArm.CFrame.XVector
	local leverMotionParts = {}
	local addedParts = {}

	local function addLeverMovingPart(movingPart)
		if not movingPart or not movingPart:IsA("BasePart") or addedParts[movingPart] then return end
		addedParts[movingPart] = true
		movingPart.CanCollide = true
		movingPart.CanQuery = true
		movingPart.CanTouch = true

		local drivingJoint
		for _, descendant in ipairs(lot:GetDescendants()) do
			if descendant:IsA("Motor6D") and descendant.Part1 == movingPart then
				drivingJoint = descendant
				break
			end
		end

		local motion = {
			Part = movingPart,
			Joint = drivingJoint,
			OriginalCFrame = movingPart.CFrame,
			OriginalTransform = drivingJoint and drivingJoint.Transform or nil,
			OriginalAnchored = movingPart.Anchored,
			OriginalJointEnabled = drivingJoint and drivingJoint.Enabled or nil,
		}
		if drivingJoint and drivingJoint.Part0 then
			movingPart.Anchored = false
		else
			movingPart.Anchored = true
		end
		table.insert(leverMotionParts, motion)
	end

	leverBase.Anchored = true
	leverBase.CanCollide = true
	leverBase.CanQuery = true
	leverBase.CanTouch = true
	addLeverMovingPart(leverArm)
	if leverModel then
		addLeverMovingPart(leverModel:FindFirstChild("lever_knob", true))
		addLeverMovingPart(leverModel:FindFirstChild("lever_handle", true))
	end

	leverModel:SetAttribute("LeverMotionPartCount", #leverMotionParts)

	local prompt =leverBase:FindFirstChildOfClass("ProximityPrompt") or Instance.new("ProximityPrompt")
	prompt.Name = "RollPrompt"
	prompt.ActionText = "Hold to Roll"
	prompt.ObjectText = "Stone Lever"
	prompt.HoldDuration = 0.45
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.ClickablePrompt = true
	prompt.UIOffset = Vector2.new(0, -16)
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = leverBase
	local rollAnchor = (platformEntries[1] and platformEntries[1].Anchor) or leverBase
	local oldRollSound = rollAnchor:FindFirstChild("StoneRollSound")
	if oldRollSound then oldRollSound:Destroy() end
	local rollSound = Instance.new("Sound")
	rollSound.Name = "StoneRollSound"
	rollSound.SoundId = "rbxassetid://9125875480"
	rollSound.Volume = 0.28
	rollSound.PlaybackSpeed = 1.08
	rollSound.Looped = false
	rollSound.RollOffMode = Enum.RollOffMode.InverseTapered
	rollSound.RollOffMinDistance = 5
	rollSound.RollOffMaxDistance = 48
	rollSound.Parent = rollAnchor


	local station = {
		Lot = lot,
		OwnerUserId = ownerUserId,
		LeverBase = leverBase,
		LeverArm = leverArm,
		OriginalArmCFrame = leverArm.CFrame,
		LeverModel = leverModel,
		LeverPivot = leverPivot,
		LeverAxis = leverAxis,
		LeverMotionParts = leverMotionParts,
		Prompt = prompt,
		RollSound = rollSound,
		Platforms = platformEntries,
		IsAnimatingLever = false,
		IsRolling = false,
		NextRollAt = 0,
		RollToken = 0,
		RollingFolder = nil,
		RollingConnection = nil,
		FloatingFolder = nil,
		FloatingConnection = nil,
		ActiveRolls = {},
	}

	local function ownerPlayer()
		for _, player in ipairs(game:GetService("Players"):GetPlayers()) do
			if player.UserId == station.OwnerUserId then return player end
		end
		return nil
	end

	local function platformCenter(number)
		local entry = station.Platforms[number]
		if not entry then return nil end
		local anchor = entry.Anchor
		return anchor.Position + Vector3.new(0, anchor.Size.Y / 2 + 4, 0)
	end

	local function refreshPlatforms()
		local player = ownerPlayer()
		local profile = player and PlayerDataService.Get(player)
		local count = profile and profile.PlatformCount or lot:GetAttribute("PlatformCount") or 1
		for number, entry in pairs(station.Platforms) do
			local active = number <= count
			entry.Model:SetAttribute("Unlocked", active)
			for _, piece in ipairs(entry.Model:GetDescendants()) do
				if piece:IsA("BasePart") and piece ~= entry.Anchor then
					piece.CanCollide = active
					piece.Color = active and Color3.fromRGB(38, 155, 195) or Color3.fromRGB(50, 58, 70)
					piece.Material = Enum.Material.Metal
					piece.Transparency = active and 0.05 or 0.3
				end
			end
			local lock = entry.Anchor:FindFirstChild("LockLabel")
				or entry.Model:FindFirstChild("LockLabel", true)
			if lock and lock:IsA("BillboardGui") then lock.Enabled = not active end
			local light = entry.Anchor:FindFirstChild("PlatformGlow")
			if not light then
				light = Instance.new("PointLight")
				light.Name = "PlatformGlow"
				light.Color = Color3.fromRGB(70, 210, 255)
				light.Brightness = 0.65
				light.Range = 13
				light.Parent = entry.Anchor
			end
			light.Enabled = active
		end
	end

	local function stopRollingEffect()
		if station.RollSound and station.RollSound.Playing then
			station.RollSound:Stop()
		end
		lot:SetAttribute("StoneRollSoundState", "Idle")
		if station.RollingConnection then
			station.RollingConnection:Disconnect()
			station.RollingConnection = nil
		end
		if station.RollingFolder then
			station.RollingFolder:Destroy()
			station.RollingFolder = nil
		end
	end

	local function updatePrompt()
		local cooldownRemaining = math.max(0, (station.NextRollAt or 0) - os.clock())
		if cooldownRemaining > 0 then
			station.Prompt.ActionText = string.format("Wait %ds to reroll", math.ceil(cooldownRemaining))
			station.Prompt.ObjectText = "Lever cooling down"
			return
		end

		local remaining = 0
		for _, data in pairs(station.ActiveRolls) do
			if data and data.Stone and data.Stone.Parent then remaining += 1 end
		end
		if remaining > 0 then
			station.Prompt.ActionText = "Hold to Reroll"
			station.Prompt.ObjectText = string.format("Replaces %d current result%s", remaining, remaining == 1 and "" or "s")
		else
			station.Prompt.ActionText = "Hold to Roll"
			station.Prompt.ObjectText = "Stone Lever"
		end
	end

	local function stopFloating()
		if station.FloatingConnection then
			station.FloatingConnection:Disconnect()
			station.FloatingConnection = nil
		end
		if station.FloatingFolder then
			station.FloatingFolder:Destroy()
			station.FloatingFolder = nil
		end
		station.ActiveRolls = {}
		updatePrompt()
	end

	local function removeFloating(number)
		local data = station.ActiveRolls[number]
		if data then
			if data.Stone then data.Stone:Destroy() end
			if data.InfoAnchor then data.InfoAnchor:Destroy() end
		end
		station.ActiveRolls[number] = nil
		updatePrompt()
	end

	local function leverTargetWorld(motion, angle)
		local pivotFrame = CFrame.new(station.LeverPivot)
		local rotation = CFrame.fromAxisAngle(station.LeverAxis, angle)
		return pivotFrame * rotation * pivotFrame:Inverse() * motion.OriginalCFrame
	end

	local function pauseEmbeddedTracks()
		local paused = {}
		local animator = station.Lot:FindFirstChildWhichIsA("Animator", true)
		if animator then
			for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
				table.insert(paused, {
					Track = track,
					TimePosition = track.TimePosition,
					Speed = track.Speed,
					Looped = track.Looped,
					Priority = track.Priority,
				})
				track:Stop(0)
			end
		end
		return paused
	end

	local function resumeEmbeddedTracks(paused)
		local resumed = 0
		for _, state in ipairs(paused) do
			local track = state.Track
			if track then
				local ok = pcall(function()
					track.Looped = state.Looped
					track.Priority = state.Priority
					track.TimePosition = state.TimePosition
					track:Play(0)
					track:AdjustSpeed(state.Speed)
				end)
				if ok then resumed += 1 end
			end
		end
		return resumed
	end

	local function animateLever()
		if station.IsAnimatingLever then return end
		station.IsAnimatingLever = true
		local animationStartedAt = os.clock()
		local pausedTracks = pauseEmbeddedTracks()
		if station.LeverModel then
			station.LeverModel:SetAttribute(
				"LeverAnimationPlayCount",
				(station.LeverModel:GetAttribute("LeverAnimationPlayCount") or 0) + 1
			)
			station.LeverModel:SetAttribute("LeverAnimationState", "Pulling")
			station.LeverModel:SetAttribute("LeverTracksPaused", #pausedTracks)
		end

		for _, motion in ipairs(station.LeverMotionParts) do
			if motion.Joint then motion.Joint.Enabled = false end
			motion.Part.Anchored = true
		end

		local function runLeverPose(angle, info)
			local targets = {}
			for _, motion in ipairs(station.LeverMotionParts) do
				targets[motion] = leverTargetWorld(motion, angle)
			end

			local driver = Instance.new("NumberValue")
			driver.Value = 0
			driver.Parent = station.LeverModel or station.Lot
			local connection = driver.Changed:Connect(function(alpha)
				for _, motion in ipairs(station.LeverMotionParts) do
					local target = targets[motion]
					if target then
						motion.Part.CFrame = motion.OriginalCFrame:Lerp(target, alpha)
					end
				end
			end)
			local tween = TweenService:Create(driver, info, { Value = 1 })
			tween:Play()
			tween.Completed:Wait()
			connection:Disconnect()
			driver:Destroy()
		end

		runLeverPose(math.rad(-58), TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out))
		task.wait(0.16)

		if station.LeverModel then
			station.LeverModel:SetAttribute("LeverAnimationState", "Returning")
		end
		runLeverPose(0, TweenInfo.new(0.58, Enum.EasingStyle.Back, Enum.EasingDirection.Out))

		for _, motion in ipairs(station.LeverMotionParts) do
			if motion.Joint then
				motion.Joint.Transform = motion.OriginalTransform or CFrame.identity
				motion.Joint.Enabled = motion.OriginalJointEnabled
			end
			motion.Part.Anchored = motion.OriginalAnchored
			motion.Part.CFrame = motion.OriginalCFrame
		end

		local resumedTracks = resumeEmbeddedTracks(pausedTracks)
		if station.LeverModel then
			station.LeverModel:SetAttribute("LeverTracksResumed", resumedTracks)
			station.LeverModel:SetAttribute("LeverAnimationLastDuration", os.clock() - animationStartedAt)
			station.LeverModel:SetAttribute("LeverAnimationState", "Idle")
		end
		station.IsAnimatingLever = false
	end

	local function createRollingEffect(token, platformCount, results)
		stopRollingEffect()
		local folder = Instance.new("Folder")
		folder.Name = "RollingStonesEffect"
		folder.Parent = lot
		station.RollingFolder = folder
		local groups = {}

		local function setVisualVisible(visual, visible)
			for _, part in ipairs(visualParts(visual)) do
				part.Transparency = visible and 0 or 1
			end
		end

		local function showPoolVisual(entry, index)
			if entry.Visual then setVisualVisible(entry.Visual, false) end
			entry.Visual = entry.Pool[index]
			setVisualVisible(entry.Visual, true)
		end

		for platformNumber = 1, platformCount do
			local center = platformCenter(platformNumber)
			if center then
				local entry = {
					Center = center,
					Index = ((platformNumber - 1) * 2) % #COMMON_VISUAL_NAMES,
					NextSwapAt = 0,
					Visual = nil,
					Pool = {},
					FinalResult = results and results[platformNumber],
					ShowingFinal = false,
				}
				groups[platformNumber] = entry
				for index, stoneName in ipairs(COMMON_VISUAL_NAMES) do
					local visual = createStoneVisual(
						{ Name = stoneName, Rarity = "Common", Mutation = "None" },
						string.format("P%d_ShuffleOption_%d", platformNumber, index),
						folder
					)
					setStoneAppearance(visual, { Rarity = "Common", Mutation = "None" })
					setVisualVisible(visual, false)
					setVisualCFrame(visual, CFrame.new(center))
					entry.Pool[index] = visual
				end
			end
		end

		local started = os.clock()
		station.RollingConnection = RunService.Heartbeat:Connect(function()
			if token ~= station.RollToken or not folder.Parent then
				stopRollingEffect()
				return
			end
			local elapsed = os.clock() - started
			local progress = math.clamp(elapsed / ROLL_DURATION, 0, 1)
			for platformNumber, entry in pairs(groups) do
				if elapsed >= entry.NextSwapAt then
					local finalWindow = elapsed >= ROLL_DURATION - SHUFFLE_FINAL_WINDOW
					if finalWindow and entry.FinalResult then
						if not entry.ShowingFinal then
							if entry.Visual then setVisualVisible(entry.Visual, false) end
							entry.Visual = createStoneVisual(
								entry.FinalResult,
								string.format("P%d_ShufflingStone", platformNumber),
								folder
							)
							setStoneAppearance(entry.Visual, entry.FinalResult)
							entry.ShowingFinal = true
						end
						entry.NextSwapAt = math.huge
					else
						entry.Index = (entry.Index % #COMMON_VISUAL_NAMES) + 1
						showPoolVisual(entry, entry.Index)
						local interval = 0.075 + (progress ^ 3) * 0.22
						entry.NextSwapAt = elapsed + interval
					end
				end

				if entry.Visual and entry.Visual.Parent then
					local bob = math.sin(elapsed * 7 + platformNumber) * 0.2
					local spin = elapsed * (5.2 - progress * 2.6)
					setVisualCFrame(
						entry.Visual,
						CFrame.new(entry.Center + Vector3.new(0, bob, 0))
							* CFrame.Angles(elapsed * 0.8, spin, elapsed * 0.35)
					)
				end
			end
		end)
	end

	local function createFloatingResults(player, results, token)
		stopFloating()
		local folder = Instance.new("Folder")
		folder.Name = "FloatingRollResults"
		folder.Parent = lot
		station.FloatingFolder = folder

		for _, result in ipairs(results) do
			local number = result.PlatformNumber or 1
			local center = platformCenter(number)
			if center then
				local stone = createStoneVisual(result, "FloatingStone_" .. number, folder)
				setStoneAppearance(stone, result)
				setVisualCFrame(stone, CFrame.new(center))
				local stoneRoot = visualRootPart(stone)
				if not stoneRoot then
					stone:Destroy()
					continue
				end

				local infoAnchor = Instance.new("Part")
				infoAnchor.Name = "StoneInfoAnchor_" .. number
				infoAnchor.Size = Vector3.new(0.2, 0.2, 0.2)
				infoAnchor.CFrame = CFrame.new(center)
				infoAnchor.Transparency = 1
				infoAnchor.Anchored = true
				infoAnchor.CanCollide = false
				infoAnchor.CanTouch = false
				infoAnchor.CanQuery = false
				infoAnchor.CastShadow = false
				infoAnchor.Parent = folder

				local light = Instance.new("PointLight")
				light.Color = rarityColor(result.Rarity)
				light.Brightness = 1.1
				light.Range = 12
				light.Parent = stoneRoot

				local infoGui = Instance.new("BillboardGui")
				infoGui.Name = "StoneInfo"
				infoGui.Size = UDim2.fromOffset(210, 48)
				infoGui.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
				infoGui.AlwaysOnTop = true
				infoGui.MaxDistance = 100
				infoGui.Parent = infoAnchor
				local info = Instance.new("TextLabel")
				info.Size = UDim2.fromScale(1, 1)
				info.BackgroundColor3 = Color3.fromRGB(18, 24, 38)
				info.BackgroundTransparency = 1
				info.BorderSizePixel = 0
				local displayName = result.DisplayName or result.Name
				if hasUniqueTrait(result.Traits) then
					displayName = displayName .. " +"
				end
				info.Text = string.format("%s\n[%s]", displayName, result.Rarity)
				info.TextColor3 = Color3.fromRGB(241, 245, 249)
				info.TextStrokeTransparency = 0.9
				info.TextScaled = false
				info.TextSize = 11
				info.TextWrapped = true
				info.LineHeight = 0.95
				info.Font = Enum.Font.Gotham
				info.Parent = infoGui
				local padding = Instance.new("UIPadding")
				padding.PaddingLeft = UDim.new(0, 8)
				padding.PaddingRight = UDim.new(0, 8)
				padding.PaddingTop = UDim.new(0, 5)
				padding.PaddingBottom = UDim.new(0, 5)
				padding.Parent = info
				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0, 10)
				corner.Parent = info
				local stroke = Instance.new("UIStroke")
				stroke.Color = rarityColor(result.Rarity)
				stroke.Thickness = 1
				stroke.Parent = info

				local buy = Instance.new("ProximityPrompt")
				buy.Name = "BuyStonePrompt"
				buy.ActionText = "Buy Stone"
				buy.ObjectText = string.format("%s Credits", commaNumber(result.Price))
				buy.HoldDuration = 0.45
				buy.MaxActivationDistance = 12
				buy.RequiresLineOfSight = false
				buy.Parent = stoneRoot

				station.ActiveRolls[number] = {
					Stone = stone,
					Result = result,
					Center = center,
					InfoAnchor = infoAnchor,
					StartedAt = os.clock(),
				}

				buy.Triggered:Connect(function(triggeringPlayer)
					if triggeringPlayer ~= player or triggeringPlayer.UserId ~= station.OwnerUserId then return end
					local response = RollingService.Purchase(triggeringPlayer, number)
					if response and response.Ok then
						removeFloating(number)
						announceState(triggeringPlayer)
					else
						local old = buy.ObjectText
						buy.ObjectText = (response and response.Message) or "Purchase failed"
						task.delay(1.6, function()
							if buy.Parent then buy.ObjectText = old end
						end)
					end
				end)
			end
		end

		station.FloatingConnection = RunService.Heartbeat:Connect(function()
			if token ~= station.RollToken or not folder.Parent then
				stopFloating()
				return
			end
			for number, data in pairs(station.ActiveRolls) do
				local stone = data.Stone
				if stone and stone.Parent then
					local elapsed = os.clock() - data.StartedAt
					local bob = math.sin(elapsed * 2.4) * 0.3
					setVisualCFrame(
						stone,
						CFrame.new(data.Center + Vector3.new(0, bob, 0))
							* CFrame.Angles(elapsed * 1.2, elapsed * 2.1, elapsed * 0.8)
					)
				else
					station.ActiveRolls[number] = nil
				end
			end
		end)
		updatePrompt()
	end

	local function finishRoll(player, token, response)
		if token ~= station.RollToken then return end
		stopRollingEffect()
		station.IsRolling = false
		if response and response.Ok and response.Results then
			station.NextRollAt = os.clock() + REROLL_COOLDOWN
			createFloatingResults(player, response.Results, token)
			announceState(player)

			local cooldownEndsAt = station.NextRollAt
			task.spawn(function()
				while station.NextRollAt == cooldownEndsAt and os.clock() < cooldownEndsAt do
					updatePrompt()
					task.wait(0.1)
				end
				if station.NextRollAt == cooldownEndsAt then
					updatePrompt()
				end
			end)
		else
			station.Prompt.ActionText = "Hold to Roll"
			station.Prompt.ObjectText = (response and response.Message) or "Stone Lever"
		end
	end

	local function startRoll(player)
		if station.IsRolling then return end
		if os.clock() < (station.NextRollAt or 0) then
			updatePrompt()
			return
		end
		RollingService.SkipAll(player)
		stopFloating()
		refreshPlatforms()
		local profile = PlayerDataService.Get(player)
		local count = math.clamp(profile and profile.PlatformCount or 1, 1, Config.MaxRollPlatforms)
		station.IsRolling = true
		local response = RollingService.RollAll(player)
		if not (response and response.Ok and response.Results) then
			station.IsRolling = false
			station.Prompt.ActionText = "Hold to Roll"
			station.Prompt.ObjectText = (response and response.Message) or "Stone Lever"
			return
		end

		station.RollToken += 1
		local token = station.RollToken
		station.Prompt.ActionText = "Rolling..."
		station.Prompt.ObjectText = string.format("%d active platform%s", count, count == 1 and "" or "s")
		task.spawn(animateLever)
		createRollingEffect(token, count, response.Results)
		if station.RollSound then
			station.RollSound.TimePosition = 0
			station.RollSound:Play()
			lot:SetAttribute("StoneRollSoundState", "Rolling")
			lot:SetAttribute("StoneRollSoundPlayCount", (lot:GetAttribute("StoneRollSoundPlayCount") or 0) + 1)
		end
		task.delay(ROLL_DURATION, function()
			finishRoll(player, token, response)
		end)
	end

	prompt.Triggered:Connect(function(player)
		if player.UserId ~= station.OwnerUserId then return end
		startRoll(player)
	end)

	lot:GetAttributeChangedSignal("PlatformCount"):Connect(refreshPlatforms)
	refreshPlatforms()
end

local function hookLots(folder)
	for _, lot in ipairs(folder:GetChildren()) do
		task.defer(registerLot, lot)
	end
	folder.ChildAdded:Connect(function(lot)
		task.defer(registerLot, lot)
	end)
end

local existing = workspace:FindFirstChild("StoneboundLots")
if existing then
	hookLots(existing)
else
	workspace.ChildAdded:Connect(function(child)
		if child.Name == "StoneboundLots" then
			hookLots(child)
		end
	end)
end