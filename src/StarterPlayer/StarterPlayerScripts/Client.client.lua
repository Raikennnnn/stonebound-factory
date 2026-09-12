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

local state = {
	Credits = 0,
	Ore = 0,
	Shards = 0,
	FactoryLevel = 1,
	Inventory = {},
	Equipped = {},
	Platforms = {},
}
local upgradeCost = 125
local pendingResult
local activePanel
local message
local renderState

local COLORS = {
	Background = Color3.fromRGB(24, 31, 48),
	Panel = Color3.fromRGB(24, 35, 62),
	PanelSoft = Color3.fromRGB(35, 48, 78),
	Text = Color3.fromRGB(245, 248, 255),
	Muted = Color3.fromRGB(175, 193, 222),
	Gold = Color3.fromRGB(255, 205, 62),
	Cyan = Color3.fromRGB(60, 215, 245),
	Purple = Color3.fromRGB(170, 90, 255),
	Green = Color3.fromRGB(65, 220, 125),
	Pink = Color3.fromRGB(244, 75, 213),
}

local gui = Instance.new("ScreenGui")
gui.Name = "StoneboundUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10
gui.Parent = player:WaitForChild("PlayerGui")

local function make(className, props, parent)
	local object = Instance.new(className)
	for key, value in pairs(props) do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local function decorate(object, borderColor)
	make("UICorner", { CornerRadius = UDim.new(0, 14) }, object)
	make("UIStroke", { Color = borderColor or COLORS.Cyan, Thickness = 2, Transparency = 0.12 }, object)
end

local root = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)

local header = make("Frame", { Size = UDim2.new(1, 0, 0, 68), BackgroundColor3 = COLORS.Background, BackgroundTransparency = 0.08, BorderSizePixel = 0 }, root)
local brand = make("TextLabel", { Size = UDim2.new(0.28, 0, 1, 0), Position = UDim2.fromOffset(24, 0), BackgroundTransparency = 1, Text = "STONEBOUND FACTORY", TextColor3 = COLORS.Gold, Font = Enum.Font.GothamBlack, TextSize = 21, TextXAlignment = Enum.TextXAlignment.Left }, header)
make("TextLabel", { Size = UDim2.new(0.22, 0, 1, 0), Position = UDim2.new(0.28, 0, 0, 0), BackgroundTransparency = 1, Text = "ROLL • POWER • BUILD", TextColor3 = COLORS.Muted, Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left }, header)
local resources = make("TextLabel", { Size = UDim2.new(0.48, -24, 1, 0), Position = UDim2.new(0.52, 0, 0, 0), BackgroundTransparency = 1, TextColor3 = COLORS.Text, Font = Enum.Font.GothamBold, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Right }, header)

local nav = make("Frame", { Size = UDim2.fromOffset(98, 350), Position = UDim2.fromOffset(14, 86), BackgroundTransparency = 1 }, root)
local navLayout = make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, nav)

local function navButton(text, color)
	local button = make("TextButton", { Size = UDim2.fromOffset(98, 62), BackgroundColor3 = COLORS.Panel, BackgroundTransparency = 0.08, Text = text, TextColor3 = COLORS.Text, Font = Enum.Font.GothamBlack, TextSize = 14, TextWrapped = true, AutoButtonColor = true }, nav)
	decorate(button, color)
	return button
end

local rollNav = navButton("↻\nROLL", COLORS.Cyan)
local stonesNav = navButton("◆\nSTONES", Color3.fromRGB(125, 175, 255))
local factoryNav = navButton("⚙\nFACTORY", COLORS.Gold)
local upgradesNav = navButton("↑\nUPGRADES", COLORS.Purple)
local indexNav = navButton("▤\nINDEX", COLORS.Pink)

local hint = make("TextLabel", { Size = UDim2.fromOffset(320, 30), Position = UDim2.fromOffset(122, 82), BackgroundColor3 = COLORS.Background, BackgroundTransparency = 0.18, Text = "Walk to the red lever and pull it to roll", TextColor3 = COLORS.Muted, Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left }, root)
decorate(hint, Color3.fromRGB(75, 120, 170))

