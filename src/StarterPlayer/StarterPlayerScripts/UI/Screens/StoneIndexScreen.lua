local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))
local StoneIcon = require(script.Parent.Parent:WaitForChild("StoneIcon"))
local Assets = require(script.Parent.Parent:WaitForChild("Assets"))
local StateStore = require(script.Parent.Parent:WaitForChild("StateStore"))

local StoneIndexScreen = {}

local RARITIES = {
	"All",
	"Common",
	"Rare",
	"Epic",
	"Legendary",
	"Mythical",
	"Secret",
	"Godly",
	"Arcane",
	"Clockwork",
	"Runeforged",
	"Aetherbound",
}

local function commaNumber(value)
	local text = string.format("%.0f", value or 0)
	local changed
	repeat
		text, changed = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
	until changed == 0
	return text
end

local function isDiscovered(stoneId)
	return StateStore.Discovered[stoneId] == true
end

local function ownedCount(stoneId)
	local count = 0
	for _, stone in ipairs(StateStore.Snapshot.Inventory or {}) do
		if stone.Id == stoneId then
			count += 1
		end
	end
	return count
end

local function addCornerAndStroke(instance, corner, color, thickness, transparency)
	UIKit.Corner(instance, corner or Theme.CornerSmall)
	return UIKit.Stroke(instance, color or Theme.Colors.Stroke, thickness or 1.5, transparency or 0.35)
end

local function indexImage(key)
	if Assets.IndexImage then
		return Assets.IndexImage(key)
	end
	return nil
end

local function addIndexArt(parent, name, key, sliceCenter, sliceScale)
	local image = indexImage(key)
	if not image then
		return nil
	end
	local art = UIKit.New("ImageLabel", {
		Name = name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = image,
		ScaleType = sliceCenter and Enum.ScaleType.Slice or Enum.ScaleType.Stretch,
		ZIndex = 1,
		Parent = parent,
	})
	if sliceCenter then
		art.SliceCenter = sliceCenter
		art.SliceScale = sliceScale or 0.2
	end
	return art
end

local function hidePanelChrome(panel)
	panel.BackgroundTransparency = 1
	local stroke = panel:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Transparency = 1
	end
end

