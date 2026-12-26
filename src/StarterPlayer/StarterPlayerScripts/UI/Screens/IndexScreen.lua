local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))
local Components = require(script.Parent.Parent:WaitForChild("Components"))
local StateStore = require(script.Parent.Parent:WaitForChild("StateStore"))
local Modals = require(script.Parent.Parent:WaitForChild("Modals"))

local IndexScreen = {}
local RARITY_NAMES = { "Common", "Rare", "Epic", "Legendary" }

-- The server does not track discovery; this approximates it from stones
-- seen in the inventory this session.
local function isDiscovered(stoneId)
	return StateStore.Discovered[stoneId] == true
end

local function openDefinitionDetails(definition)
	if not isDiscovered(definition.Id) then
		return
	end
	local owned
	for _, stone in ipairs(StateStore.Snapshot.Inventory or {}) do
		if stone.Id == definition.Id then
			owned = stone
			break
		end
	end
	if not owned then
		return
	end
	local equipped = StateStore.Snapshot.Equipped or {}
	local equippedSlot
	for slot = 1, 3 do
		if equipped[slot] == owned.Uid then
			equippedSlot = slot
			break
		end
	end
	Modals.OpenStoneDetails(owned, { EquippedSlot = equippedSlot }, {
		OnClose = function() end,
		OnUnequip = function()
			return { Ok = false, Message = "Manage equip slots from the Stones screen." }
		end,
		OnEquip = function()
			return { Ok = false, Message = "Manage equip slots from the Stones screen." }
		end,
	})
end

function IndexScreen.New(parent)
	local root = UIKit.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	root.Parent = parent

	local layout = UIKit.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	layout.Parent = root
	UIKit.ListLayout(layout, Enum.FillDirection.Vertical, 12)

	local header = UIKit.Panel({
		Size = UDim2.new(1, 0, 0, 60),
		Color = Theme.Colors.Panel,
		LayoutOrder = 1,
		Parent = layout,
	})
	UIKit.Padding(header, 14)
	UIKit.Label({
		Size = UDim2.new(0.5, 0, 1, 0),
		Text = "STONE INDEX",
		Font = Theme.Fonts.Heading,
		TextSize = 13,
		Color = Theme.Colors.AccentAlt,
		Parent = header,
	})
	local progressLabel = UIKit.Label({
		Size = UDim2.new(0.5, 0, 1, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Text = "0 / 0 discovered (0%)",
		AlignX = Enum.TextXAlignment.Right,
		Color = Theme.Colors.SubText,
		TextSize = 10,
		Parent = header,
	})

	local chipsRow = UIKit.Panel({
		Size = UDim2.new(1, 0, 0, 46),
		Color = Theme.Colors.Panel,
		LayoutOrder = 2,
		Parent = layout,
	})
	UIKit.Padding(chipsRow, 8)
	local chipsHolder = UIKit.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	chipsHolder.Parent = chipsRow
	UIKit.ListLayout(chipsHolder, Enum.FillDirection.Horizontal, 6)

	local activeRarities = {}
	local refreshGrid

	for _, name in ipairs(RARITY_NAMES) do
		local chip = Components.FilterChip(name, Theme.RarityColor(name), function(active)
			activeRarities[name] = active or nil
			refreshGrid()
		end)
		chip.Parent = chipsHolder
	end

	local gridPanel = UIKit.Panel({
		Size = UDim2.new(1, 0, 1, -118),
		Color = Theme.Colors.Panel,
		LayoutOrder = 3,
		Parent = layout,
	})
	local scroller = UIKit.New("ScrollingFrame", {
		Size = UDim2.new(1, -20, 1, -20),
		Position = UDim2.fromOffset(10, 10),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.fromOffset(0, 0),
	})
	scroller.Parent = gridPanel
	UIKit.GridLayout(scroller, UDim2.fromOffset(140, 120), 10)

	local function buildCard(definition, layoutOrder)
		local discovered = isDiscovered(definition.Id)
		local rarityColor = discovered and Theme.RarityColor(definition.Rarity) or Theme.Colors.Disabled

		local card = UIKit.Button({
			Size = UDim2.fromScale(1, 1),
			Color = Theme.Colors.PanelAlt,
			StrokeColor = rarityColor,
			Text = "",
			Corner = Theme.CornerSmall,
			LayoutOrder = layoutOrder,
		})
		card.AutoButtonColor = false
		card.Parent = scroller

		UIKit.Padding(card, 10)
		UIKit.Label({
			Size = UDim2.new(1, 0, 0, 48),
			Text = discovered and "◆" or "?",
			TextSize = 21,
			Color = rarityColor,
			AlignX = Enum.TextXAlignment.Center,
			Parent = card,
		})
		UIKit.Label({
			Size = UDim2.new(1, 0, 0, 18),
			Position = UDim2.fromOffset(0, 56),
			Text = discovered and definition.Name or "???",
			Font = Theme.Fonts.SubHeading,
			TextSize = 9,
			AlignX = Enum.TextXAlignment.Center,
			Parent = card,
		})
		UIKit.Label({
			Size = UDim2.new(1, 0, 0, 16),
			Position = UDim2.fromOffset(0, 76),
			Text = discovered and definition.Rarity or "Undiscovered",
			Color = discovered and rarityColor or Theme.Colors.MutedText,
			Font = Theme.Fonts.SubHeading,
			TextSize = 8,
			AlignX = Enum.TextXAlignment.Center,
			Parent = card,
		})

		card.MouseButton1Click:Connect(function()
			openDefinitionDetails(definition)
		end)
		return card
	end

	function refreshGrid()
		for _, child in ipairs(scroller:GetChildren()) do
			if child:IsA("Frame") or child:IsA("TextButton") then
				child:Destroy()
			end
		end
		local hasFilter = next(activeRarities) ~= nil
		for index, definition in ipairs(Config.PebbleStones) do
			if not hasFilter or activeRarities[definition.Rarity] then
				buildCard(definition, index)
			end
		end
	end

	local screen = { Instance = root }

	function screen:Refresh()
		local total = #Config.PebbleStones
		local discoveredCount = 0
		for _, definition in ipairs(Config.PebbleStones) do
			if isDiscovered(definition.Id) then
				discoveredCount += 1
			end
		end
		local percent = total > 0 and (discoveredCount / total * 100) or 0
		progressLabel.Text = string.format("%d / %d discovered (%.0f%%)", discoveredCount, total, percent)
		refreshGrid()
	end

	screen:Refresh()
	return screen
end

return IndexScreen