local function makePanel(title, size, position, accent)
	local panel = make("Frame", { Size = size, Position = position, BackgroundColor3 = COLORS.Panel, BackgroundTransparency = 0.06, BorderSizePixel = 0, Visible = false }, root)
	decorate(panel, accent)
	make("TextLabel", { Size = UDim2.new(1, -70, 0, 42), Position = UDim2.fromOffset(18, 10), BackgroundTransparency = 1, Text = title, TextColor3 = accent, Font = Enum.Font.GothamBlack, TextSize = 21, TextXAlignment = Enum.TextXAlignment.Left }, panel)
	local close = make("TextButton", { Size = UDim2.fromOffset(34, 34), Position = UDim2.new(1, -48, 0, 12), BackgroundColor3 = COLORS.PanelSoft, Text = "×", TextColor3 = COLORS.Text, Font = Enum.Font.GothamBold, TextSize = 24 }, panel)
	decorate(close, accent)
	close.Activated:Connect(function()
		panel.Visible = false
		if activePanel == panel then
			activePanel = nil
		end
	end)
	return panel
end

local rollPanel = makePanel("PEBBLE PLATFORM", UDim2.fromOffset(365, 322), UDim2.fromOffset(122, 122), COLORS.Cyan)
make("TextLabel", { Size = UDim2.new(1, -36, 0, 24), Position = UDim2.fromOffset(18, 52), BackgroundTransparency = 1, Text = "Common → Rare stones • Free pull", TextColor3 = COLORS.Muted, Font = Enum.Font.Gotham, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left }, rollPanel)
local leverCard = make("TextLabel", { Size = UDim2.new(1, -36, 0, 52), Position = UDim2.fromOffset(18, 80), BackgroundColor3 = COLORS.Pink, Text = "PULL THE RED LEVER\nWalk to the lever in your lot", TextColor3 = COLORS.Text, Font = Enum.Font.GothamBlack, TextSize = 16, TextWrapped = true }, rollPanel)
decorate(leverCard, COLORS.Gold)
local result = make("TextLabel", { Size = UDim2.new(1, -36, 0, 92), Position = UDim2.fromOffset(18, 143), BackgroundColor3 = COLORS.PanelSoft, Text = "Pull the lever to reveal a stone.", TextColor3 = COLORS.Text, Font = Enum.Font.GothamBold, TextSize = 16, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top }, rollPanel)
decorate(result, Color3.fromRGB(75, 120, 170))
local buyButton = make("TextButton", { Size = UDim2.new(0.48, -12, 0, 40), Position = UDim2.fromOffset(18, 246), BackgroundColor3 = COLORS.Green, Text = "BUY", TextColor3 = COLORS.Text, Font = Enum.Font.GothamBlack, TextSize = 16 }, rollPanel)
decorate(buyButton, COLORS.Green)
local skipButton = make("TextButton", { Size = UDim2.new(0.48, -12, 0, 40), Position = UDim2.new(0.52, 0, 0, 246), BackgroundColor3 = Color3.fromRGB(86, 98, 122), Text = "SKIP", TextColor3 = COLORS.Text, Font = Enum.Font.GothamBlack, TextSize = 16 }, rollPanel)
decorate(skipButton, Color3.fromRGB(125, 140, 170))

