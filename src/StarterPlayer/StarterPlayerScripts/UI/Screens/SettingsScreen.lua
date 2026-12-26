-- Settings window: which rolls play the full screen animation.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))
local Format = require(script.Parent.Parent:WaitForChild("Format"))
local Window = require(script.Parent.Parent:WaitForChild("Window"))
local RollSettings = require(script.Parent.Parent:WaitForChild("RollSettings"))

local SettingsScreen = {}

local CONTROL_WIDTH = 232

local function settingRow(parent, order, title, hint)
	local row = UIKit.Panel({
		Size = UDim2.new(1, 0, 0, 68),
		Color = Theme.Colors.PanelAlt,
		Transparency = 0.25,
		LayoutOrder = order,
		Parent = parent,
	})
	UIKit.Padding(row, 0, 0, 0, 16, 12)
	UIKit.Label({
		Size = UDim2.new(1, -(CONTROL_WIDTH + 12), 0, 24),
		Position = UDim2.fromOffset(0, 10),
		Text = title,
		Font = Theme.Fonts.Heading,
		TextSize = 16,
		Parent = row,
	})
	UIKit.Label({
		Size = UDim2.new(1, -(CONTROL_WIDTH + 12), 0, 26),
		Position = UDim2.fromOffset(0, 34),
		Text = hint,
		TextSize = 13,
		Color = Theme.Colors.SubText,
		Wrapped = true,
		AlignY = Enum.TextYAlignment.Top,
		Parent = row,
	})
	return row
end

-- A row of buttons where one is active. Returns a function(activeIndex, enabled).
local function choice(row, labels, onPick)
	local buttons = {}
	for index, text in ipairs(labels) do
		local width = CONTROL_WIDTH / #labels
		-- A plain button: UIKit.Button would repaint over the active color.
		local button = UIKit.New("TextButton", {
			Size = UDim2.fromOffset(width - 4, 42),
			Position = UDim2.new(1, -CONTROL_WIDTH + (index - 1) * width + 4, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BorderSizePixel = 0,
			Font = Theme.Fonts.SubHeading,
			Text = text,
			TextSize = 14,
			Parent = row,
		})
		UIKit.Corner(button, Theme.CornerSmall)
		button.MouseButton1Click:Connect(function()
			onPick(index)
		end)
		buttons[index] = button
	end
	return function(active)
		for index, button in ipairs(buttons) do
			local isActive = index == active
			button.BackgroundColor3 = isActive and Theme.Colors.Success or Theme.Colors.Disabled
			button.TextColor3 = isActive and Theme.Colors.Overlay or Theme.Colors.Text
		end
	end
end

-- "< value >". Returns a function(text, color).
local function stepper(row, onStep)
	local function arrow(text, x, step)
		local button = UIKit.Button({
			Size = UDim2.fromOffset(42, 42),
			Position = UDim2.new(1, x, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			Text = text,
			TextSize = 18,
			Parent = row,
		})
		button.MouseButton1Click:Connect(function()
			onStep(step)
		end)
	end
	arrow("<", -CONTROL_WIDTH + 4, -1)
	arrow(">", -42, 1)
	local value = UIKit.Label({
		Size = UDim2.fromOffset(CONTROL_WIDTH - 96, 42),
		Position = UDim2.new(1, -CONTROL_WIDTH + 50, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Font = Theme.Fonts.Heading,
		TextSize = 15,
		AlignX = Enum.TextXAlignment.Center,
		Parent = row,
	})
	return function(text, color)
		value.Text = text
		value.TextColor3 = color
	end
end

function SettingsScreen.New(parent, options)
	local root, _, body = Window.New({
		Name = "SettingsScreen",
		Title = "SETTINGS",
		MaxSize = Vector2.new(680, 512),
		OnClose = options and options.OnClose,
		Parent = parent,
	})
	UIKit.ListLayout(body, Enum.FillDirection.Vertical, 10)

	local screen = { Instance = root }

	local showAnimations = choice(
		settingRow(body, 1, "Roll animations", "The full screen reveal. Roll cards always show."),
		{ "ON", "OFF" },
		function(index)
			RollSettings.Animations = index == 1
			screen:Refresh()
		end
	)
	local modeRow = settingRow(body, 2, "Choose by", "Pick a rarity, or a 1 in N chance.")
	local showMode = choice(modeRow, { "RARITY", "ODDS" }, function(index)
		RollSettings.Mode = index == 1 and "Rarity" or "Odds"
		screen:Refresh()
	end)

	local rarityRow = settingRow(body, 3, "Lowest rarity", "This rarity and above always animate.")
	local showRarity = stepper(rarityRow, function(step)
		local tier = math.clamp(Config.GetRarity(RollSettings.MinRarity).Tier + step, 1, #Config.Rarities)
		RollSettings.MinRarity = Config.Rarities[tier].Name
		screen:Refresh()
	end)
	local newRow = settingRow(body, 4, "New stones", "Animate the first time you roll any stone.")
	local showNew = choice(newRow, { "ON", "OFF" }, function(index)
		RollSettings.NewStones = index == 1
		screen:Refresh()
	end)

	local specialRow = settingRow(body, 5, "Special traits", "Animate any stone that has one, even a Common.")
	local showSpecial = choice(specialRow, { "ON", "OFF" }, function(index)
		RollSettings.SpecialTraits = index == 1
		screen:Refresh()
	end)

	local oddsRow = settingRow(body, 6, "Lowest odds", "Only rolls this rare or rarer animate.")
	local showOdds = stepper(oddsRow, function(step)
		local choices = RollSettings.OddsChoices
		local index = math.clamp((table.find(choices, RollSettings.MinOdds) or 1) + step, 1, #choices)
		RollSettings.MinOdds = choices[index]
		screen:Refresh()
	end)

	function screen:Refresh()
		local on, byRarity = RollSettings.Animations, RollSettings.Mode == "Rarity"
		showAnimations(on and 1 or 2)
		showMode(byRarity and 1 or 2)
		showRarity(RollSettings.MinRarity, Theme.RarityColor(RollSettings.MinRarity))
		showNew(RollSettings.NewStones and 1 or 2)
		showSpecial(RollSettings.SpecialTraits and 1 or 2)
		showOdds(Format.Odds(RollSettings.MinOdds), Theme.Colors.AccentAlt)
		modeRow.Visible = on
		rarityRow.Visible = on and byRarity
		newRow.Visible = on and byRarity
		specialRow.Visible = on and byRarity
		oddsRow.Visible = on and not byRarity
	end

	screen:Refresh()
	return screen
end

return SettingsScreen
