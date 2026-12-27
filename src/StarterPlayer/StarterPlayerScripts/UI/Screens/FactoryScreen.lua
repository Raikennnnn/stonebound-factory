-- Factory window: the six machine parts, what each does now, and what its next
-- level gives.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))
local Format = require(script.Parent.Parent:WaitForChild("Format"))
local Window = require(script.Parent.Parent:WaitForChild("Window"))
local StateStore = require(script.Parent.Parent:WaitForChild("StateStore"))
local RemoteBridge = require(script.Parent.Parent:WaitForChild("RemoteBridge"))
local Notifications = require(script.Parent.Parent:WaitForChild("Notifications"))
local NextGoal = require(script.Parent.Parent:WaitForChild("NextGoal"))
local PartPortrait = require(script.Parent.Parent:WaitForChild("PartPortrait"))

local FactoryScreen = {}

local ACCENTS = { Extractor = Theme.Colors.Accent, Refinery = Theme.Colors.Magenta, Factory = Theme.Colors.AccentAlt }
local CARD_HEIGHT = 136
local BUTTON_WIDTH = 112
local PORTRAIT = 84

local function partCard(parent, part, order)
	local accent = ACCENTS[part.Machine]
	local card = UIKit.Panel({ Ornate = true, StrokeColor = accent, LayoutOrder = order, Parent = parent })
	UIKit.Padding(card, 14)
	local portrait = PartPortrait.New(card, part.Id, PORTRAIT)
	local function line(x, y, height, right, props)
		return UIKit.Label({
			Size = UDim2.new(1, -(x + right), 0, height),
			Position = UDim2.fromOffset(x, y),
			Text = props.Text,
			Font = props.Font,
			TextSize = props.TextSize,
			Color = props.Color,
			Truncate = Enum.TextTruncate.AtEnd,
			RichText = true,
			Parent = card,
		})
	end
	local textX = PORTRAIT + 12
	line(textX, 0, 22, BUTTON_WIDTH + 6, { Text = part.Name, Font = Theme.Fonts.Heading, TextSize = 17, Color = accent })
	local levelText = line(textX, 21, 18, BUTTON_WIDTH + 6, { TextSize = 13, Color = Theme.Colors.AccentAlt, Font = Theme.Fonts.SubHeading })
	line(textX, 44, 18, 0, { Text = part.About, TextSize = 13, Color = Theme.Colors.SubText })
	local effect = line(textX, 61, 18, 0, { Font = Theme.Fonts.SubHeading, TextSize = 13 })
	local _, setBar = UIKit.Bar({
		Size = UDim2.new(1, 0, 0, 22),
		Position = UDim2.new(0, 0, 1, -18),
		Color = accent,
		Segments = Config.MaxPartLevel,
		Parent = card,
	})

	local button = UIKit.Button({
		Size = UDim2.fromOffset(BUTTON_WIDTH, 42),
		Position = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(1, 0),
		Color = Theme.Colors.Success,
		TextColor = Theme.Colors.Overlay,
		TextSize = 14,
		Parent = card,
	})
	button.MouseButton1Click:Connect(function()
		if not UIKit.IsEnabled(button) then
			return
		end
		local response = RemoteBridge.RequestUpgradePart(part.Id)
		if response and response.Ok then
			Notifications.Push("Success", response.Message)
		else
			Notifications.Push("Error", (response and response.Message) or "Upgrade failed.")
		end
	end)

	return function(parts, credits, hasStarter)
		local level = parts[part.Id] or 0
		local cost = Config.GetPartCost(part.Id, level)
		local now, after = NextGoal.PartEffect(part.Id, parts)
		levelText.Text = string.format("LEVEL %d", level)
		effect.Text = cost and string.format('%s → <font color="#55F091">%s</font>', now, after) or now .. ", the best there is"
		setBar(level / Config.MaxPartLevel)
		portrait:Refresh(level)
		local affordable = hasStarter and cost ~= nil and credits >= cost
		button.Text = not hasStarter and "LOCKED" or cost and Format.Price(cost) .. " Cr" or "MAX"
		button.TextColor3 = affordable and Theme.Colors.Overlay or Theme.Colors.Text
		UIKit.SetEnabled(button, affordable)
	end
end

function FactoryScreen.New(parent, options)
	local root, _, body = Window.New({
		Name = "FactoryScreen",
		Title = "FACTORY",
		MaxSize = Vector2.new(860, 640),
		OnClose = options and options.OnClose,
		Parent = parent,
	})
	UIKit.ListLayout(body, Enum.FillDirection.Vertical, 10)

	local summary = UIKit.Label({
		Size = UDim2.new(1, 0, 0, 24),
		Font = Theme.Fonts.SubHeading,
		TextSize = 15,
		Color = Theme.Colors.SubText,
		RichText = true,
		LayoutOrder = 1,
		Parent = body,
	})
	local grid = UIKit.New("Frame", {
		Size = UDim2.new(1, -4, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Parent = body,
	})
	local layout = UIKit.New("UIGridLayout", {
		CellPadding = UDim2.fromOffset(12, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})
	-- Two columns, or one where the window is narrow.
	local function fit()
		local wide = body.AbsoluteSize.X >= 560
		layout.CellSize = wide and UDim2.new(0.5, -6, 0, CARD_HEIGHT) or UDim2.new(1, 0, 0, CARD_HEIGHT)
	end
	body:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	local cards = {}
	for index, part in ipairs(Config.MachineParts) do
		-- Extractor parts on the left, the rest on the right.
		local order = index <= 3 and index * 2 - 1 or (index - 3) * 2
		cards[index] = partCard(grid, part, order)
	end

	local screen = { Instance = root }

	function screen:Refresh()
		local snapshot = StateStore.Snapshot
		local hasStarter = snapshot.StarterStonePurchased == true
		if hasStarter then
			summary.Text = string.format('Earns up to <font color="#FFCD3C">%s Credits a minute</font>, if every stone gets sold.', Format.Credits(NextGoal.Income()))
		else
			summary.Text = "Pull the lever and buy your Cobble Stone first."
		end
		for _, refresh in ipairs(cards) do
			refresh(snapshot.Parts or {}, snapshot.Credits or 0, hasStarter)
		end
	end

	screen:Refresh()
	return screen
end

return FactoryScreen