local stonesPanel = makePanel("STONES", UDim2.fromOffset(365, 515), UDim2.fromOffset(122, 122), Color3.fromRGB(125, 175, 255))
make("TextLabel", { Size = UDim2.new(1, -36, 0, 24), Position = UDim2.fromOffset(18, 52), BackgroundTransparency = 1, Text = "Equipped stones", TextColor3 = COLORS.Muted, Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left }, stonesPanel)
local equippedText = make("TextLabel", { Size = UDim2.new(1, -36, 0, 48), Position = UDim2.fromOffset(18, 78), BackgroundColor3 = COLORS.PanelSoft, Text = "Slot 1: Empty    Slot 2: Empty    Slot 3: Empty", TextColor3 = COLORS.Cyan, Font = Enum.Font.GothamBold, TextSize = 13, TextWrapped = true }, stonesPanel)
decorate(equippedText, Color3.fromRGB(75, 120, 170))
make("TextLabel", { Size = UDim2.new(1, -36, 0, 24), Position = UDim2.fromOffset(18, 136), BackgroundTransparency = 1, Text = "Inventory", TextColor3 = COLORS.Muted, Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left }, stonesPanel)
local inventory = make("ScrollingFrame", { Size = UDim2.new(1, -36, 0, 340), Position = UDim2.fromOffset(18, 166), BackgroundColor3 = COLORS.PanelSoft, BorderSizePixel = 0, CanvasSize = UDim2.fromOffset(0, 0), ScrollBarThickness = 6 }, stonesPanel)
local inventoryLayout = make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, inventory)

local factoryPanel = makePanel("FACTORY", UDim2.fromOffset(365, 310), UDim2.fromOffset(122, 122), COLORS.Gold)
local machineStatus = make("TextLabel", { Size = UDim2.new(1, -36, 0, 108), Position = UDim2.fromOffset(18, 58), BackgroundColor3 = COLORS.PanelSoft, Text = "EXTRACTOR\nProducing Ore...\n\nREFINERY\nConverting Ore into Credits...", TextColor3 = COLORS.Cyan, Font = Enum.Font.GothamBold, TextSize = 15, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top }, factoryPanel)
decorate(machineStatus, Color3.fromRGB(75, 120, 170))
local traitStatus = make("TextLabel", { Size = UDim2.new(1, -36, 0, 62), Position = UDim2.fromOffset(18, 180), BackgroundTransparency = 1, Text = "Profit: +0%    Luck: +0%    Yield: +0%", TextColor3 = COLORS.Muted, Font = Enum.Font.GothamBold, TextSize = 14, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left }, factoryPanel)