function StoneIndexScreen.New(parent, options)
	options = options or {}

	local root = UIKit.New("Frame", {
		Name = "StoneIndexScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = false,
		Parent = parent,
	})

	local shell = UIKit.Panel({
		Size = UDim2.fromOffset(880, 590),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Color = Theme.Colors.Panel,
		Transparency = 0.035,
		StrokeColor = Theme.Colors.Stroke,
		StrokeThickness = 2,
		ClipsDescendants = true,
		Parent = root,
	})
	shell.Name = "IndexPanel"
	local shellBounds = Instance.new("UISizeConstraint")
	shellBounds.MaxSize = Vector2.new(880, 590)
	shellBounds.Parent = shell
	local shellArt = addIndexArt(shell, "WindowArt", "WindowFrame", Rect.new(58, 58, 966, 235), 0.30)
	if shellArt then
		hidePanelChrome(shell)
	end

	local shellScale = Instance.new("UIScale")
	shellScale.Scale = 1
	shellScale.Parent = shell

	local accent = UIKit.New("Frame", {
		Name = "TopAccent",
		Size = UDim2.new(1, 0, 0, 4),
		BackgroundColor3 = Theme.Colors.Accent,
		BorderSizePixel = 0,
		Parent = shell,
	})
	UIKit.Gradient(accent, ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.Colors.Accent),
		ColorSequenceKeypoint.new(0.55, Theme.Colors.AccentAlt),
		ColorSequenceKeypoint.new(1, Theme.Colors.Magenta),
	}), 0)
	accent.Visible = shellArt == nil

	local header = UIKit.New("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 76),
		Position = UDim2.fromOffset(0, 4),
		BackgroundTransparency = 1,
		Parent = shell,
	})

	local title = UIKit.Label({
		Name = "Title",
		Size = UDim2.new(0.62, 0, 0, 24),
		Position = UDim2.fromOffset(20, 11),
		Text = "STONEBOUND INDEX",
		Font = Theme.Fonts.Heading,
		TextSize = 16,
		Color = Theme.Colors.AccentAlt,
		Parent = header,
	})
	local subtitle = UIKit.Label({
		Name = "Subtitle",
		Size = UDim2.new(0.62, 0, 0, 18),
		Position = UDim2.fromOffset(20, 35),
		Text = "Discover every stone forged across the factory.",
		TextSize = 9,
		Color = Theme.Colors.SubText,
		Parent = header,
	})
	local titleArt = addIndexArt(header, "TitlePlaqueArt", "TitlePlaque")
	if titleArt then
		titleArt.Size = UDim2.fromOffset(330, 72)
		titleArt.Position = UDim2.fromOffset(10, 1)
		title.Visible = false
		subtitle.Visible = false
	end

	local progressText = UIKit.Label({
		Name = "ProgressText",
		Size = UDim2.new(0.31, -54, 0, 20),
		Position = UDim2.new(0.66, 0, 0, 13),
		Text = "0 / 66  •  0%",
		Font = Theme.Fonts.SubHeading,
		TextSize = 10,
		Color = Theme.Colors.Text,
		AlignX = Enum.TextXAlignment.Right,
		Parent = header,
	})

	local progressTrack = UIKit.New("Frame", {
		Name = "ProgressTrack",
		Size = UDim2.new(0.31, -54, 0, 14),
		Position = UDim2.new(0.66, 0, 0, 36),
		BackgroundColor3 = Theme.Colors.PanelRaised,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = header,
	})
	UIKit.Corner(progressTrack, Theme.CornerPill)
	local progressTrackArt = addIndexArt(progressTrack, "TrackArt", "ProgressTrack", Rect.new(59, 14, 965, 72), 0.28)
	if progressTrackArt then
		progressTrack.BackgroundTransparency = 1
		progressTrack.ClipsDescendants = false
	end
	local progressInner = UIKit.New("Frame", {
		Name = "Inner",
		Size = progressTrackArt and UDim2.new(1, -34, 0, 4) or UDim2.fromScale(1, 1),
		Position = progressTrackArt and UDim2.new(0, 17, 0.5, -2) or UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = progressTrack,
	})
	UIKit.Corner(progressInner, Theme.CornerPill)
	local progressFill = UIKit.New("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.Colors.Accent,
		BorderSizePixel = 0,
		Parent = progressInner,
	})
	UIKit.Corner(progressFill, Theme.CornerPill)
	UIKit.Gradient(progressFill, ColorSequence.new(Theme.Colors.Accent, Theme.Colors.Success), 0)

	local closeButton = UIKit.New("ImageButton", {
		Name = "Close",
		Size = UDim2.fromOffset(44, 44),
		Position = UDim2.new(1, -56, 0, 11),
		BackgroundTransparency = 1,
		Image = indexImage("CloseButton") or Assets.Inv("Close") or "",
		ScaleType = Enum.ScaleType.Fit,
		AutoButtonColor = false,
		Parent = header,
	})
	local closeScale = Instance.new("UIScale")
	closeScale.Parent = closeButton
	closeButton.MouseEnter:Connect(function()
		UIKit.Tween(closeScale, Theme.Tween.Fast, { Scale = 1.08 })
	end)
	closeButton.MouseLeave:Connect(function()
		UIKit.Tween(closeScale, Theme.Tween.Fast, { Scale = 1 })
	end)
	closeButton.MouseButton1Down:Connect(function()
		UIKit.Tween(closeScale, Theme.Tween.Fast, { Scale = 0.92 })
	end)
	closeButton.MouseButton1Up:Connect(function()
		UIKit.Tween(closeScale, Theme.Tween.Fast, { Scale = 1.08 })
	end)

	local toolbar = UIKit.New("Frame", {
		Name = "Toolbar",
		Size = UDim2.new(1, -32, 0, 86),
		Position = UDim2.fromOffset(16, 78),
		BackgroundTransparency = 1,
		Parent = shell,
	})

	local filterLabel = UIKit.Label({
		Name = "FilterLabel",
		Size = UDim2.fromOffset(220, 20),
		Position = UDim2.fromOffset(2, 0),
		Text = "RARITY  •  DRAG OR SCROLL",
		Font = Theme.Fonts.SubHeading,
		TextSize = 9,
		Color = Theme.Colors.MutedText,
		Parent = toolbar,
	})
	filterLabel.Name = "FilterLabel"

	local searchBox = UIKit.New("TextBox", {
		Name = "Search",
		Size = UDim2.fromOffset(260, 32),
		Position = UDim2.new(1, -260, 0, 1),
		BackgroundColor3 = Theme.Colors.PanelAlt,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		Text = "",
		PlaceholderText = "Search discovered stones...",
		PlaceholderColor3 = Theme.Colors.MutedText,
		TextColor3 = Theme.Colors.Text,
		Font = Theme.Fonts.Body,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		Parent = toolbar,
	})
	local searchStroke = addCornerAndStroke(searchBox, Theme.CornerPill, Theme.Colors.Stroke, 1.5, 0.5)
	UIKit.Padding(searchBox, 0, 0, 0, 14, 14)
	local searchArt = addIndexArt(toolbar, "SearchFieldArt", "SearchField", Rect.new(68, 17, 956, 95), 0.22)
	if searchArt then
		searchArt.Size = searchBox.Size
		searchArt.Position = searchBox.Position
		searchBox.ZIndex = 2
		searchBox.BackgroundTransparency = 1
		searchStroke.Transparency = 1
	end

	local filters = UIKit.New("ScrollingFrame", {
		Name = "RarityFilters",
		Size = UDim2.new(1, 0, 0, 48),
		Position = UDim2.fromOffset(0, 36),
		BackgroundColor3 = Theme.Colors.PanelAlt,
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Theme.Colors.Accent,
		ScrollBarImageTransparency = 0.05,
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.fromOffset(0, 0),
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		Parent = toolbar,
	})
	addCornerAndStroke(filters, Theme.CornerPill, Theme.Colors.Stroke, 1, 0.5)
	local filterLayout = UIKit.ListLayout(filters, Enum.FillDirection.Horizontal, 10, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	local foundOnlyButton = UIKit.Button({ Ornate = false,
		Name = "FoundOnly",
		Size = UDim2.fromOffset(98, 30),
		Position = UDim2.new(1, -366, 0, 2),
		Color = Theme.Colors.PanelAlt,
		StrokeColor = Theme.Colors.Success,
		Text = "FOUND ONLY",
		TextColor = Theme.Colors.SubText,
		TextSize = 8,
		Corner = Theme.CornerPill,
		Parent = toolbar,
	})
	foundOnlyButton.Name = "FoundOnly"
	local foundOnlyStroke = foundOnlyButton:FindFirstChildOfClass("UIStroke")
	local foundOnlyArt = UIKit.Art("RarityButton", { ZIndex = 1, Parent = foundOnlyButton })
	local foundOnlyLabel
	if foundOnlyArt then
		foundOnlyButton.BackgroundTransparency = 1
		foundOnlyButton.TextTransparency = 1
		foundOnlyButton.ZIndex = 2
		foundOnlyLabel = UIKit.Label({
			Name = "Caption",
			Size = UDim2.fromScale(1, 1),
			Text = "FOUND ONLY",
			Font = Theme.Fonts.SubHeading,
			TextSize = 7,
			Color = Theme.Colors.SubText,
			AlignX = Enum.TextXAlignment.Center,
			ZIndex = 3,
			Parent = foundOnlyButton,
		})
		foundOnlyLabel.Name = "Caption"
	end

	local content = UIKit.New("Frame", {
		Name = "CollectionBody",
		Size = UDim2.new(1, -32, 1, -178),
		Position = UDim2.fromOffset(16, 168),
		BackgroundTransparency = 1,
		Parent = shell,
	})

	local gridPanel = UIKit.Panel({
		Name = "GridPanel",
		Size = UDim2.new(1, -202, 1, 0),
		Color = Theme.Colors.Overlay,
		Transparency = 0.28,
		StrokeColor = Theme.Colors.Stroke,
		StrokeTransparency = 0.55,
		Parent = content,
	})
	gridPanel.Name = "GridPanel"
	local gridPanelArt = addIndexArt(gridPanel, "PanelArt", "GridPanel", Rect.new(47, 38, 977, 251), 0.34)
	if gridPanelArt then
		hidePanelChrome(gridPanel)
	end

	local resultsLabel = UIKit.Label({
		Name = "Results",
		Size = UDim2.new(1, -20, 0, 24),
		Position = UDim2.fromOffset(12, 6),
		Text = "66 STONES",
		Font = Theme.Fonts.SubHeading,
		TextSize = 9,
		Color = Theme.Colors.SubText,
		Parent = gridPanel,
	})

	local scroller = UIKit.New("ScrollingFrame", {
		Name = "StoneGrid",
		Size = UDim2.new(1, -20, 1, -38),
		Position = UDim2.fromOffset(10, 32),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = Theme.Colors.Accent,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.fromOffset(0, 0),
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		Parent = gridPanel,
	})
	local gridLayout = UIKit.GridLayout(scroller, UDim2.fromOffset(80, 104), 8)
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gridLayout.VerticalAlignment = Enum.VerticalAlignment.Top

	local details = UIKit.Panel({
		Name = "DetailsPanel",
		Size = UDim2.fromOffset(190, 0),
		Position = UDim2.new(1, -190, 0, 0),
		Color = Theme.Colors.PanelAlt,
		Transparency = 0.06,
		StrokeColor = Theme.Colors.AccentAlt,
		StrokeThickness = 1.5,
		Parent = content,
	})
	details.Name = "DetailsPanel"
	details.Size = UDim2.new(0, 190, 1, 0)
	local detailsArt = addIndexArt(details, "PanelArt", "DetailsPanel", Rect.new(89, 89, 660, 934), 0.22)
	if detailsArt then
		hidePanelChrome(details)
	end

	local detailStripe = UIKit.New("Frame", {
		Name = "RarityStripe",
		Size = UDim2.new(1, 0, 0, 5),
		BackgroundColor3 = Theme.Colors.Accent,
		BorderSizePixel = 0,
		Parent = details,
	})
	local detailIcon = UIKit.Label({
		Name = "StoneIcon",
		Size = UDim2.new(1, -28, 0, 74),
		Position = UDim2.fromOffset(14, 20),
		Text = "◆",
		Font = Theme.Fonts.Heading,
		TextSize = 42,
		Color = Theme.Colors.Accent,
		AlignX = Enum.TextXAlignment.Center,
		Parent = details,
	})
	local detailModel = StoneIcon.New({ Size = UDim2.fromScale(1, 1), Spin = true, Parent = detailIcon })
	local detailName = UIKit.Label({
		Name = "StoneName",
		Size = UDim2.new(1, -28, 0, 42),
		Position = UDim2.fromOffset(14, 98),
		Text = "SELECT A STONE",
		Font = Theme.Fonts.Heading,
		TextSize = 13,
		Color = Theme.Colors.Text,
		AlignX = Enum.TextXAlignment.Center,
		Wrapped = true,
		Parent = details,
	})
	local detailRarity = UIKit.Label({
		Name = "Rarity",
		Size = UDim2.new(1, -28, 0, 20),
		Position = UDim2.fromOffset(14, 144),
		Text = "Browse your collection",
		Font = Theme.Fonts.SubHeading,
		TextSize = 9,
		Color = Theme.Colors.SubText,
		AlignX = Enum.TextXAlignment.Center,
		Parent = details,
	})
	local detailDivider = UIKit.New("Frame", {
		Name = "Divider",
		Size = UDim2.new(1, -32, 0, 1),
		Position = UDim2.fromOffset(16, 178),
		BackgroundColor3 = Theme.Colors.Stroke,
		BackgroundTransparency = 0.65,
		BorderSizePixel = 0,
		Parent = details,
	})
	local detailStats = UIKit.Label({
		Name = "Stats",
		Size = UDim2.new(1, -32, 0, 94),
		Position = UDim2.fromOffset(16, 192),
		Text = "Click a card to inspect its discovery status, drop chance, value, and owned count.",
		TextSize = 10,
		Color = Theme.Colors.Text,
		Wrapped = true,
		AlignY = Enum.TextYAlignment.Top,
		Parent = details,
	})
	local detailHint = UIKit.Label({
		Name = "Hint",
		Size = UDim2.new(1, -32, 0, 70),
		Position = UDim2.new(0, 16, 1, -86),
		Text = "Roll stones at your factory to expand the index.",
		TextSize = 9,
		Color = Theme.Colors.MutedText,
		Wrapped = true,
		AlignX = Enum.TextXAlignment.Center,
		AlignY = Enum.TextYAlignment.Center,
		Parent = details,
	})
	local hintPanel = UIKit.New("Frame", {
		Name = "HintBackdrop",
		Size = UDim2.new(1, -24, 0, 72),
		Position = UDim2.new(0, 12, 1, -88),
		BackgroundColor3 = Theme.Colors.Overlay,
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		Parent = details,
	})
	hintPanel.ZIndex = 1
	detailHint.ZIndex = 2
	detailHint.TextColor3 = Theme.Colors.SubText
	UIKit.Corner(hintPanel, Theme.CornerSmall)

	local activeRarity = "All"
	local foundOnly = false
	local query = ""
	local selectedDefinition
	local filterButtons = {}
	local cards = {}
	local screen = { Instance = root }

	local function close()
		if options.OnClose then
			options.OnClose()
		else
			root.Visible = false
		end
	end

	closeButton.MouseButton1Click:Connect(close)

	local function refreshFilterStyles()
		for rarityName, entry in pairs(filterButtons) do
			local active = rarityName == activeRarity
			local color = rarityName == "All" and Theme.Colors.Accent or Theme.RarityColor(rarityName)
			entry.Button.BackgroundColor3 = Theme.Colors.PanelAlt
			entry.Button.BackgroundTransparency = entry.Art and 1 or 0
			entry.Button.TextColor3 = active and color or Theme.Colors.SubText
			if entry.Label then
				entry.Label.TextColor3 = active and color or Theme.Colors.SubText
			end
			if entry.Art then
				entry.Art.ImageColor3 = active and Color3.new(1, 1, 1) or Color3.fromRGB(205, 220, 235)
			end
			entry.Stroke.Color = color
			entry.Stroke.Transparency = active and 0.05 or 0.52
			entry.Stroke.Thickness = active and 2.5 or 1.5
		end
		foundOnlyButton.BackgroundColor3 = Theme.Colors.PanelAlt
		foundOnlyButton.BackgroundTransparency = foundOnlyArt and 1 or 0
		foundOnlyButton.TextColor3 = foundOnly and Theme.Colors.Success or Theme.Colors.SubText
		if foundOnlyLabel then
			foundOnlyLabel.TextColor3 = foundOnly and Theme.Colors.Success or Theme.Colors.SubText
		end
		if foundOnlyArt then
			foundOnlyArt.ImageColor3 = foundOnly and Color3.fromRGB(140, 255, 180) or Color3.new(1, 1, 1)
		end
		if foundOnlyStroke then
			foundOnlyStroke.Transparency = foundOnly and 0.05 or 0.5
			foundOnlyStroke.Thickness = foundOnly and 2.5 or 1.5
		end
	end

	local function refreshCardSelection()
		for stoneId, entry in pairs(cards) do
			local selected = selectedDefinition and selectedDefinition.Id == stoneId
			entry.Stroke.Thickness = selected and 3 or (entry.Discovered and 1.6 or 1.2)
			entry.Stroke.Transparency = selected and 0 or (entry.Discovered and 0.22 or 0.6)
			entry.Button.BackgroundTransparency = entry.Art and 1 or (selected and 0 or 0.08)
			if entry.Art then
				entry.Art.ImageColor3 = selected and Color3.fromRGB(225, 244, 255) or Color3.new(1, 1, 1)
			end
		end
	end

	local function updateDetails(definition)
		selectedDefinition = definition
		if not definition then
			detailStripe.BackgroundColor3 = Theme.Colors.Accent
			detailIcon.Text = "◆"
			detailModel:Set(nil)
			detailIcon.TextColor3 = Theme.Colors.Accent
			detailName.Text = "SELECT A STONE"
			detailRarity.Text = "Browse your collection"
			detailRarity.TextColor3 = Theme.Colors.SubText
			detailStats.Text = "Click a card to inspect its discovery status, drop chance, value, and owned count."
			detailHint.Text = "Roll stones at your factory to expand the index."
			refreshCardSelection()
			return
		end

		local discovered = isDiscovered(definition.Id)
		local color = discovered and Theme.RarityColor(definition.Rarity) or Theme.Colors.Disabled
		detailStripe.BackgroundColor3 = color
		detailIcon.TextColor3 = color
		detailIcon.Text = discovered and "" or "?"
		detailModel:Set(discovered and { Uid = definition.Id, Name = definition.Name, Rarity = definition.Rarity, Mutation = "None" } or nil)
		detailName.Text = discovered and string.upper(definition.Name) or "UNDISCOVERED STONE"
		detailRarity.Text = discovered and string.upper(definition.Rarity) or "LOCKED"
		detailRarity.TextColor3 = color

		if discovered then
			local count = ownedCount(definition.Id)
			detailStats.Text = string.format(
				"STONE VALUE     %s\nDROP CHANCE    %.6f%%\nPRICE              %s Credits\nOWNED           %d",
				Config.PowerText(definition.Power),
				definition.Chance or 0,
				commaNumber(definition.BasePrice),
				count
			)
			detailHint.Text = count > 0
				and "Owned copies can be managed from INVENTORY."
				or "Discovered before, but no copy is currently owned."
		else
			detailStats.Text = string.format(
				"RARITY TIER    %s\nSTATUS          Not discovered\n\nIts identity and value remain hidden.",
				string.upper(definition.Rarity)
			)
			detailHint.Text = "Keep rolling to find it."
		end
		refreshCardSelection()
	end

	local function clearCards()
		for _, child in ipairs(scroller:GetChildren()) do
			if not child:IsA("UIGridLayout") then
				child:Destroy()
			end
		end
		table.clear(cards)
	end

	local function buildCard(definition, order)
		local discovered = isDiscovered(definition.Id)
		local rarityColor = discovered and Theme.RarityColor(definition.Rarity) or Theme.Colors.Disabled
		local count = discovered and ownedCount(definition.Id) or 0
		local card = UIKit.Button({ Ornate = false,
			Name = "Stone_" .. definition.Id,
			Size = UDim2.fromScale(1, 1),
			Color = Theme.Colors.PanelAlt,
			HoverColor = Theme.Colors.PanelRaised,
			StrokeColor = rarityColor,
			Text = "",
			Corner = Theme.CornerSmall,
			LayoutOrder = order,
			Parent = scroller,
		})
		card.Name = "Stone_" .. definition.Id
		card.BackgroundTransparency = 0.08
		card.ClipsDescendants = true
		local stroke = card:FindFirstChildOfClass("UIStroke")
		local cardArt = addIndexArt(card, "CardArt", "StoneCard", Rect.new(104, 104, 685, 919), 0.18)
		if cardArt then
			card.BackgroundTransparency = 1
		end

		local stripe = UIKit.New("Frame", {
			Name = "RarityStripe",
			Size = UDim2.new(1, 0, 0, 4),
			BackgroundColor3 = rarityColor,
			BackgroundTransparency = discovered and 0 or 0.38,
			BorderSizePixel = 0,
			Parent = card,
		})
		local iconGlow = UIKit.New("Frame", {
			Name = "IconGlow",
			Size = UDim2.fromOffset(46, 46),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 16),
			BackgroundColor3 = rarityColor,
			BackgroundTransparency = discovered and 0.78 or 0.92,
			BorderSizePixel = 0,
			Parent = card,
		})
		UIKit.Corner(iconGlow, Theme.CornerPill)
		local iconLabel = UIKit.Label({
			Name = "Icon",
			Size = UDim2.fromScale(1, 1),
			Text = discovered and "◆" or "?",
			Font = Theme.Fonts.Heading,
			TextSize = discovered and 22 or 20,
			Color = rarityColor,
			AlignX = Enum.TextXAlignment.Center,
			Parent = iconGlow,
		})
		iconLabel.Name = "Icon"
		if discovered then
			-- The real stone, a little larger than its glow.
			iconLabel.Visible = false
			StoneIcon.New({ Size = UDim2.fromScale(1.3, 1.3), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = iconGlow })
				:Set({ Uid = definition.Id, Name = definition.Name, Rarity = definition.Rarity, Mutation = "None" })
		end
		local nameLabel = UIKit.Label({
			Name = "StoneName",
			Size = UDim2.new(1, -14, 0, 30),
			Position = UDim2.fromOffset(7, 66),
			Text = discovered and definition.Name or "???",
			Font = Theme.Fonts.SubHeading,
			TextSize = 9,
			Color = discovered and Theme.Colors.Text or Theme.Colors.MutedText,
			AlignX = Enum.TextXAlignment.Center,
			Wrapped = true,
			Parent = card,
		})
		nameLabel.Name = "StoneName"
		nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
		local rarityLabel = UIKit.Label({
			Name = "Rarity",
			Size = UDim2.new(1, -14, 0, 16),
			Position = UDim2.fromOffset(7, 98),
			Text = discovered and string.upper(definition.Rarity) or "UNDISCOVERED",
			Font = Theme.Fonts.SubHeading,
			TextSize = 7,
			Color = rarityColor,
			AlignX = Enum.TextXAlignment.Center,
			Parent = card,
		})
		rarityLabel.Name = "Rarity"
		local badge
		if count > 0 then
			badge = UIKit.New("TextLabel", {
				Name = "OwnedBadge",
				Size = UDim2.fromOffset(30, 18),
				Position = UDim2.new(1, -35, 0, 9),
				BackgroundColor3 = Theme.Colors.Success,
				BackgroundTransparency = 0.05,
				BorderSizePixel = 0,
				Text = "x" .. count,
				TextColor3 = Theme.Colors.Overlay,
				Font = Theme.Fonts.SubHeading,
				TextSize = 8,
				Parent = card,
			})
			UIKit.Corner(badge, Theme.CornerPill)
		end

		card.MouseButton1Click:Connect(function()
			updateDetails(definition)
		end)
		cards[definition.Id] = {
			Button = card,
			Stroke = stroke,
			Discovered = discovered,
			IconGlow = iconGlow,
			IconLabel = iconLabel,
			NameLabel = nameLabel,
			RarityLabel = rarityLabel,
			Badge = badge,
			Art = cardArt,
		}
	end

	local function matches(definition)
		local discovered = isDiscovered(definition.Id)
		if activeRarity ~= "All" and definition.Rarity ~= activeRarity then
			return false
		end
		if foundOnly and not discovered then
			return false
		end
		if query ~= "" then
			local haystack = discovered
				and (definition.Name .. " " .. definition.Rarity):lower()
				or "undiscovered locked"
			if not haystack:find(query, 1, true) then
				return false
			end
		end
		return true
	end

	local function refreshGrid()
		clearCards()
		local shown = 0
		for index, definition in ipairs(Config.Stones) do
			if matches(definition) then
				shown += 1
				buildCard(definition, index)
			end
		end
		resultsLabel.Text = string.format("%d STONE%s SHOWN", shown, shown == 1 and "" or "S")
		if shown == 0 then
			local empty = UIKit.Label({
				Name = "NoResults",
				Size = UDim2.fromOffset(240, 70),
				Text = "NO STONES MATCH\nTry another rarity or search.",
				Font = Theme.Fonts.SubHeading,
				TextSize = 10,
				Color = Theme.Colors.MutedText,
				AlignX = Enum.TextXAlignment.Center,
				Wrapped = true,
				Parent = scroller,
			})
			empty.LayoutOrder = 1
		end
		refreshCardSelection()
	end

	for order, rarityName in ipairs(RARITIES) do
		local color = rarityName == "All" and Theme.Colors.Accent or Theme.RarityColor(rarityName)
		local width = math.max(60, #rarityName * 7 + 24)
		local button = UIKit.Button({ Ornate = false,
			Name = "Filter_" .. rarityName,
			Size = UDim2.fromOffset(width, 28),
			Color = Theme.Colors.PanelAlt,
			StrokeColor = color,
			Text = string.upper(rarityName),
			TextColor = Theme.Colors.SubText,
			TextSize = 7,
			Corner = Theme.CornerPill,
			LayoutOrder = order,
			Parent = filters,
		})
		button.Name = "Filter_" .. rarityName
		local buttonArt = addIndexArt(button, "ButtonArt", "RarityButton", Rect.new(90, 45, 934, 204), 0.22)
		local buttonLabel
		if buttonArt then
			button.BackgroundTransparency = 1
			button.TextTransparency = 1
			button.ZIndex = 2
			buttonLabel = UIKit.Label({
				Name = "Caption",
				Size = UDim2.fromScale(1, 1),
				Text = string.upper(rarityName),
				Font = Theme.Fonts.SubHeading,
				TextSize = 8,
				Color = Theme.Colors.SubText,
				AlignX = Enum.TextXAlignment.Center,
				ZIndex = 3,
				Parent = button,
			})
			buttonLabel.Name = "Caption"
		end
		filterButtons[rarityName] = {
			Button = button,
			Stroke = button:FindFirstChildOfClass("UIStroke"),
			Width = width,
			Art = buttonArt,
			Label = buttonLabel,
		}
		button.MouseButton1Click:Connect(function()
			activeRarity = rarityName
			refreshFilterStyles()
			refreshGrid()
		end)
	end
	task.defer(function()
		filters.CanvasPosition = Vector2.zero
	end)

	foundOnlyButton.MouseButton1Click:Connect(function()
		foundOnly = not foundOnly
		refreshFilterStyles()
		refreshGrid()
	end)

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		query = searchBox.Text:lower():match("^%s*(.-)%s*$")
		refreshGrid()
	end)

	local function applyResponsiveLayout()
		local width = root.AbsoluteSize.X
		local height = root.AbsoluteSize.Y
		if width <= 0 or height <= 0 then return end

		local compact = width < 830
		local short = compact and height < 430
		local camera = workspace.CurrentCamera
		local viewportHeight = camera and camera.ViewportSize.Y or height
		local lowWide = not compact and viewportHeight < 520

		-- Keep desktop artwork comfortably framed instead of stretching edge-to-edge.
		-- Compact screens still use every available pixel for readability.
		if compact then
			shell.Size = UDim2.fromScale(1, 1)
			shell.Position = UDim2.fromScale(0.5, 0.5)
		else
			local modalWidth = math.min(width - 24, 880)
			local modalHeight = math.min(590, math.max(420, math.floor(viewportHeight - 12)))
			shell.Size = UDim2.fromOffset(math.floor(modalWidth), modalHeight)
			-- Index shares Inventory's modal layer and visual center.
			shell.Position = UDim2.fromScale(0.5, 0.5)
		end

		-- Restore the roomy desktop geometry before applying compact overrides.
		header.Size = UDim2.new(1, 0, 0, 76)
		title.Size = UDim2.new(0.62, 0, 0, 24)
		title.Position = UDim2.fromOffset(20, 11)
		title.TextSize = 16
		subtitle.Size = UDim2.new(0.62, 0, 0, 18)
		subtitle.Position = UDim2.fromOffset(20, 35)
		title.Visible = titleArt == nil
		subtitle.Visible = titleArt == nil
		if titleArt then
			titleArt.Size = UDim2.fromOffset(330, 72)
			titleArt.Position = UDim2.fromOffset(10, 1)
		end
		progressText.Size = UDim2.new(0.31, -54, 0, 20)
		progressText.Position = UDim2.new(0.66, 0, 0, 13)
		progressText.TextSize = 10
		progressTrack.Size = UDim2.new(0.31, -54, 0, 14)
		progressTrack.Position = UDim2.new(0.66, 0, 0, 35)
		closeButton.Size = UDim2.fromOffset(44, 44)
		closeButton.Position = UDim2.new(1, -56, 0, 11)

		toolbar.Size = UDim2.new(1, -32, 0, 86)
		toolbar.Position = UDim2.fromOffset(16, 78)
		filterLabel.Visible = true
		searchBox.Size = UDim2.fromOffset(260, 32)
		searchBox.Position = UDim2.new(1, -260, 0, 1)
		filters.Size = UDim2.new(1, 0, 0, 48)
		filters.Position = UDim2.fromOffset(0, 36)
		foundOnlyButton.Size = UDim2.fromOffset(98, 30)
		foundOnlyButton.Position = UDim2.new(1, -366, 0, 2)
		foundOnlyButton.Text = "FOUND ONLY"

		content.Size = UDim2.new(1, -32, 1, -178)
		content.Position = UDim2.fromOffset(16, 168)
		gridPanel.Size = UDim2.new(1, -230, 1, 0)
		resultsLabel.Size = UDim2.new(1, -20, 0, 24)
		resultsLabel.Position = UDim2.fromOffset(12, 6)
		resultsLabel.TextSize = 9
		scroller.Size = UDim2.new(1, -20, 1, -38)
		scroller.Position = UDim2.fromOffset(10, 32)

		details.Size = UDim2.new(0, 218, 1, 0)
		details.Position = UDim2.new(1, -218, 0, 0)
		detailStripe.Size = UDim2.new(1, 0, 0, 5)
		detailIcon.Size = UDim2.new(1, -28, 0, 74)
		detailIcon.Position = UDim2.fromOffset(14, 20)
		detailIcon.TextSize = 42
		detailName.Size = UDim2.new(1, -28, 0, 42)
		detailName.Position = UDim2.fromOffset(14, 98)
		detailName.TextSize = 13
		detailName.TextXAlignment = Enum.TextXAlignment.Center
		detailRarity.Size = UDim2.new(1, -28, 0, 20)
		detailRarity.Position = UDim2.fromOffset(14, 144)
		detailRarity.TextSize = 9
		detailRarity.TextXAlignment = Enum.TextXAlignment.Center
		detailDivider.Visible = true
		detailStats.Size = UDim2.new(1, -32, 0, 94)
		detailStats.Position = UDim2.fromOffset(16, 192)
		detailStats.TextSize = 10
		detailHint.Size = UDim2.new(1, -32, 0, 70)
		detailHint.Position = UDim2.new(0, 16, 1, -86)
		detailHint.TextSize = 9
		hintPanel.Size = UDim2.new(1, -24, 0, 72)
		hintPanel.Position = UDim2.new(0, 12, 1, -88)

		if short then
			header.Size = UDim2.new(1, 0, 0, 46)
			title.Size = UDim2.new(0.48, 0, 0, 18)
			title.Position = UDim2.fromOffset(14, 6)
			title.TextSize = 12
			subtitle.Visible = false
			if titleArt then
				titleArt.Size = UDim2.fromOffset(210, 46)
				titleArt.Position = UDim2.fromOffset(5, 0)
			end
			progressText.Size = UDim2.new(0.34, -42, 0, 16)
			progressText.Position = UDim2.new(0.58, 0, 0, 6)
			progressText.TextSize = 8
			progressTrack.Size = UDim2.new(0.34, -42, 0, 10)
			progressTrack.Position = UDim2.new(0.58, 0, 0, 25)
			closeButton.Size = UDim2.fromOffset(34, 34)
			closeButton.Position = UDim2.new(1, -42, 0, 5)

			toolbar.Size = UDim2.new(1, -24, 0, 56)
			toolbar.Position = UDim2.fromOffset(12, 48)
			filterLabel.Visible = false
			local searchWidth = math.clamp(width * 0.30, 132, 180)
			searchBox.Size = UDim2.fromOffset(searchWidth, 26)
			searchBox.Position = UDim2.new(1, -searchWidth, 0, 0)
			filters.Size = UDim2.new(1, -86, 0, 26)
			filters.Position = UDim2.fromOffset(0, 29)
			foundOnlyButton.Size = UDim2.fromOffset(80, 24)
			foundOnlyButton.Position = UDim2.new(1, -80, 0, 30)
			foundOnlyButton.Text = "FOUND"

			content.Size = UDim2.new(1, -24, 1, -112)
			content.Position = UDim2.fromOffset(12, 106)
			gridPanel.Size = UDim2.new(1, 0, 1, -78)
			resultsLabel.Size = UDim2.new(1, -16, 0, 18)
			resultsLabel.Position = UDim2.fromOffset(9, 3)
			resultsLabel.TextSize = 7
			scroller.Size = UDim2.new(1, -16, 1, -25)
			scroller.Position = UDim2.fromOffset(8, 21)

			details.Size = UDim2.new(1, 0, 0, 70)
			details.Position = UDim2.new(0, 0, 1, -70)
			detailStripe.Size = UDim2.new(1, 0, 0, 3)
			detailIcon.Size = UDim2.fromOffset(42, 40)
			detailIcon.Position = UDim2.fromOffset(8, 6)
			detailIcon.TextSize = 22
			detailName.Size = UDim2.new(0.34, -58, 0, 18)
			detailName.Position = UDim2.fromOffset(55, 8)
			detailName.TextSize = 9
			detailName.TextXAlignment = Enum.TextXAlignment.Left
			detailRarity.Size = UDim2.new(0.34, -58, 0, 14)
			detailRarity.Position = UDim2.fromOffset(55, 28)
			detailRarity.TextSize = 7
			detailRarity.TextXAlignment = Enum.TextXAlignment.Left
			detailDivider.Visible = false
			detailStats.Size = UDim2.new(0.58, -10, 0, 42)
			detailStats.Position = UDim2.new(0.42, 0, 0, 6)
			detailStats.TextSize = 7
			detailHint.Size = UDim2.new(1, -14, 0, 16)
			detailHint.Position = UDim2.new(0, 7, 1, -18)
			detailHint.TextSize = 6
			hintPanel.Size = UDim2.new(1, -12, 0, 18)
			hintPanel.Position = UDim2.new(0, 6, 1, -20)
		elseif compact then
			title.TextSize = 13
			title.Size = UDim2.new(0.58, 0, 0, 22)
			subtitle.Visible = titleArt == nil and width >= 560
			if titleArt then
				titleArt.Size = UDim2.fromOffset(280, 62)
				titleArt.Position = UDim2.fromOffset(8, 1)
			end
			progressText.Size = UDim2.new(0.35, -48, 0, 20)
			progressText.Position = UDim2.new(0.60, 0, 0, 13)
			progressTrack.Size = UDim2.new(0.35, -48, 0, 12)
			progressTrack.Position = UDim2.new(0.60, 0, 0, 36)
			local searchWidth = math.clamp(width * 0.34, 142, 190)
			searchBox.Size = UDim2.fromOffset(searchWidth, 34)
			searchBox.Position = UDim2.new(1, -searchWidth, 0, 0)
			filters.Size = UDim2.new(1, -104, 0, 34)
			foundOnlyButton.Size = UDim2.fromOffset(96, 30)
			foundOnlyButton.Position = UDim2.new(1, -96, 0, 42)
			foundOnlyButton.Text = "FOUND"
			gridPanel.Size = UDim2.new(1, 0, 1, -156)
			details.Size = UDim2.new(1, 0, 0, 146)
			details.Position = UDim2.new(0, 0, 1, -146)
			detailIcon.Size = UDim2.fromOffset(70, 62)
			detailIcon.Position = UDim2.fromOffset(12, 14)
			detailName.Size = UDim2.new(0.42, -16, 0, 38)
			detailName.Position = UDim2.fromOffset(82, 24)
			detailName.TextXAlignment = Enum.TextXAlignment.Left
			detailRarity.Size = UDim2.new(0.42, -16, 0, 18)
			detailRarity.Position = UDim2.fromOffset(82, 64)
			detailRarity.TextXAlignment = Enum.TextXAlignment.Left
			detailDivider.Visible = false
			detailStats.Size = UDim2.new(0.50, -18, 0, 92)
			detailStats.Position = UDim2.new(0.48, 4, 0, 18)
			detailStats.TextSize = 8
			detailHint.Size = UDim2.new(1, -24, 0, 30)
			detailHint.Position = UDim2.new(0, 12, 1, -34)
			detailHint.TextSize = 7
			hintPanel.Size = UDim2.new(1, -18, 0, 32)
			hintPanel.Position = UDim2.new(0, 9, 1, -35)
		end

		filterLayout.Padding = UDim.new(0, compact and 6 or 10)
		filterLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
		filterLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		filters.AutomaticCanvasSize = Enum.AutomaticSize.X
		filters.CanvasSize = UDim2.fromOffset(0, 0)
		filters.ScrollBarThickness = compact and 2 or 6
		filters.ScrollBarImageTransparency = compact and 0.2 or 0.05

		if searchArt then
			searchArt.Size = searchBox.Size
			searchArt.Position = searchBox.Position
		end
		if foundOnlyLabel then
			foundOnlyLabel.Text = foundOnlyButton.Text
			foundOnlyLabel.TextSize = short and 6 or 7
		end

		if lowWide then
			detailIcon.Size = UDim2.new(1, -28, 0, 46)
			detailIcon.Position = UDim2.fromOffset(14, 10)
			detailIcon.TextSize = 28
			detailName.Size = UDim2.new(1, -28, 0, 30)
			detailName.Position = UDim2.fromOffset(14, 58)
			detailName.TextSize = 11
			detailRarity.Size = UDim2.new(1, -28, 0, 18)
			detailRarity.Position = UDim2.fromOffset(14, 91)
			detailRarity.TextSize = 8
			detailDivider.Visible = false
			detailStats.Size = UDim2.new(1, -32, 0, 62)
			detailStats.Position = UDim2.fromOffset(16, 126)
			detailStats.TextSize = 8
			detailHint.Size = UDim2.new(1, -32, 0, 44)
			detailHint.Position = UDim2.new(0, 16, 1, -54)
			detailHint.TextSize = 7
			hintPanel.Size = UDim2.new(1, -24, 0, 48)
			hintPanel.Position = UDim2.new(0, 12, 1, -56)
		end

		for _, entry in pairs(filterButtons) do
			local filterWidth = compact and (short and 90 or 104) or 136
			local filterHeight = compact and (short and 24 or 28) or 34
			entry.Button.Size = UDim2.fromOffset(filterWidth, filterHeight)
			if entry.Label then
				entry.Label.TextSize = compact and (short and 6 or 7) or 8
			end
		end

		for _, entry in pairs(cards) do
			if short then
				entry.IconGlow.Size = UDim2.fromOffset(34, 34)
				entry.IconGlow.Position = UDim2.new(0.5, 0, 0, 6)
				entry.IconLabel.TextSize = 16
				entry.NameLabel.Size = UDim2.new(1, -12, 0, 21)
				entry.NameLabel.Position = UDim2.fromOffset(6, 42)
				entry.NameLabel.TextSize = 8
				entry.RarityLabel.Size = UDim2.new(1, -12, 0, 13)
				entry.RarityLabel.Position = UDim2.fromOffset(6, 66)
				entry.RarityLabel.TextSize = 6
				if entry.Badge then
					entry.Badge.Size = UDim2.fromOffset(24, 14)
					entry.Badge.Position = UDim2.new(1, -28, 0, 6)
					entry.Badge.TextSize = 6
				end
			elseif compact then
				entry.IconGlow.Size = UDim2.fromOffset(46, 46)
				entry.IconGlow.Position = UDim2.new(0.5, 0, 0, 16)
				entry.IconLabel.TextSize = entry.Discovered and 22 or 20
				entry.NameLabel.Size = UDim2.new(1, -14, 0, 30)
				entry.NameLabel.Position = UDim2.fromOffset(7, 66)
				entry.NameLabel.TextSize = 9
				entry.RarityLabel.Size = UDim2.new(1, -14, 0, 16)
				entry.RarityLabel.Position = UDim2.fromOffset(7, 98)
				entry.RarityLabel.TextSize = 7
				if entry.Badge then
					entry.Badge.Size = UDim2.fromOffset(30, 18)
					entry.Badge.Position = UDim2.new(1, -35, 0, 9)
					entry.Badge.TextSize = 8
				end
			else
				entry.IconGlow.Size = UDim2.fromOffset(44, 44)
				entry.IconGlow.Position = UDim2.new(0.5, 0, 0, 10)
				entry.IconLabel.TextSize = entry.Discovered and 21 or 19
				entry.NameLabel.Size = UDim2.new(1, -12, 0, 26)
				entry.NameLabel.Position = UDim2.fromOffset(6, 59)
				entry.NameLabel.TextSize = 8
				entry.RarityLabel.Size = UDim2.new(1, -12, 0, 15)
				entry.RarityLabel.Position = UDim2.fromOffset(6, 88)
				entry.RarityLabel.TextSize = 7
				if entry.Badge then
					entry.Badge.Size = UDim2.fromOffset(28, 15)
					entry.Badge.Position = UDim2.new(1, -32, 0, 7)
					entry.Badge.TextSize = 7
				end
			end
		end

		local function updateGridCellSize()
			local available = math.max(1, scroller.AbsoluteSize.X)
			local gap = compact and 9 or 10
			local target = short and 102 or (compact and 116 or 90)
			local columns = math.max(1, math.floor((available + gap) / (target + gap)))
			local filledWidth = math.floor((available - (columns - 1) * gap) / columns)
			local cellWidth = math.max(1, math.min(target, filledWidth))
			local cellHeight = short and 86 or (compact and 116 or 116)
			gridLayout.CellPadding = UDim2.fromOffset(gap, gap)
			gridLayout.CellSize = UDim2.fromOffset(cellWidth, cellHeight)
		end
		task.defer(updateGridCellSize)
		-- Recalculate after the panel's opening scale tween so temporary sizing
		-- cannot leave the cards wider than their intended proportions.
		task.delay(0.25, function()
			if root.Parent then
				updateGridCellSize()
			end
		end)
	end

	function screen:Refresh()
		local discoveredCount = 0
		for _, definition in ipairs(Config.Stones) do
			if isDiscovered(definition.Id) then
				discoveredCount += 1
			end
		end
		local total = #Config.Stones
		local ratio = total > 0 and discoveredCount / total or 0
		progressText.Text = string.format("%d / %d  •  %.0f%%", discoveredCount, total, ratio * 100)
		UIKit.Tween(progressFill, Theme.Tween.Normal, { Size = UDim2.fromScale(ratio, 1) })
		refreshFilterStyles()
		refreshGrid()
		updateDetails(selectedDefinition)
		applyResponsiveLayout()
	end

	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyResponsiveLayout)
	root:GetPropertyChangedSignal("Visible"):Connect(function()
		if root.Visible then
			shellScale.Scale = 0.975
			UIKit.Tween(shellScale, Theme.Tween.Pop, { Scale = 1 })
			screen:Refresh()
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not root.Visible then return end
		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
			close()
		end
	end)

	screen:Refresh()
	return screen
end

return StoneIndexScreen
