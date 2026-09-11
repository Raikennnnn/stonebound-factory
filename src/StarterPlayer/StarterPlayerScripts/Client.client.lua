local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("StoneboundRemotes")
local Purchase = remotes:WaitForChild("Purchase")
local Skip = remotes:WaitForChild("Skip")
local Equip = remotes:WaitForChild("Equip")
local Upgrade = remotes:WaitForChild("Upgrade")
local UnlockPlatform = remotes:WaitForChild("UnlockPlatform")
local GetState = remotes:WaitForChild("GetState")
local StateUpdated = remotes:WaitForChild("StateUpdated")
local RollResult = remotes:WaitForChild("RollResult")

local state = { Inventory = {}, Equipped = {}, Platforms = {}, Credits = 0, Ore = 0, FactoryLevel = 1 }
local upgradeCost = 125
local pendingResult

local gui = Instance.new("ScreenGui")
gui.Name = "StoneboundUI"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function make(className, props, parent)
	local object = Instance.new(className)
	for key, value in pairs(props) do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local root = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
local header = make("Frame", { Size = UDim2.new(1, 0, 0, 62), BackgroundColor3 = Color3.fromRGB(25, 30, 38), BackgroundTransparency = 0.08, BorderSizePixel = 0 }, root)
make("TextLabel", { Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.fromOffset(20, 0), BackgroundTransparency = 1, Text = "STONEBOUND FACTORY", TextColor3 = Color3.fromRGB(255, 220, 125), Font = Enum.Font.GothamBlack, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left }, header)
local resources = make("TextLabel", { Size = UDim2.new(0.45, -20, 1, 0), Position = UDim2.new(0.55, 0, 0, 0), BackgroundTransparency = 1, TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right }, header)

local left = make("Frame", { Size = UDim2.new(0.29, 0, 0.47, 0), Position = UDim2.new(0.02, 0, 0.14, 0), BackgroundColor3 = Color3.fromRGB(35, 42, 53), BackgroundTransparency = 0.08, BorderSizePixel = 0 }, root)
make("TextLabel", { Size = UDim2.new(1, -30, 0, 45), Position = UDim2.fromOffset(15, 10), BackgroundTransparency = 1, Text = "Pebble Platform", TextColor3 = Color3.fromRGB(110, 220, 235), Font = Enum.Font.GothamBold, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left }, left)
make("TextLabel", { Size = UDim2.new(1, -30, 0, 40), Position = UDim2.fromOffset(15, 53), BackgroundTransparency = 1, Text = "Free pull • Common to Rare", TextColor3 = Color3.fromRGB(190, 200, 215), Font = Enum.Font.Gotham, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left }, left)
make("TextLabel", { Size = UDim2.new(1, -30, 0, 52), Position = UDim2.fromOffset(15, 100), BackgroundColor3 = Color3.fromRGB(55, 155, 170), Text = "PULL THE LEVER\nWalk to the red lever in your lot", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBlack, TextSize = 18, TextWrapped = true }, left)
local result = make("TextLabel", { Size = UDim2.new(1, -30, 0, 130), Position = UDim2.fromOffset(15, 165), BackgroundColor3 = Color3.fromRGB(45, 53, 67), Text = "Pull the lever to reveal a stone.", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.Gotham, TextSize = 17, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top }, left)
local buyButton = make("TextButton", { Size = UDim2.new(0.48, -10, 0, 44), Position = UDim2.fromOffset(15, 305), BackgroundColor3 = Color3.fromRGB(70, 175, 100), Text = "BUY", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 18 }, left)
local skipButton = make("TextButton", { Size = UDim2.new(0.48, -10, 0, 44), Position = UDim2.new(0.52, 0, 0, 305), BackgroundColor3 = Color3.fromRGB(100, 105, 115), Text = "SKIP", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 18 }, left)
local message = make("TextLabel", { Size = UDim2.new(1, -30, 0, 55), Position = UDim2.fromOffset(15, 360), BackgroundTransparency = 1, Text = "", TextColor3 = Color3.fromRGB(255, 220, 125), Font = Enum.Font.Gotham, TextSize = 16, TextWrapped = true }, left)

