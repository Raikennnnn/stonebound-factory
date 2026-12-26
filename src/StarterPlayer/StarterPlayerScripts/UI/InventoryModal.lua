-- Top-left INVENTORY panel, built on the uploaded panel artwork.
--
-- Layout fractions are taken from the reference mockup (1521x1021) so
-- the panel scales cleanly at any size.
--
-- Tabs:
--   Stones  -- backed by the server (real inventory, equip/unequip)
--   Pets / Potions -- VISUAL STUBS. No server data, no remotes, no buff
--   logic. They show empty boxes and an explicit status line rather
--   than fake items.

local Theme = require(script.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Assets = require(script.Parent:WaitForChild("Assets"))
local StateStore = require(script.Parent:WaitForChild("StateStore"))
local RemoteBridge = require(script.Parent:WaitForChild("RemoteBridge"))
local Modals = require(script.Parent:WaitForChild("Modals"))
local Notifications = require(script.Parent:WaitForChild("Notifications"))

local InventoryModal = {}

local TABS = {
	{ Id = "Stones", Order = 1 },
	{ Id = "Pets", Order = 2 },
	{ Id = "Potions", Order = 3 },
}

-- Mockup fractions.
local TAB_Y, TAB_H = 0.152, 0.083
local TAB_W = 0.301
local TAB_X = { 0.033, 0.355, 0.678 }
local GRID_X, GRID_Y = 0.127, 0.335
local CELL_W, CELL_H = 0.1065, 0.1587
local PAD_X, PAD_Y = 0.0237, 0.0353
local COLUMNS = 6

local root, grid, statusLabel
local tabButtons = {}
local currentTab = "Stones"
local built = false
local refreshBody

local function openStoneDetails(stone)
	local equipped = StateStore.Snapshot.Equipped or {}
	local equippedSlot, freeSlot, hasFree
	for slot = 1, 3 do
		if equipped[slot] == stone.Uid then equippedSlot = slot break end
	end
	for slot = 1, 3 do
		if not equipped[slot] then hasFree = true freeSlot = slot break end
	end
	Modals.OpenStoneDetails(stone, {
		EquippedSlot = equippedSlot,
		HasFreeSlot = hasFree,
		CanReplace = not hasFree,
	}, {
		OnClose = function() end,
		OnUnequip = function(slot)
			local r = RemoteBridge.RequestUnequip(slot)
			if r and r.Ok then
				Notifications.Push("Info", "Stone unequipped.")
				refreshBody()
			end
			return r
		end,
		OnEquip = function()
			local r = RemoteBridge.RequestEquip(stone.Uid, freeSlot or 1)
			if r and r.Ok then
				Notifications.Push("Success", "Stone equipped.")
				refreshBody()
			end
			return r
		end,
	})
end

-- Lets the hotbar open the same details pop-up.
InventoryModal.OpenDetails = openStoneDetails

local function clearGrid()
	for _, c in ipairs(grid:GetChildren()) do
		if not c:IsA("UIGridLayout") then
			c:Destroy()
		end
	end
end

-- One storage cell, drawn on the item_box_empty artwork.
local function buildCell(order, stone, isEquipped)
	local box = Instance.new("ImageButton")
	box.Name = stone and ("Stone_" .. stone.Uid) or ("Empty_" .. order)
	box.BackgroundTransparency = 1
	box.Image = Assets.Inv("ItemBox") or ""
	box.ScaleType = Enum.ScaleType.Fit
	box.AutoButtonColor = false
	box.LayoutOrder = order
	box.Parent = grid

	if not stone then
		return box
	end

	local rarity = Theme.RarityColor(stone.Rarity)

	-- Rarity wash so filled cells read apart from empty ones.
	local tint = Instance.new("Frame")
	tint.Size = UDim2.fromScale(0.76, 0.76)
	tint.Position = UDim2.fromScale(0.12, 0.10)
	tint.BackgroundColor3 = rarity
	tint.BackgroundTransparency = 0.72
	tint.BorderSizePixel = 0
	tint.Parent = box
	UIKit.Corner(tint, UDim.new(0, 8))

	UIKit.Label({
		Size = UDim2.fromScale(0.86, 0.26),
		Position = UDim2.fromScale(0.07, 0.14),
		Text = stone.Rarity,
		Color = rarity,
		Font = Theme.Fonts.Heading,
		TextSize = 8,
		AlignX = Enum.TextXAlignment.Center,
		Parent = box,
	})
	local nameLabel = UIKit.Label({
		Size = UDim2.fromScale(0.86, 0.42),
		Position = UDim2.fromScale(0.07, 0.40),
		Text = stone.Name,
		Font = Theme.Fonts.SubHeading,
		TextSize = 9,
		Wrapped = true,
		AlignX = Enum.TextXAlignment.Center,
		AlignY = Enum.TextYAlignment.Top,
		Parent = box,
	})
	nameLabel.TextScaled = true

	if isEquipped then
		local mark = UIKit.Label({
			Size = UDim2.fromScale(0.86, 0.18),
			Position = UDim2.fromScale(0.07, 0.78),
			Text = "EQUIPPED",
			Color = Theme.Colors.Success,
			Font = Theme.Fonts.Heading,
			TextSize = 8,
			AlignX = Enum.TextXAlignment.Center,
			Parent = box,
		})
		mark.TextScaled = true
		UIKit.Stroke(box, Theme.Colors.Success, 2, 0.2)
	end

	box.MouseButton1Click:Connect(function()
		openStoneDetails(stone)
	end)
	return box
end

function refreshBody()
	if not built then return end
	clearGrid()

	local minCells = COLUMNS * 3

	if currentTab == "Stones" then
		local inventory = StateStore.Snapshot.Inventory or {}
		local equipped = StateStore.Snapshot.Equipped or {}
		local equippedSet = {}
		for slot = 1, 3 do
			if equipped[slot] then equippedSet[equipped[slot]] = true end
		end

		for index, stone in ipairs(inventory) do
			buildCell(index, stone, equippedSet[stone.Uid])
		end
		for index = #inventory + 1, math.max(minCells, #inventory) do
			buildCell(index, nil, false)
		end

		if #inventory == 0 then
			statusLabel.Text = "No stones yet. Pull the red lever in your lot to find one."
		else
			statusLabel.Text = string.format("%d stone%s stored. Click one to equip or unequip.", #inventory, #inventory == 1 and "" or "s")
		end
	else
		for index = 1, minCells do
			buildCell(index, nil, false)
		end
		if currentTab == "Pets" then
			statusLabel.Text = "No items yet. Pets are not available yet."
		else
			statusLabel.Text = "No items yet. Potions are not available yet."
		end
	end
end

local function setTab(id)
	currentTab = id
	for _, tab in ipairs(TABS) do
		local button = tabButtons[tab.Id]
		if button then
			button.Image = Assets.Tab(tab.Id, tab.Id == id) or ""
		end
	end
	refreshBody()
end

function InventoryModal.Init(layer)
	root = Instance.new("ImageLabel")
	root.Name = "InventoryPanel"
	root.Size = UDim2.fromOffset(880, 590)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.BackgroundTransparency = 1
	root.Image = Assets.Inv("Panel") or ""
	root.ScaleType = Enum.ScaleType.Fit
	root.Visible = false
	root.ZIndex = 5
	root.Parent = layer

	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1521 / 1021
	ratio.Parent = root

	-- Close button (artwork), top-right.
	local close = Instance.new("ImageButton")
	close.Name = "Close"
	close.Size = UDim2.fromScale(0.062, 0.092)
	close.Position = UDim2.fromScale(0.912, 0.043)
	close.BackgroundTransparency = 1
	close.Image = Assets.Inv("Close") or ""
	close.ScaleType = Enum.ScaleType.Fit
	close.AutoButtonColor = false
	close.Parent = root
	close.MouseButton1Click:Connect(function()
		InventoryModal.Close()
	end)

	-- Tabs (labels are baked into the artwork).
	for _, tab in ipairs(TABS) do
		local button = Instance.new("ImageButton")
		button.Name = tab.Id
		button.Size = UDim2.fromScale(TAB_W, TAB_H)
		button.Position = UDim2.fromScale(TAB_X[tab.Order], TAB_Y)
		button.BackgroundTransparency = 1
		button.Image = Assets.Tab(tab.Id, false) or ""
		button.ScaleType = Enum.ScaleType.Fit
		button.AutoButtonColor = false
		button.Parent = root
		button.MouseButton1Click:Connect(function()
			setTab(tab.Id)
		end)
		tabButtons[tab.Id] = button
	end

	-- STORAGE heading plus its rule.
	local heading = UIKit.Label({
		Size = UDim2.fromScale(0.2, 0.05),
		Position = UDim2.fromScale(0.062, 0.268),
		Text = "STORAGE",
		Font = Theme.Fonts.Heading,
		TextSize = 14,
		Color = Theme.Colors.Accent,
		Parent = root,
	})
	heading.TextScaled = true

	local rule = Instance.new("Frame")
	rule.Size = UDim2.fromScale(0.69, 0.004)
	rule.Position = UDim2.fromScale(0.262, 0.292)
	rule.BackgroundColor3 = Theme.Colors.StrokeLight
	rule.BackgroundTransparency = 0.35
	rule.BorderSizePixel = 0
	rule.Parent = root

	-- Storage grid.
	grid = Instance.new("ScrollingFrame")
	grid.Name = "Grid"
	grid.Size = UDim2.fromScale(1 - GRID_X * 2 + 0.02, 0.56)
	grid.Position = UDim2.fromScale(GRID_X, GRID_Y)
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.ScrollBarThickness = 4
	grid.CanvasSize = UDim2.fromOffset(0, 0)
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.Parent = root

	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromScale(CELL_W / (1 - GRID_X * 2 + 0.02), CELL_H / 0.56)
	layout.CellPadding = UDim2.fromScale(PAD_X / (1 - GRID_X * 2 + 0.02), PAD_Y / 0.56)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	-- Status bar along the bottom.
	local statusBar = UIKit.Panel({
		Size = UDim2.fromScale(0.884, 0.058),
		Position = UDim2.fromScale(0.062, 0.918),
		Color = Theme.Colors.Panel,
		Transparency = 0.25,
		StrokeColor = Theme.Colors.StrokeLight,
		StrokeThickness = 1.5,
		Corner = UDim.new(0, 8),
		Parent = root,
	})
	statusLabel = UIKit.Label({
		Size = UDim2.fromScale(1, 1),
		Text = "No items yet.",
		Font = Theme.Fonts.SubHeading,
		TextSize = 10,
		Color = Theme.Colors.SubText,
		AlignX = Enum.TextXAlignment.Center,
		Parent = statusBar,
	})

	built = true
	setTab("Stones")
end

function InventoryModal.Open()
	if not built then return end
	root.Visible = true
	UIKit.PopIn(root)
	refreshBody()
end

function InventoryModal.Close()
	if root then root.Visible = false end
end

function InventoryModal.IsOpen()
	return root ~= nil and root.Visible
end

function InventoryModal.Refresh()
	if InventoryModal.IsOpen() then
		refreshBody()
	end
end

return InventoryModal
