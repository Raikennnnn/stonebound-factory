local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))
local StateStore = require(script.Parent.Parent:WaitForChild("StateStore"))
local RemoteBridge = require(script.Parent.Parent:WaitForChild("RemoteBridge"))
local Notifications = require(script.Parent.Parent:WaitForChild("Notifications"))

local FactoryScreen = {}

-- Mirrors MachineService.Tick's math for display purposes only.
local function levelMultiplier(level)
	return 1 + (level - 1) * Config.FactoryUpgrade.ProductionMultiplier
end

local function statRow(parent, label, current, next_, layoutOrder)
	local row = UIKit.New("Frame", { Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, LayoutOrder = layoutOrder })
	row.Parent = parent
	UIKit.Label({ Size = UDim2.new(0.4, 0, 1, 0), Text = label, Color = Theme.Colors.SubText, TextSize = 9, Parent = row })
	UIKit.Label({ Size = UDim2.new(0.3, 0, 1, 0), Position = UDim2.new(0.4, 0, 0, 0), Text = current, TextSize = 9, AlignX = Enum.TextXAlignment.Right, Parent = row })
	UIKit.Label({ Size = UDim2.new(0.3, 0, 1, 0), Position = UDim2.new(0.7, 0, 0, 0), Text = next_ and ("→ " .. next_) or "", Color = Theme.Colors.Success, TextSize = 9, AlignX = Enum.TextXAlignment.Right, Parent = row })
	return row
end

local function machineCard(parent, title, accent, layoutOrder)
	local card = UIKit.Panel({
		Size = UDim2.new(0.5, -6, 1, 0),
		Color = Theme.Colors.PanelAlt,
		StrokeColor = accent,
		Corner = Theme.Corner,
		LayoutOrder = layoutOrder,
		Parent = parent,
	})
	UIKit.Padding(card, 16)
	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 26),
		Text = title,
		Font = Theme.Fonts.Heading,
		TextSize = 13,
		Color = accent,
		Parent = card,
	})
	local statsHolder = UIKit.New("Frame", {
		Size = UDim2.new(1, 0, 0, 140),
		Position = UDim2.fromOffset(0, 34),
		BackgroundTransparency = 1,
	})
	statsHolder.Parent = card
	UIKit.ListLayout(statsHolder, Enum.FillDirection.Vertical, 4)

	local upgradeButton = UIKit.Button({
		Size = UDim2.new(1, 0, 0, 42),
		Position = UDim2.fromOffset(0, 190),
		Color = Theme.Colors.Accent,
		TextColor = Theme.Colors.Overlay,
		Text = "UPGRADE FACTORY",
		Parent = card,
	})
	local costLabel = UIKit.Label({
		Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.fromOffset(0, 236),
		Text = "",
		Color = Theme.Colors.MutedText,
		AlignX = Enum.TextXAlignment.Center,
		TextSize = 9,
		Parent = card,
	})

	return card, statsHolder, upgradeButton, costLabel
end

function FactoryScreen.New(parent)
	local root = UIKit.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	root.Parent = parent

	local row = UIKit.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	row.Parent = root
	UIKit.ListLayout(row, Enum.FillDirection.Horizontal, 12)

	local _, extractorStats, extractorUpgrade, extractorCost = machineCard(row, "EXTRACTOR", Theme.Colors.Accent, 1)
	local _, refineryStats, refineryUpgrade, refineryCost = machineCard(row, "REFINERY", Theme.Colors.Magenta, 2)

	local function doUpgrade()
		local response = RemoteBridge.RequestUpgrade()
		if response and response.Ok then
			Notifications.Push("Success", response.Message or "Machine upgraded.")
		else
			Notifications.Push("Error", (response and response.Message) or "Upgrade failed.")
		end
	end
	extractorUpgrade.MouseButton1Click:Connect(doUpgrade)
	refineryUpgrade.MouseButton1Click:Connect(doUpgrade)

	local screen = { Instance = root }

	function screen:Refresh()
		local snapshot = StateStore.Snapshot
		local totals = StateStore.GetTraitTotals()
		local level = snapshot.FactoryLevel or 1
		local mult = levelMultiplier(level)
		local nextMult = levelMultiplier(level + 1)
		local cost = StateStore.UpgradeCost
		local hasStarter = snapshot.StarterStonePurchased == true
		local canUpgrade = hasStarter and (snapshot.Credits or 0) >= cost

		for _, child in ipairs(extractorStats:GetChildren()) do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local extractor = Config.Machines.Extractor
		local yieldMult = 1 + totals.Yield / 100
		statRow(extractorStats, "Level", tostring(level), tostring(level + 1), 1)
		statRow(extractorStats, "Ore / sec", string.format("%.1f", extractor.OrePerTick * yieldMult * mult), string.format("%.1f", extractor.OrePerTick * yieldMult * nextMult), 2)
		statRow(extractorStats, "Output", "Ore", nil, 3)
		statRow(extractorStats, "Yield bonus", string.format("+%d%%", totals.Yield), nil, 4)

		for _, child in ipairs(refineryStats:GetChildren()) do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local refinery = Config.Machines.Refinery
		local profitMult = 1 + totals.Profit / 100
		statRow(refineryStats, "Level", tostring(level), tostring(level + 1), 1)
		statRow(refineryStats, "Credits / sec", string.format("%.1f", (refinery.CreditsPerTick * profitMult * mult) / refinery.TickSeconds), string.format("%.1f", (refinery.CreditsPerTick * profitMult * nextMult) / refinery.TickSeconds), 2)
		statRow(refineryStats, "Ore used / sec", string.format("%.1f", refinery.OrePerTick / refinery.TickSeconds), nil, 3)
		statRow(refineryStats, "Input → Output", "Ore → Credits", nil, 4)
		statRow(refineryStats, "Profit bonus", string.format("+%d%%", totals.Profit), nil, 5)

		local costText = hasStarter
			and string.format("Shared upgrade cost: %d Credits", cost)
			or "Buy your Cobble Stone first"
		extractorCost.Text = costText
		refineryCost.Text = costText
		UIKit.SetEnabled(extractorUpgrade, canUpgrade)
		UIKit.SetEnabled(refineryUpgrade, canUpgrade)
	end

	screen:Refresh()
	return screen
end

return FactoryScreen
