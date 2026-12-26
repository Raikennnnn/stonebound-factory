local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))
local StateStore = require(script.Parent.Parent:WaitForChild("StateStore"))

local RollScreen = {}

-- Rolling is triggered ONLY by the server-side ProximityPrompt on the
-- physical lever. There is deliberately no client roll button and no
-- roll remote -- Main.server.lua destroys any stale "Roll" remote on
-- startup. This screen is informational.
local ACTIVE_PLATFORM = Config.Platforms[1]

-- Mirrors RollingService.chooseRarity's weighting for display only.
local function computeOdds(luckPercent)
	local minIndex, maxIndex = 1, #Config.Rarities
	for index, rarity in ipairs(Config.Rarities) do
		if rarity.Name == ACTIVE_PLATFORM.MinRarity then
			minIndex = index
		end
		if rarity.Name == ACTIVE_PLATFORM.MaxRarity then
			maxIndex = index
		end
	end
	local weights, total = {}, 0
	for index, rarity in ipairs(Config.Rarities) do
		if index >= minIndex and index <= maxIndex then
			local weight = rarity.Weight
			if rarity.Name == "Rare" or rarity.Name == "Epic" then
				weight *= 1 + luckPercent / 100
			end
			weights[rarity.Name] = weight
			total += weight
		end
	end
	local odds = {}
	for index = minIndex, maxIndex do
		local rarity = Config.Rarities[index]
		table.insert(odds, { Name = rarity.Name, Percent = (weights[rarity.Name] / total) * 100 })
	end
	return odds
end

function RollScreen.New(parent)
	local root = UIKit.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	root.Parent = parent

	-- Compact card anchored left so the lever and platform stay visible.
	local card = UIKit.Panel({
		Size = UDim2.fromOffset(320, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Color = Theme.Colors.Panel,
		StrokeColor = Theme.Colors.Accent,
		Parent = root,
	})
	UIKit.Padding(card, 16)

	local stack = UIKit.New("Frame", { Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1 })
	stack.AutomaticSize = Enum.AutomaticSize.Y
	stack.Parent = card
	UIKit.ListLayout(stack, Enum.FillDirection.Vertical, 8)

	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 26),
		Text = ACTIVE_PLATFORM.Name,
		Font = Theme.Fonts.Heading,
		TextSize = 14,
		Color = Theme.Colors.Accent,
		LayoutOrder = 1,
		Parent = stack,
	})
	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 18),
		Text = string.format("%s to %s stones", ACTIVE_PLATFORM.MinRarity, ACTIVE_PLATFORM.MaxRarity),
		Color = Theme.Colors.SubText,
		TextSize = 9,
		LayoutOrder = 2,
		Parent = stack,
	})

	local leverCallout = UIKit.Panel({
		Size = UDim2.new(1, 0, 0, 62),
		Color = Theme.Colors.Magenta,
		Transparency = 0.15,
		StrokeColor = Theme.Colors.AccentAlt,
		Corner = Theme.CornerSmall,
		LayoutOrder = 3,
		Parent = stack,
	})
	UIKit.Label({
		Size = UDim2.fromScale(1, 1),
		Text = "PULL THE RED LEVER\nWalk to the lever in your lot",
		Font = Theme.Fonts.Heading,
		TextSize = 10,
		AlignX = Enum.TextXAlignment.Center,
		Wrapped = true,
		Parent = leverCallout,
	})

	local cooldownLabel = UIKit.Label({
		Size = UDim2.new(1, 0, 0, 20),
		Text = "Lever ready",
		Color = Theme.Colors.Success,
		Font = Theme.Fonts.SubHeading,
		TextSize = 9,
		AlignX = Enum.TextXAlignment.Center,
		LayoutOrder = 4,
		Parent = stack,
	})

	local luckLabel = UIKit.Label({
		Size = UDim2.new(1, 0, 0, 20),
		Text = "Luck +0%",
		Color = Theme.Colors.AccentAlt,
		Font = Theme.Fonts.SubHeading,
		TextSize = 10,
		LayoutOrder = 5,
		Parent = stack,
	})

	local oddsButton = UIKit.Button({
		Size = UDim2.new(1, 0, 0, 30),
		Color = Theme.Colors.PanelRaised,
		Text = "VIEW ODDS",
		TextSize = 9,
		LayoutOrder = 6,
		Parent = stack,
	})

	local oddsList = UIKit.New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		Visible = false,
		LayoutOrder = 7,
	})
	oddsList.AutomaticSize = Enum.AutomaticSize.Y
	oddsList.Parent = stack
	UIKit.ListLayout(oddsList, Enum.FillDirection.Vertical, 4)

	local oddsVisible = false
	oddsButton.MouseButton1Click:Connect(function()
		oddsVisible = not oddsVisible
		oddsList.Visible = oddsVisible
		oddsButton.Text = oddsVisible and "HIDE ODDS" or "VIEW ODDS"
	end)

	local cooldownRemaining = 0
	local cooldownConnection

	local screen = { Instance = root }

	function screen:NotifyRolled()
		cooldownRemaining = Config.RollCooldown
		if cooldownConnection then
			cooldownConnection:Disconnect()
		end
		cooldownConnection = RunService.Heartbeat:Connect(function(dt)
			cooldownRemaining -= dt
			if cooldownRemaining <= 0 then
				cooldownRemaining = 0
				cooldownLabel.Text = "Lever ready"
				cooldownLabel.TextColor3 = Theme.Colors.Success
				cooldownConnection:Disconnect()
				cooldownConnection = nil
			else
				cooldownLabel.Text = string.format("Lever cooling down: %.1fs", cooldownRemaining)
				cooldownLabel.TextColor3 = Theme.Colors.Warning
			end
		end)
	end

	function screen:Refresh()
		local totals = StateStore.GetTraitTotals()
		luckLabel.Text = string.format("Luck +%d%%", totals.Luck)

		for _, child in ipairs(oddsList:GetChildren()) do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		for index, entry in ipairs(computeOdds(totals.Luck)) do
			local row = UIKit.New("Frame", { Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = index })
			row.Parent = oddsList
			UIKit.Label({
				Size = UDim2.new(0.6, 0, 1, 0),
				Text = entry.Name,
				Color = Theme.RarityColor(entry.Name),
				Font = Theme.Fonts.SubHeading,
				TextSize = 9,
				Parent = row,
			})
			UIKit.Label({
				Size = UDim2.new(0.4, 0, 1, 0),
				Position = UDim2.new(0.6, 0, 0, 0),
				Text = string.format("%.1f%%", entry.Percent),
				AlignX = Enum.TextXAlignment.Right,
				TextSize = 9,
				Parent = row,
			})
		end
	end

	screen:Refresh()
	return screen
end

return RollScreen
