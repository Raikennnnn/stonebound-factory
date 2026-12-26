-- Server-authoritative physical Material Stone pipeline.
-- Extractor -> conveyor pile -> raw pickup -> refinery -> refined pickup -> selling booth.
-- This only tracks which stones exist and where. The FactoryVisuals script on
-- each client draws them from the attributes published in updateCounts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MaterialService = {}

local PlayerDataService
local onStateChanged
local onInspect
local states = {}

local function ownedPlayerFromHit(hit)
	local character = hit and hit:FindFirstAncestorOfClass("Model")
	return character and Players:GetPlayerFromCharacter(character)
end

local function countIds(ids)
	local basic, gold = 0, 0
	for _, id in ipairs(ids) do
		if id == "Gold" then
			gold += 1
		else
			basic += 1
		end
	end
	return basic, gold
end

-- { "Basic", "Gold" } -> "BG"
local function letters(ids)
	local result = {}
	for index, id in ipairs(ids) do
		result[index] = id == "Gold" and "G" or "B"
	end
	return table.concat(result)
end

local function pileLetters(pile)
	local ids = {}
	for index, entry in ipairs(pile) do
		ids[index] = entry.Id
	end
	return letters(ids)
end

-- Stones still on the belt cannot be picked up yet.
local function readyCount(pile)
	local now = os.clock()
	local count = 0
	while pile[count + 1] and pile[count + 1].ReadyAt <= now do
		count += 1
	end
	return count
end