local upgradePanel = makePanel("FACTORY UPGRADES", UDim2.fromOffset(475, 560), UDim2.new(0.5, -237, 0.13, 0), COLORS.Purple)
local factoryUpgradeButton = make("TextButton", { Size = UDim2.new(1, -36, 0, 46), Position = UDim2.fromOffset(18, 58), BackgroundColor3 = COLORS.Purple, Text = "UPGRADE FACTORY", TextColor3 = COLORS.Text, Font = Enum.Font.GothamBlack, TextSize = 17 }, upgradePanel)
decorate(factoryUpgradeButton, COLORS.Purple)
local levelText = make("TextLabel", { Size = UDim2.new(1, -36, 0, 28), Position = UDim2.fromOffset(18, 108), BackgroundTransparency = 1, Text = "Factory Level 1", TextColor3 = COLORS.Muted, Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left }, upgradePanel)
make("TextLabel", { Size = UDim2.new(1, -36, 0, 24), Position = UDim2.fromOffset(18, 140), BackgroundTransparency = 1, Text = "Roll platforms", TextColor3 = COLORS.Gold, Font = Enum.Font.GothamBlack, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left }, upgradePanel)
local platformList = make("ScrollingFrame", { Size = UDim2.new(1, -36, 1, -176), Position = UDim2.fromOffset(18, 170), BackgroundColor3 = COLORS.PanelSoft, BorderSizePixel = 0, CanvasSize = UDim2.fromOffset(0, 0), ScrollBarThickness = 6 }, upgradePanel)
local platformLayout = make("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }, platformList)

local indexPanel = makePanel("STONE INDEX", UDim2.fromOffset(365, 220), UDim2.fromOffset(122, 122), COLORS.Pink)
make("TextLabel", { Size = UDim2.new(1, -36, 0, 110), Position = UDim2.fromOffset(18, 62), BackgroundColor3 = COLORS.PanelSoft, Text = "Pebble discoveries\n\nRiver Pebble • Iron Nodule\nGlowstone • Moss Agate\nBlue Quartz\n\nMore discoveries coming with future platforms.", TextColor3 = COLORS.Text, Font = Enum.Font.Gotham, TextSize = 14, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top }, indexPanel)

local panels = {
	Roll = rollPanel,
	Stones = stonesPanel,
	Factory = factoryPanel,
	Upgrades = upgradePanel,
	Index = indexPanel,
}

local function openPanel(name)
	local panel = panels[name]
	if not panel then
		return
	end
	if activePanel == panel and panel.Visible then
		panel.Visible = false
		activePanel = nil
		return
	end
	for _, other in pairs(panels) do
		other.Visible = false
	end
	panel.Visible = true
	activePanel = panel
end

local function traitText(traits)
	local names = {}
	for _, trait in ipairs(traits or {}) do
		table.insert(names, trait.Text)
	end
	return table.concat(names, " • ")
end

local function findStone(uid)
	for _, stone in ipairs(state.Inventory or {}) do
		if stone.Uid == uid then
			return stone
		end
	end
	return nil
end

local function renderInventory()
	for _, child in ipairs(inventory:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for index, stone in ipairs(state.Inventory or {}) do
		local row = make("Frame", { Size = UDim2.new(1, -12, 0, 58), BackgroundColor3 = COLORS.Background, LayoutOrder = index }, inventory)
		decorate(row, Color3.fromRGB(75, 120, 170))
		make("TextLabel", { Size = UDim2.new(0.62, 0, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1, Text = string.format("%s [%s]\n%s", stone.Name, stone.Rarity, traitText(stone.Traits)), TextColor3 = COLORS.Text, Font = Enum.Font.Gotham, TextSize = 12, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left }, row)
		local equip = make("TextButton", { Size = UDim2.new(0.3, 0, 0.68, 0), Position = UDim2.new(0.67, 0, 0.16, 0), BackgroundColor3 = COLORS.Cyan, Text = "EQUIP", TextColor3 = COLORS.Background, Font = Enum.Font.GothamBlack, TextSize = 12 }, row)
		decorate(equip, COLORS.Cyan)
		equip.Activated:Connect(function()
			local slot = 1
			for slotIndex = 1, 3 do
				if not state.Equipped[slotIndex] then
					slot = slotIndex
					break
				end
			end
			local response = Equip:InvokeServer(stone.Uid, slot)
			message.Text = response.Message or ""
			local current = GetState:InvokeServer()
			renderState(current.Snapshot, current.UpgradeCost, current.Platforms)
		end)
	end
	inventory.CanvasSize = UDim2.fromOffset(0, math.max(0, #state.Inventory * 64))
end

local function renderPlatforms()
	for _, child in ipairs(platformList:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for index, platform in ipairs(state.Platforms or {}) do
		local row = make("Frame", { Size = UDim2.new(1, -12, 0, 68), BackgroundColor3 = platform.Unlocked and Color3.fromRGB(45, 100, 75) or COLORS.Background, LayoutOrder = index }, platformList)
		decorate(row, platform.Unlocked and COLORS.Green or Color3.fromRGB(75, 120, 170))
		make("TextLabel", { Size = UDim2.new(0.6, 0, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1, Text = string.format("%s\n%s", platform.Name, platform.Description), TextColor3 = COLORS.Text, Font = Enum.Font.Gotham, TextSize = 13, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left }, row)
		local status = platform.Unlocked and "UNLOCKED" or string.format("%d Credits\nLevel %d", platform.UnlockCost, platform.RequiredLevel)
		local unlock = make("TextButton", { Size = UDim2.new(0.32, 0, 0.72, 0), Position = UDim2.new(0.65, 0, 0.14, 0), BackgroundColor3 = platform.Unlocked and COLORS.Green or COLORS.Purple, Text = status, TextColor3 = COLORS.Text, Font = Enum.Font.GothamBlack, TextSize = 11, TextWrapped = true, Active = not platform.Unlocked, AutoButtonColor = not platform.Unlocked }, row)
		decorate(unlock, platform.Unlocked and COLORS.Green or COLORS.Purple)
		if not platform.Unlocked then
			unlock.Activated:Connect(function()
				local response = UnlockPlatform:InvokeServer(platform.Id)
				message.Text = response.Message or ""
				local current = GetState:InvokeServer()
				renderState(current.Snapshot, current.UpgradeCost, current.Platforms)
			end)
		end
	end
	platformList.CanvasSize = UDim2.fromOffset(0, math.max(0, #state.Platforms * 75))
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
	resources.Text = string.format("◆ %d Credits     ◇ %d Ore     ◆ %d Shards", state.Credits or 0, state.Ore or 0, state.Shards or 0)
	levelText.Text = string.format("Factory Level %d  •  Next upgrade: %d Credits", state.FactoryLevel or 1, upgradeCost)

	local slots = {}
	local totals = { Profit = 0, Luck = 0, Yield = 0 }
	for index = 1, 3 do
		local stone = findStone(state.Equipped and state.Equipped[index])
		slots[index] = string.format("Slot %d: %s", index, stone and stone.Name or "Empty")
		if stone then
			for _, trait in ipairs(stone.Traits or {}) do
				if totals[trait.Name] then
					totals[trait.Name] += trait.Value
				end
			end
		end
	end
	equippedText.Text = table.concat(slots, "    ")
	traitStatus.Text = string.format("Profit: +%d%%    Luck: +%d%%    Yield: +%d%%", totals.Profit, totals.Luck, totals.Yield)
	renderInventory()
	renderPlatforms()
end

message = make("TextLabel", { Size = UDim2.fromOffset(350, 30), Position = UDim2.fromOffset(122, 455), BackgroundTransparency = 1, Text = "", TextColor3 = COLORS.Gold, Font = Enum.Font.GothamBold, TextSize = 13, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left }, root)

local function showResponse(response)
	message.Text = response and response.Message or ""
	if response and response.Result then
		pendingResult = response.Result
		result.Text = string.format("%s [%s]\nTraits: %s\nPrice: %d Credits", pendingResult.Name, pendingResult.Rarity, traitText(pendingResult.Traits), pendingResult.Price)
		openPanel("Roll")
	elseif response and response.Ok then
		pendingResult = nil
		result.Text = "Pull the lever to reveal another stone."
	end
end

local function refresh()
	local current = GetState:InvokeServer()
	renderState(current.Snapshot, current.UpgradeCost, current.Platforms)
end

rollNav.Activated:Connect(function()
	openPanel("Roll")
end)
stonesNav.Activated:Connect(function()
	openPanel("Stones")
end)
factoryNav.Activated:Connect(function()
	openPanel("Factory")
end)
upgradesNav.Activated:Connect(function()
	openPanel("Upgrades")
end)
indexNav.Activated:Connect(function()
	openPanel("Index")
end)

buyButton.Activated:Connect(function()
	if not pendingResult then
		message.Text = "Pull the lever before buying."
		return
	end
	showResponse(Purchase:InvokeServer())
	refresh()
end)

skipButton.Activated:Connect(function()
	showResponse(Skip:InvokeServer())
	pendingResult = nil
	result.Text = "Pull the lever to reveal another stone."
end)

factoryUpgradeButton.Activated:Connect(function()
	showResponse(Upgrade:InvokeServer())
	refresh()
end)

RollResult.OnClientEvent:Connect(showResponse)

StateUpdated.OnClientEvent:Connect(function(snapshot, cost, platforms)
	renderState(snapshot, cost, platforms)
end)

local initial = GetState:InvokeServer()
renderState(initial.Snapshot, initial.UpgradeCost, initial.Platforms)
