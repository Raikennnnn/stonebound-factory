-- Factory window: what each machine does now, and what the next level gives.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))
local Format = require(script.Parent.Parent:WaitForChild("Format"))
local Window = require(script.Parent.Parent:WaitForChild("Window"))
local StateStore = require(script.Parent.Parent:WaitForChild("StateStore"))
local RemoteBridge = require(script.Parent.Parent:WaitForChild("RemoteBridge"))
local Notifications = require(script.Parent.Parent:WaitForChild("Notifications"))

local FactoryScreen = {}

local ROW_HEIGHT = 26

-- A titled card with one line per stat name. Returns the value labels.
local function machineCard(parent, title, accent, layoutOrder, names)
	local card = UIKit.Panel({
		Size = UDim2.new(0.5, -6, 1, 0),
		Color = Theme.Colors.PanelAlt,
		Transparency = 0.25,
		StrokeColor = accent,
		LayoutOrder = layoutOrder,
		Parent = parent,
	})
	UIKit.Padding(card, 14)
	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 24),
		Text = title,
		Font = Theme.Fonts.Heading,
		TextSize = 18,
		Color = accent,
		Parent = card,
	})
	local values = {}
	for index, name in ipairs(names) do
		local y = 34 + (index - 1) * ROW_HEIGHT
		UIKit.Label({
			Size = UDim2.new(0.45, 0, 0, ROW_HEIGHT),
			Position = UDim2.fromOffset(0, y),
			Text = name,
			TextSize = 14,
			Color = Theme.Colors.SubText,
			Parent = card,
		})
		values[index] = UIKit.Label({
			Size = UDim2.new(0.55, 0, 0, ROW_HEIGHT),
			Position = UDim2.new(0.45, 0, 0, y),
			TextSize = 14,
			Font = Theme.Fonts.SubHeading,
			AlignX = Enum.TextXAlignment.Right,
			RichText = true,
			Parent = card,
		})
	end
	return values
end

local function change(before, after)
	if before == after then
		return before
	end
	return string.format('%s → <font color="#55F091">%s</font>', before, after)
end

function FactoryScreen.New(parent, options)
	local root, _, body = Window.New({
		Name = "FactoryScreen",
		Title = "FACTORY",
		MaxSize = Vector2.new(760, 400),
		OnClose = options and options.OnClose,
		Parent = parent,
	})
	UIKit.ListLayout(body, Enum.FillDirection.Vertical, 12)

	local row = UIKit.New("Frame", { Size = UDim2.new(1, 0, 0, 170), BackgroundTransparency = 1, LayoutOrder = 1, Parent = body })
	UIKit.ListLayout(row, Enum.FillDirection.Horizontal, 12)
	local extractor = machineCard(row, "Extractor", Theme.Colors.Accent, 1, { "Speed", "Stones each time", "Gold chance", "Carrying" })
	local refinery = machineCard(row, "Refinery", Theme.Colors.Magenta, 2, { "Speed", "Basic sells for", "Gold sells for", "Waiting" })

	local footer = UIKit.Panel({
		Size = UDim2.new(1, 0, 0, 84),
		Color = Theme.Colors.PanelAlt,
		Transparency = 0.25,
		StrokeColor = Theme.Colors.AccentAlt,
		LayoutOrder = 2,
		Parent = body,
	})
	UIKit.Padding(footer, 14)
	local levelLabel = UIKit.Label({
		Size = UDim2.new(1, -190, 0, 26),
		Font = Theme.Fonts.Heading,
		TextSize = 18,
		Color = Theme.Colors.AccentAlt,
		Parent = footer,
	})
	local hint = UIKit.Label({
		Size = UDim2.new(1, -190, 0, 28),
		Position = UDim2.fromOffset(0, 28),
		TextSize = 14,
		Color = Theme.Colors.SubText,
		Wrapped = true,
		Parent = footer,
	})
	local upgrade = UIKit.Button({
		Size = UDim2.fromOffset(176, 52),
		Position = UDim2.fromScale(1, 0.5),
		AnchorPoint = Vector2.new(1, 0.5),
		Color = Theme.Colors.Success,
		TextColor = Theme.Colors.Overlay,
		TextSize = 15,
		Parent = footer,
	})
	upgrade.MouseButton1Click:Connect(function()
		if not UIKit.IsEnabled(upgrade) then
			return
		end
		local response = RemoteBridge.RequestUpgrade()
		if response and response.Ok then
			Notifications.Push("Success", response.Message or "Factory upgraded.")
		else
			Notifications.Push("Error", (response and response.Message) or "Upgrade failed.")
		end
	end)

	local screen = { Instance = root }

	function screen:Refresh()
		local snapshot = StateStore.Snapshot
		local level = snapshot.FactoryLevel or 1
		local cost = StateStore.UpgradeCost
		local hasStarter = snapshot.StarterStonePurchased == true
		local canUpgrade = hasStarter and (snapshot.Credits or 0) >= cost

		local totals = StateStore.GetMachineTotals("Extractor")
		local now, after = Config.GetExtractorStats(level, totals), Config.GetExtractorStats(level + 1, totals)
		extractor[1].Text = change(string.format("%.1fs", now.Interval), string.format("%.1fs", after.Interval))
		extractor[2].Text = string.format("x%.2f", now.StonesPerCycle)
		extractor[3].Text = string.format("%g%%", now.GoldChance)
		extractor[4].Text = string.format("%d raw", snapshot.CarriedStones or 0)

		totals = StateStore.GetMachineTotals("Refinery")
		now, after = Config.GetRefineryStats(level, totals), Config.GetRefineryStats(level + 1, totals)
		refinery[1].Text = change(string.format("%.1fs", now.SecondsPerStone), string.format("%.1fs", after.SecondsPerStone))
		refinery[2].Text = change(now.BasicPrice .. " Cr", after.BasicPrice .. " Cr")
		refinery[3].Text = change(now.GoldPrice .. " Cr", after.GoldPrice .. " Cr")
		refinery[4].Text = string.format("%d / %d", snapshot.RefineryQueue or 0, Config.RefineryQueue.MaxQueue)

		levelLabel.Text = string.format("Factory Level %d → %d", level, level + 1)
		hint.Text = hasStarter and "Upgrades both machines." or "Pull the lever and buy your Cobble Stone first."
		upgrade.Text = hasStarter and string.format("UPGRADE\n%s Credits", Format.Price(cost)) or "LOCKED"
		upgrade.TextColor3 = canUpgrade and Theme.Colors.Overlay or Theme.Colors.Text
		UIKit.SetEnabled(upgrade, canUpgrade)
	end

	screen:Refresh()
	return screen
end

return FactoryScreen