local function updateCounts(player, state, shouldBroadcast)
	local carriedBasic, carriedGold = countIds(state.CarriedIds)
	PlayerDataService.SetMaterialCounts(
		player,
		carriedBasic,
		carriedGold,
		#state.Queue,
		#state.Refined,
		#state.CarriedRefinedIds
	)
	if state.LotModel and state.LotModel.Parent then
		state.LotModel:SetAttribute("RefineryQueue", #state.Queue)
		-- The number of the first stone tells clients which ones were taken.
		state.LotModel:SetAttribute("PileStones", state.PileFirst .. ":" .. pileLetters(state.Pile))
		state.LotModel:SetAttribute("RefinedStones", state.RefinedFirst .. ":" .. pileLetters(state.Refined))
	end
	player:SetAttribute("CarriedRaw", letters(state.CarriedIds))
	player:SetAttribute("CarriedRefined", letters(state.CarriedRefinedIds))
	if shouldBroadcast and onStateChanged then
		onStateChanged(player)
	end
end

local function extractorStats(player)
	local profile = PlayerDataService.Get(player)
	return Config.GetExtractorStats(
		(profile and profile.FactoryLevel) or 1,
		PlayerDataService.GetMachineTraitTotals(player, "Extractor")
	)
end

local function refineryStats(player)
	local profile = PlayerDataService.Get(player)
	return Config.GetRefineryStats(
		(profile and profile.FactoryLevel) or 1,
		PlayerDataService.GetMachineTraitTotals(player, "Refinery")
	)
end

local function makeLabel(adornee, name, text, color, offset)
	local old = adornee:FindFirstChild(name)
	if old then old:Destroy() end
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Adornee = adornee
	gui.Size = UDim2.fromOffset(240, 44)
	gui.StudsOffsetWorldSpace = offset or Vector3.new(0, 2.5, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 100
	gui.Parent = adornee
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(20, 27, 42)
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = false
	label.TextSize = 16
	local textConstraint = Instance.new("UITextSizeConstraint")
	textConstraint.MinTextSize = 8
	textConstraint.MaxTextSize = 20
	textConstraint.Parent = label
	label.TextWrapped = true
	label.Font = Enum.Font.GothamBold
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 9)
	corner.Parent = label
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(10, 14, 26)
	stroke.Thickness = 2
	stroke.Parent = label
	return gui
end

local function connectInteraction(player, part, promptName, actionText, objectText, callback)
	local prompt = part:FindFirstChild(promptName)
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = promptName
		prompt.Parent = part
	end
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false

	local busy = false
	local function run()
		if busy then return end
		busy = true
		callback()
		task.delay(0.35, function()
			busy = false
		end)
	end
	prompt.Triggered:Connect(function(triggeringPlayer)
		if triggeringPlayer == player then
			run()
		end
	end)
	part.Touched:Connect(function(hit)
		if ownedPlayerFromHit(hit) == player then
			run()
		end
	end)
	return prompt
end

local function makePad(lot, name, position, color)
	local pad = lot:FindFirstChild(name)
	if not pad or not pad:IsA("BasePart") then
		if pad then pad:Destroy() end
		pad = Instance.new("Part")
		pad.Name = name
		pad.Size = Vector3.new(7, 0.35, 7)
		pad.Position = position
		pad.Parent = lot
	end
	pad.Anchored = true
	pad.CanCollide = false
	pad.CanQuery = true
	pad.CanTouch = true
	pad.Color = color
	pad.Material = Enum.Material.Neon
	pad.Transparency = 0.18
	pad.TopSurface = Enum.SurfaceType.Smooth
	pad.BottomSurface = Enum.SurfaceType.Smooth
	return pad
end

local function surfacePosition(anchor, fallback)
	if anchor and anchor:IsA("BasePart") then
		return anchor.Position + anchor.CFrame.UpVector * (anchor.Size.Y / 2 + 0.18)
	end
	return fallback
end

local TUTORIAL_TEXT = {
	[1] = "1. INSPECT THE EXTRACTOR",
	[2] = "2. PULL THE LEVER",
	[3] = "3. BUY THE COBBLE STONE",
	[4] = "4. OPEN INVENTORY AND EQUIP IT",
	[5] = "5. WAIT FOR THE GOLD STONE",
	[6] = "6. COLLECT FROM THE CONVEYOR",
	[7] = "7. INSERT RAW STONES",
	[8] = "8. COLLECT THE REFINED STONE",
	[9] = "9. SELL IT FOR CREDITS",
}

local function tutorialTarget(state, stage)
	if stage == 1 then return state.ExtractorInspect end
	if stage == 2 then return state.LeverTarget end
	if stage == 3 then return state.PlatformTarget end
	if stage == 4 then return state.InventoryTarget or state.PlatformTarget end
	if stage == 5 then return state.ExtractorInspect end
	if stage == 6 then return state.CollectPad end
	if stage == 7 then return state.DepositPad end
	if stage == 8 then return state.RefinedCollectPad end
	if stage == 9 then return state.SellPad end
	return nil
end

local function refreshTutorialMarker(player, state)
	local profile = PlayerDataService.Get(player)
	if not profile then return end
	local stage = profile.TutorialStage or 1
	if state.TutorialStageShown == stage then return end
	state.TutorialStageShown = stage
	if state.TutorialMarker then
		state.TutorialMarker:Destroy()
		state.TutorialMarker = nil
	end
	if profile.TutorialComplete then return end
	local target = tutorialTarget(state, stage)
	if not target then return end
	local gui = Instance.new("BillboardGui")
	gui.Name = "TutorialMarker"
	gui.Adornee = target
	gui.Size = UDim2.fromOffset(320, 70)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 4.3, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 140
	gui.Parent = target
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(20, 27, 42)
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Text = "▼\n" .. (TUTORIAL_TEXT[stage] or "FOLLOW THE FACTORY LOOP")
	label.TextColor3 = Color3.fromRGB(255, 220, 70)
	label.TextScaled = false
	label.TextSize = 20
	local textConstraint = Instance.new("UITextSizeConstraint")
	textConstraint.MinTextSize = 8
	textConstraint.MaxTextSize = 20
	textConstraint.Parent = label
	label.TextWrapped = true
	label.Font = Enum.Font.GothamBold
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(10, 14, 26)
	stroke.Thickness = 2.5
	stroke.Parent = label
	state.TutorialMarker = gui
end

local function emitRawStone(state, id)
	table.insert(state.Pile, { Id = id, ReadyAt = os.clock() + Config.Extractor.BeltTravelSeconds })
end

-- The Extractor stands idle before the starter stone and when its bin is full.
local function canProduce(player, state)
	local profile = PlayerDataService.Get(player)
	return profile ~= nil
		and (profile.TutorialComplete or profile.StarterStoneEquipped)
		and #state.Pile < Config.Extractor.ConveyorCapacity
end

local function produce(player, state)
	if not canProduce(player, state) then return false end
	local profile = PlayerDataService.Get(player)

	local stats = extractorStats(player)
	local count = math.floor(stats.StonesPerCycle)
	if math.random() < stats.StonesPerCycle - count then count += 1 end

	local produced = false
	for _ = 1, count do
		if #state.Pile >= Config.Extractor.ConveyorCapacity then break end
		local stoneId = "Basic"
		if state.ForceNextMutation or (profile.StarterStoneEquipped and not profile.TutorialGoldProduced) then
			stoneId = "Gold"
			state.ForceNextMutation = false
			profile.TutorialGoldProduced = true
		elseif math.random() * 100 < stats.GoldChance then
			stoneId = "Gold"
		end
		emitRawStone(state, stoneId)
		produced = true
	end
	if produced then
		if profile.TutorialGoldProduced and (profile.TutorialStage or 1) < 6 then
			PlayerDataService.SetTutorialStage(player, 6)
		end
		updateCounts(player, state, true)
		refreshTutorialMarker(player, state)
	end
	return produced
end

function MaterialService.Collect(player)
	local state = states[player]
	local collected = state and readyCount(state.Pile) or 0
	if collected == 0 then
		return false, 0
	end
	local collectedGold = false
	for _ = 1, collected do
		local entry = table.remove(state.Pile, 1)
		table.insert(state.CarriedIds, entry.Id)
		collectedGold = collectedGold or entry.Id == "Gold"
	end
	state.PileFirst += collected
	local profile = PlayerDataService.Get(player)
	if profile and (collectedGold or (profile.TutorialStage or 1) >= 5) then
		PlayerDataService.SetTutorialStage(player, 7)
	end
	updateCounts(player, state, true)
	refreshTutorialMarker(player, state)
	return true, collected
end

function MaterialService.Deposit(player)
	local state = states[player]
	if not state or #state.CarriedIds == 0 then
		return false, 0
	end
	local queued = 0
	while #state.CarriedIds > 0 and #state.Queue < Config.RefineryQueue.MaxQueue do
		table.insert(state.Queue, table.remove(state.CarriedIds, 1))
		queued += 1
	end
	if queued > 0 then
		PlayerDataService.SetTutorialStage(player, 8)
	end
	updateCounts(player, state, true)
	refreshTutorialMarker(player, state)
	return queued > 0, queued
end

local function emitRefined(state, id)
	table.insert(state.Refined, { Id = id, ReadyAt = os.clock() + Config.RefineryQueue.BeltTravelSeconds })
end

local function processRefinery(player, state, dt)
	if #state.Queue == 0 or #state.Refined >= Config.RefineryQueue.OutputCapacity then
		state.RefineClock = math.min(state.RefineClock, Config.RefineryQueue.SecondsPerStone)
		return
	end
	local stats = refineryStats(player)
	local seconds = stats.SecondsPerStone
	state.RefineClock += dt
	local changed = false
	while state.RefineClock >= seconds and #state.Queue > 0 and #state.Refined < Config.RefineryQueue.OutputCapacity do
		state.RefineClock -= seconds
		local id = table.remove(state.Queue, 1)
		local copies = math.floor(stats.StonesPerStone)
		if math.random() < stats.StonesPerStone - copies then copies += 1 end
		for _ = 1, copies do
			emitRefined(state, id)
		end
		changed = true
	end
	if changed then
		updateCounts(player, state, true)
	end
end

function MaterialService.CollectRefined(player)
	local state = states[player]
	local count = state and readyCount(state.Refined) or 0
	if count == 0 then
		return false, 0
	end
	for _ = 1, count do
		table.insert(state.CarriedRefinedIds, table.remove(state.Refined, 1).Id)
	end
	state.RefinedFirst += count
	PlayerDataService.SetTutorialStage(player, 9)
	updateCounts(player, state, true)
	refreshTutorialMarker(player, state)
	return true, count
end

function MaterialService.Sell(player)
	local state = states[player]
	if not state or #state.CarriedRefinedIds == 0 then
		return false, 0, 0
	end
	local stats = refineryStats(player)
	local payout = 0
	local count = #state.CarriedRefinedIds
	for _, id in ipairs(state.CarriedRefinedIds) do
		local price = id == "Gold" and stats.GoldPrice or stats.BasicPrice
		if math.random() * 100 < stats.JackpotChance then price *= Config.JackpotMultiplier end
		payout += price
	end
	state.CarriedRefinedIds = {}
	player:SetAttribute("LastSale", payout)
	PlayerDataService.AddCredits(player, payout)
	PlayerDataService.SetTutorialStage(player, 10)
	updateCounts(player, state, true)
	refreshTutorialMarker(player, state)
	return true, count, payout
end

local function findPlatformTarget(lot)
	local platforms = lot:FindFirstChild("RollPlatforms")
	local first = platforms and platforms:FindFirstChild("RollPlatform1")
	return first and first:FindFirstChild("PlatformAnchor", true)
		or lot:FindFirstChild("PebblePlatform", true)
end

local function findLeverTarget(lot)
	local lever = lot:FindFirstChild("RollLeverModel")
	if lever then
		return lever:FindFirstChild("Thingy", true)
			or lever:FindFirstChildWhichIsA("BasePart", true)
	end
	return lot:FindFirstChild("RollLever", true)
end

local function buildInteractions(player, state, lot)
	local out = state.OutputCFrame.Position
	local anchor = lot:FindFirstChild("OrePickupAnchor", true)
	local collectPos = surfacePosition(anchor, Vector3.new(out.X, 0.25, out.Z))
	local collectPad = makePad(lot, "CollectionPad", collectPos, Color3.fromRGB(70, 235, 135))
	makeLabel(collectPad, "CollectionLabel", "PICK UP RAW STONES", Color3.fromRGB(100, 255, 160), Vector3.new(0, 2.5, 0))
	state.CollectPrompt = connectInteraction(player, collectPad, "CollectPrompt", "Collect", "Conveyor Output", function()
		MaterialService.Collect(player)
	end)
	state.CollectPad = collectPad

	local depAnchor = lot:FindFirstChild("RefineryDepositAnchor", true)
	local depositPos = surfacePosition(depAnchor, Vector3.new(state.LotOffsetX + 8, 0.25, -15))
	local depositPad = makePad(lot, "RefineryInputPad", depositPos, Color3.fromRGB(70, 185, 255))
	state.DepositPrompt = connectInteraction(player, depositPad, "DepositPrompt", "Insert", "Raw Stones", function()
		MaterialService.Deposit(player)
	end)
	state.DepositPad = depositPad

	local refPickup = lot:FindFirstChild("refined_pickup_pad", true)
	local refinedPos = surfacePosition(refPickup, Vector3.new(state.LotOffsetX + 17, 0.25, -16))
	local refinedPad = makePad(lot, "RefineryOutputPad", refinedPos, Color3.fromRGB(190, 105, 255))
	state.RefinedPrompt = connectInteraction(player, refinedPad, "CollectRefinedPrompt", "Collect", "Refined Stones", function()
		MaterialService.CollectRefined(player)
	end)
	state.RefinedCollectPad = refinedPad

	local sellAnchor = lot:FindFirstChild("booth_service_pad", true)
		or lot:FindFirstChild("sell_pad", true)
		or lot:FindFirstChild("sell_booth", true)
	local sellPos = surfacePosition(sellAnchor, Vector3.new(state.LotOffsetX + 31, 0.25, -27))
	local sellPad = makePad(lot, "SellPad", sellPos, Color3.fromRGB(255, 190, 55))
	makeLabel(sellPad, "SellLabel", "SELL REFINED STONES", Color3.fromRGB(255, 220, 90), Vector3.new(0, 2.5, 0))
	state.SellPrompt = connectInteraction(player, sellPad, "SellPrompt", "Sell", "Refined Stones", function()
		MaterialService.Sell(player)
	end)
	state.SellPad = sellPad

	local inspect = Instance.new("Part")
	inspect.Name = "ExtractorInspect"
	inspect.Size = Vector3.new(6, 0.35, 6)
	local exAnchor = lot:FindFirstChild("Extractor", true)
	local exFloor = lot:FindFirstChild("floor_slab", true) or lot:FindFirstChild("plot_base", true)
	if exFloor and exFloor:IsA("BasePart") then
		inspect.Position = surfacePosition(exFloor, Vector3.new(state.ExtractorInspectCFrame.X, 0.25, state.ExtractorInspectCFrame.Z))
	elseif exAnchor then
		local ecf = exAnchor:IsA("Model") and exAnchor:GetPivot() or exAnchor.CFrame
		inspect.Position = Vector3.new(ecf.Position.X, math.max(0.25, ecf.Position.Y), ecf.Position.Z + 12)
	else
		inspect.Position = Vector3.new(state.ExtractorInspectCFrame.X, 0.25, state.ExtractorInspectCFrame.Z)
	end
	inspect.Anchored = true
	inspect.Color = Color3.fromRGB(255, 155, 45)
	inspect.Material = Enum.Material.Neon
	inspect.Transparency = 0.12
	inspect.CanCollide = false
	inspect.CanTouch = true
	inspect.CanQuery = true
	inspect.Parent = lot
	makeLabel(inspect, "InspectLabel", "INSPECT EXTRACTOR", Color3.fromRGB(255, 205, 90), Vector3.new(0, 2.5, 0))
	state.InspectPrompt = connectInteraction(player, inspect, "InspectExtractorPrompt", "Inspect", "Extractor", function()
		PlayerDataService.SetTutorialStage(player, 2)
		updateCounts(player, state, true)
		refreshTutorialMarker(player, state)
	end)
	-- Only the prompt opens the window; walking over the pad must not.
	state.InspectPrompt.Triggered:Connect(function(triggeringPlayer)
		if triggeringPlayer == player and onInspect then
			onInspect(player, "Extractor", inspect)
		end
	end)
	state.ExtractorInspect = inspect
	state.LeverTarget = findLeverTarget(lot)
	state.PlatformTarget = findPlatformTarget(lot)
	state.InventoryTarget = lot:FindFirstChild("FactorySpawn")
end

local function updatePromptText(state)
	if state.CollectPrompt then
		state.CollectPrompt.ObjectText = string.format("Conveyor Output (%d/%d)", readyCount(state.Pile), Config.Extractor.ConveyorCapacity)
	end
	if state.DepositPrompt then
		state.DepositPrompt.ObjectText = string.format("Raw Stones (%d carried)", #state.CarriedIds)
	end
	if state.RefinedPrompt then
		state.RefinedPrompt.ObjectText = string.format("Refined Output (%d ready)", readyCount(state.Refined))
	end
	if state.SellPrompt then
		state.SellPrompt.ObjectText = string.format("Refined Stones (%d carried)", #state.CarriedRefinedIds)
	end
end

function MaterialService.Init(dataService, stateChangedCallback, inspectCallback)
	PlayerDataService = dataService
	onStateChanged = stateChangedCallback
	onInspect = inspectCallback
end

function MaterialService.Register(player, lotModel, lotIndex)
	local offsetX = (lotIndex - 1) * Config.LotSpacing
	local outputCF = CFrame.new(offsetX - 8, 4, -22)
	local inspectCF = CFrame.new(offsetX - 16, 4, -8)
	local extractor = lotModel:FindFirstChild("Extractor")
	if extractor then
		local deck = extractor:FindFirstChild("conv_deck", true)
		if deck then
			local half = deck.Size.X / 2
			outputCF = deck.CFrame * CFrame.new(-half + 0.8, deck.Size.Y / 2 + 0.7, 0)
		end
		local pickupAnchor = lotModel:FindFirstChild("OrePickupAnchor", true)
		if pickupAnchor and pickupAnchor:IsA("BasePart") then
			outputCF = pickupAnchor.CFrame * CFrame.new(0, pickupAnchor.Size.Y / 2 + 1.1, 0)
		end
		local boundsCF, boundsSize = extractor:GetBoundingBox()
		inspectCF = CFrame.new(boundsCF.Position + Vector3.new(0, math.max(2, boundsSize.Y * 0.15), boundsSize.Z * 0.75 + 4))
	end

	local state = {
		Player = player,
		LotModel = lotModel,
		LotOffsetX = offsetX,
		Pile = {},
		PileFirst = 1,
		RefinedFirst = 1,
		CarriedIds = {},
		Queue = {},
		Refined = {},
		CarriedRefinedIds = {},
		Clock = 0,
		RefineClock = 0,
		TutorialClock = 0,
		TutorialStageShown = 0,
		OutputCFrame = outputCF,
		ExtractorInspectCFrame = inspectCF,
		ForceNextMutation = false,
	}
	states[player] = state
	buildInteractions(player, state, lotModel)
	updateCounts(player, state, true)
	refreshTutorialMarker(player, state)
	return state
end

function MaterialService.OnEquipmentChanged(player)
	local state = states[player]
	local profile = PlayerDataService.Get(player)
	if state and profile and profile.StarterStoneEquipped and not profile.TutorialGoldProduced then
		state.ForceNextMutation = true
		state.Clock = extractorStats(player).Interval
		state.TutorialStageShown = 0
		refreshTutorialMarker(player, state)
	end
end

function MaterialService.ForceNextMutation(player)
	local state = states[player]
	if state then
		state.ForceNextMutation = true
	end
end

function MaterialService.GetPileCount(player)
	local state = states[player]
	return state and #state.Pile or 0
end

function MaterialService.DebugProduce(player, stoneId)
	local state = states[player]
	if not state then return false end
	emitRawStone(state, stoneId or "Basic")
	updateCounts(player, state, true)
	return true
end

function MaterialService.DebugState(player)
	local state = states[player]
	if not state then return nil end
	return {
		Pile = #state.Pile,
		Carried = #state.CarriedIds,
		Queue = #state.Queue,
		Refined = #state.Refined,
		CarriedRefined = #state.CarriedRefinedIds,
	}
end

function MaterialService.Clear(player)
	local state = states[player]
	if state then
		if state.TutorialMarker then state.TutorialMarker:Destroy() end
		player:SetAttribute("CarriedRaw", nil)
		player:SetAttribute("CarriedRefined", nil)
		states[player] = nil
	end
end

function MaterialService.Start()
	RunService.Heartbeat:Connect(function(dt)
		for player, state in pairs(states) do
			if player.Parent and state.LotModel and state.LotModel.Parent then
				state.Clock += dt
				local interval = extractorStats(player).Interval
				if state.Clock >= interval then
					state.Clock -= interval
					produce(player, state)
				end
				processRefinery(player, state, dt)
				state.TutorialClock += dt
				if state.TutorialClock >= 0.5 then
					state.TutorialClock = 0
					state.LotModel:SetAttribute("ExtractorRunning", canProduce(player, state))
					updatePromptText(state)
					refreshTutorialMarker(player, state)
				end
			end
		end
	end)
end

return MaterialService