local right = make("Frame", { Size = UDim2.new(0.28, 0, 0.62, 0), Position = UDim2.new(0.70, 0, 0.14, 0), BackgroundColor3 = Color3.fromRGB(35, 42, 53), BackgroundTransparency = 0.08, BorderSizePixel = 0 }, root)
make("TextLabel", { Size = UDim2.new(1, -30, 0, 42), Position = UDim2.fromOffset(15, 10), BackgroundTransparency = 1, Text = "Factory Floor", TextColor3 = Color3.fromRGB(255, 220, 125), Font = Enum.Font.GothamBold, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left }, right)
local machines = make("TextLabel", { Size = UDim2.new(1, -30, 0, 60), Position = UDim2.fromOffset(15, 52), BackgroundColor3 = Color3.fromRGB(45, 53, 67), Text = "EXTRACTOR\nProducing Ore...\nREFINERY\nConverting Ore into Credits...", TextColor3 = Color3.fromRGB(190, 220, 235), Font = Enum.Font.Gotham, TextSize = 16, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top }, right)
make("TextLabel", { Size = UDim2.new(1, -30, 0, 35), Position = UDim2.fromOffset(15, 122), BackgroundTransparency = 1, Text = "Equipped Stones (3 slots)", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left }, right)
local equippedText = make("TextLabel", { Size = UDim2.new(1, -30, 0, 38), Position = UDim2.fromOffset(15, 145), BackgroundColor3 = Color3.fromRGB(45, 53, 67), Text = "Slot 1: Empty    Slot 2: Empty    Slot 3: Empty", TextColor3 = Color3.fromRGB(180, 225, 235), Font = Enum.Font.Gotham, TextSize = 13, TextWrapped = true }, right)
local inventory = make("ScrollingFrame", { Size = UDim2.new(1, -30, 0, 170), Position = UDim2.fromOffset(15, 190), BackgroundColor3 = Color3.fromRGB(45, 53, 67), BorderSizePixel = 0, CanvasSize = UDim2.fromOffset(0, 0), ScrollBarThickness = 8 }, right)
local inventoryLayout = make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, inventory)
local upgradeButton = make("TextButton", { Size = UDim2.new(1, -30, 0, 48), Position = UDim2.fromOffset(15, 375), BackgroundColor3 = Color3.fromRGB(125, 85, 200), Text = "OPEN UPGRADE GUI", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 18 }, right)
local levelText = make("TextLabel", { Size = UDim2.new(1, -30, 0, 32), Position = UDim2.fromOffset(15, 430), BackgroundTransparency = 1, TextColor3 = Color3.fromRGB(200, 205, 215), Font = Enum.Font.Gotham, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left }, right)

local upgradePanel = make("Frame", { Size = UDim2.new(0.58, 0, 0.74, 0), Position = UDim2.new(0.21, 0, 0.13, 0), BackgroundColor3 = Color3.fromRGB(27, 33, 43), BorderColor3 = Color3.fromRGB(255, 220, 125), BorderSizePixel = 2, Visible = false }, root)
make("TextLabel", { Size = UDim2.new(1, -70, 0, 48), Position = UDim2.fromOffset(20, 10), BackgroundTransparency = 1, Text = "FACTORY UPGRADES", TextColor3 = Color3.fromRGB(255, 220, 125), Font = Enum.Font.GothamBlack, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left }, upgradePanel)
local closeUpgrades = make("TextButton", { Size = UDim2.fromOffset(42, 38), Position = UDim2.new(1, -55, 0, 12), BackgroundColor3 = Color3.fromRGB(100, 105, 115), Text = "X", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 20 }, upgradePanel)
local factoryUpgradeButton = make("TextButton", { Size = UDim2.new(1, -40, 0, 48), Position = UDim2.fromOffset(20, 65), BackgroundColor3 = Color3.fromRGB(125, 85, 200), Text = "UPGRADE FACTORY", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 18 }, upgradePanel)
local platformList = make("ScrollingFrame", { Size = UDim2.new(1, -40, 1, -130), Position = UDim2.fromOffset(20, 125), BackgroundColor3 = Color3.fromRGB(45, 53, 67), BorderSizePixel = 0, CanvasSize = UDim2.fromOffset(0, 0), ScrollBarThickness = 8 }, upgradePanel)
local platformLayout = make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, platformList)

local function traitText(traits)
	local names = {}
	for _, trait in ipairs(traits or {}) do
		table.insert(names, trait.Text)
	end
	return table.concat(names, " • ")
end

