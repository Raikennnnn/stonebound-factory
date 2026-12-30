-- Rolling at the lever, and buying the stones that appear on the platforms.
-- The server decides results and says when things happen, through attributes.
-- The RollVisuals script on each client moves the lever and the stones.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RollingService = require(ServerScriptService.Services.RollingService)
local PlayerDataService = require(ServerScriptService.Services.PlayerDataService)
local ProgressionService = require(ServerScriptService.Services.ProgressionService)
local RollStation = require(ServerScriptService.Services.RollStation)

local remotes = ReplicatedStorage:WaitForChild("StoneboundRemotes")
local StateUpdated = remotes:WaitForChild("StateUpdated")
local RollResult = remotes:WaitForChild("RollResult")

local ROLL_DURATION = 2.3
local REROLL_COOLDOWN = 5
local STONE_HEIGHT = 3.1 -- above the pedestal; RollVisuals uses the same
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

local function specialTrait(traits)
	for _, trait in ipairs(traits or {}) do
		local special = Config.GetSpecialTrait(trait.Name)
		if special then
			return special
		end
	end
	return nil
end

local function announceState(player)
	if player and player.Parent then
		StateUpdated:FireClient(
			player,
			PlayerDataService.Snapshot(player),
			ProgressionService.GetPlatformStates(player)
		)
	end
end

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
	local template = stones and result and stones:FindFirstChild(result.Name, true)
	if template and (template:GetAttribute("Generated") or templateHasRenderableMesh(template)) then
		return template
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
	local tint = Config.GetMutation(mutation).Color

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

	for _, part in ipairs({ leverBase, leverArm }) do
		part.CanCollide = true
		part.CanQuery = true
		part.CanTouch = true
	end
	leverBase.Anchored = true

	local prompt = leverBase:FindFirstChildOfClass("ProximityPrompt") or Instance.new("ProximityPrompt")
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
	local station = {
		Lot = lot,
		OwnerUserId = ownerUserId,
		Prompt = prompt,
		Platforms = platformEntries,
		IsRolling = false,
		NextRollAt = 0,
		RollToken = 0,
		FloatingFolder = nil,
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
		return anchor.Position + Vector3.new(0, STONE_HEIGHT, 0)
	end

	local function refreshPlatforms()
		local player = ownerPlayer()
		local profile = player and PlayerDataService.Get(player)
		RollStation.Show(lot, profile and profile.PlatformCount or lot:GetAttribute("PlatformCount") or 1)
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
			-- Clients show the stone flying to its buyer before it goes.
			data.Prompt:Destroy()
			data.InfoAnchor:Destroy()
			data.Stone:SetAttribute("Bought", true)
			Debris:AddItem(data.Stone, 1)
		end
		station.ActiveRolls[number] = nil
		updatePrompt()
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
				stone:SetAttribute("Center", center)
				stone:SetAttribute("Rarity", result.Rarity)
				stone:SetAttribute("StoneId", result.Id)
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
				light.Name = "StoneLight"
				light.Parent = stoneRoot

				local infoGui = Instance.new("BillboardGui")
				infoGui.Name = "StoneInfo"
				infoGui.Size = UDim2.fromOffset(340, 104)
				infoGui.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
				infoGui.AlwaysOnTop = true
				infoGui.MaxDistance = 100
				infoGui.Parent = infoAnchor
				local info = Instance.new("TextLabel")
				info.Size = UDim2.fromScale(1, 1)
				info.BackgroundColor3 = Color3.fromRGB(18, 24, 38)
				info.BackgroundTransparency = 1
				info.BorderSizePixel = 0
				local displayName = result.DisplayName or result.Name
				info.Text = string.format("%s\n%s", displayName, result.Rarity)
				if result.Odds then
					info.Text ..= "  •  " .. Config.OddsText(result.Odds)
				end
				local ore = Config.GetStone(result.Id)
				if ore then
					info.Text ..= string.format("\n%s stone value", Config.PowerText(ore.Power))
				end
				local special = specialTrait(result.Traits)
				if special then
					info.Text ..= string.format("\n%s: %s", special.Name, special.Text)
				end
				-- The kinds of the normal traits; together with the rest they make the odds.
				local kinds = Config.TraitKindsText(result.Traits)
				if kinds then
					info.Text ..= "\n" .. kinds
					if special then
						infoGui.Size = UDim2.fromOffset(340, 126)
					end
				end
				info.TextColor3 = special and special.Color or rarityColor(result.Rarity)
				info.TextScaled = false
				info.TextSize = 18
				info.TextWrapped = true
				info.LineHeight = 0.95
				info.Font = Enum.Font.GothamBold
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
				stroke.Color = Color3.fromRGB(10, 14, 26)
				stroke.Thickness = 2
				stroke.Parent = info

				local buy = Instance.new("ProximityPrompt")
				buy.Name = "BuyStonePrompt"
				buy.ActionText = "Buy Stone"
				local reason = Config.PriceReason(result.Mutation, result.Traits)
				buy.ObjectText = commaNumber(result.Price) .. " Credits" .. (reason and " (" .. reason .. ")" or "")
				buy.HoldDuration = 0.45
				buy.MaxActivationDistance = 12
				buy.RequiresLineOfSight = false
				buy.Parent = stoneRoot

				station.ActiveRolls[number] = {
					Stone = stone,
					Result = result,
					InfoAnchor = infoAnchor,
					Prompt = buy,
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

		updatePrompt()
	end

	local function finishRoll(player, token, response)
		if token ~= station.RollToken then return end
		station.IsRolling = false
		if response and response.Ok and response.Results then
			station.NextRollAt = os.clock() + REROLL_COOLDOWN
			createFloatingResults(player, response.Results, token)
			RollResult:FireClient(player, response.Results)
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
		lot:SetAttribute("RollSeconds", ROLL_DURATION)
		lot:SetAttribute("RollPlatformsActive", count)
		lot:SetAttribute("RollStartedAt", workspace:GetServerTimeNow())
		task.delay(ROLL_DURATION, function()
			finishRoll(player, token, response)
		end)
	end

	prompt.Triggered:Connect(function(player)
		if player.UserId ~= station.OwnerUserId then return end
		startRoll(player)
	end)

	lot:GetAttributeChangedSignal("PlatformCount"):Connect(refreshPlatforms)
	-- After a refit the stones on the platforms are no longer for sale.
	lot:GetAttributeChangedSignal("Refits"):Connect(stopFloating)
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