local function renderInventory()
	for _, child in ipairs(inventory:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for index, stone in ipairs(state.Inventory or {}) do
		local row = make("Frame", { Size = UDim2.new(1, -12, 0, 54), BackgroundColor3 = Color3.fromRGB(58, 68, 83), LayoutOrder = index }, inventory)
		make("TextLabel", { Size = UDim2.new(0.62, 0, 1, 0), BackgroundTransparency = 1, Text = string.format("%s [%s]\n%s", stone.Name, stone.Rarity, traitText(stone.Traits)), TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.Gotham, TextSize = 13, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left }, row)
		local equip = make("TextButton", { Size = UDim2.new(0.34, 0, 0.72, 0), Position = UDim2.new(0.65, 0, 0.14, 0), BackgroundColor3 = Color3.fromRGB(55, 155, 170), Text = "EQUIP", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 13 }, row)
		equip.Activated:Connect(function()
			local slot = 1
			for i = 1, 3 do
				if not state.Equipped[i] then
					slot = i
					break
				end
			end
			local response = Equip:InvokeServer(stone.Uid, slot)
			message.Text = response.Message or ""
		end)
	end
	inventory.CanvasSize = UDim2.fromOffset(0, math.max(0, #state.Inventory * 60))
end

local renderState

local function renderPlatforms()
	for _, child in ipairs(platformList:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for index, platform in ipairs(state.Platforms or {}) do
		local row = make("Frame", { Size = UDim2.new(1, -12, 0, 64), BackgroundColor3 = platform.Unlocked and Color3.fromRGB(52, 105, 75) or Color3.fromRGB(58, 68, 83), LayoutOrder = index }, platformList)
		local status = platform.Unlocked and "UNLOCKED" or string.format("%d Credits • Level %d", platform.UnlockCost, platform.RequiredLevel)
		make("TextLabel", { Size = UDim2.new(0.62, 0, 1, 0), BackgroundTransparency = 1, Text = string.format("%s\n%s", platform.Name, platform.Description), TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.Gotham, TextSize = 14, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left }, row)
		local unlock = make("TextButton", { Size = UDim2.new(0.34, 0, 0.72, 0), Position = UDim2.new(0.65, 0, 0.14, 0), BackgroundColor3 = platform.Unlocked and Color3.fromRGB(70, 175, 100) or Color3.fromRGB(55, 155, 170), Text = status, TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 12, TextWrapped = true, Active = not platform.Unlocked, AutoButtonColor = not platform.Unlocked }, row)
		if not platform.Unlocked then
			unlock.Activated:Connect(function()
				local response = UnlockPlatform:InvokeServer(platform.Id)
				message.Text = response.Message or ""
				local current = GetState:InvokeServer()
				renderState(current.Snapshot, current.UpgradeCost, current.Platforms)
			end)
		end
	end
	platformList.CanvasSize = UDim2.fromOffset(0, math.max(0, #state.Platforms * 72))
end

function renderState(snapshot, cost, platforms)
	if snapshot then
		state = snapshot
	end
	if cost then
		upgradeCost = cost
	end
	if platforms then
		state.Platforms = platforms
	end
	resources.Text = string.format("Credits: %d    Ore: %d    Shards: %d", state.Credits or 0, state.Ore or 0, state.Shards or 0)
	levelText.Text = string.format("Factory Level %d • Next upgrade: %d Credits", state.FactoryLevel or 1, upgradeCost)
	local slots = {}
	for index = 1, 3 do
		local uid = state.Equipped and state.Equipped[index]
		local equippedStone
		for _, stone in ipairs(state.Inventory or {}) do
			if stone.Uid == uid then
				equippedStone = stone
				break
			end
		end
		slots[index] = string.format("Slot %d: %s", index, equippedStone and equippedStone.Name or "Empty")
	end
	equippedText.Text = table.concat(slots, "    ")
	renderInventory()
	renderPlatforms()
end

local function showResponse(response)
	message.Text = response and response.Message or ""
	if response and response.Result then
		pendingResult = response.Result
		result.Text = string.format("%s [%s]\nTraits: %s\nPrice: %d Credits", pendingResult.Name, pendingResult.Rarity, traitText(pendingResult.Traits), pendingResult.Price)
	elseif response and response.Ok and not response.Result then
		pendingResult = nil
		result.Text = "Roll to reveal a stone."
	end
end

RollResult.OnClientEvent:Connect(showResponse)

buyButton.Activated:Connect(function()
	if pendingResult then
		showResponse(Purchase:InvokeServer())
		local response = GetState:InvokeServer()
		renderState(response.Snapshot, response.UpgradeCost, response.Platforms)
	else
		message.Text = "Roll a stone before buying."
	end
end)

skipButton.Activated:Connect(function()
	showResponse(Skip:InvokeServer())
	pendingResult = nil
	result.Text = "Roll to reveal a stone."
end)

upgradeButton.Activated:Connect(function()
	upgradePanel.Visible = true
end)

closeUpgrades.Activated:Connect(function()
	upgradePanel.Visible = false
end)

factoryUpgradeButton.Activated:Connect(function()
	showResponse(Upgrade:InvokeServer())
	local response = GetState:InvokeServer()
	renderState(response.Snapshot, response.UpgradeCost, response.Platforms)
end)

StateUpdated.OnClientEvent:Connect(function(snapshot, cost, platforms)
	renderState(snapshot, cost, platforms)
end)

local initial = GetState:InvokeServer()
renderState(initial.Snapshot, initial.UpgradeCost, initial.Platforms)
