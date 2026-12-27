local Theme = require(script.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local Components = {}

local function traitText(traits)
	local parts = {}
	for _, trait in ipairs(traits or {}) do
		table.insert(parts, trait.Text)
	end
	return table.concat(parts, "  •  ")
end
Components.TraitText = traitText

function Components.StoneCard(stone, onSelect, layoutOrder)
	local rarityColor = Theme.RarityColor(stone.Rarity)
	local glow = Theme.HasGlow(stone.Rarity)

	local card = UIKit.Button({
		Size = UDim2.fromScale(1, 1),
		Color = Theme.Colors.PanelAlt,
		StrokeColor = rarityColor,
		Text = "",
		Corner = Theme.CornerSmall,
		LayoutOrder = layoutOrder,
	})
	card.AutoButtonColor = false

	local stripe = UIKit.Panel({
		Size = UDim2.new(1, 0, 0, 6),
		Color = rarityColor,
		Transparency = 0,
		Stroke = false,
		Corner = UDim.new(0, 3),
		Parent = card,
	})
	stripe.Position = UDim2.fromOffset(0, 0)

	if glow then
		local strokeGlow = card:FindFirstChildOfClass("UIStroke")
		if strokeGlow then
			strokeGlow.Thickness = 2
			strokeGlow.Transparency = 0.1
		end
	end

	UIKit.Padding(card, 10, 14, 8, 8, 8)

	local content = UIKit.New("Frame", { Size = UDim2.new(1, 0, 1, -6), Position = UDim2.fromOffset(0, 6), BackgroundTransparency = 1 })
	content.Parent = card
	UIKit.ListLayout(content, Enum.FillDirection.Vertical, 4, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 18),
		Text = stone.Name,
		Font = Theme.Fonts.SubHeading,
		TextSize = 10,
		Truncate = Enum.TextTruncate.AtEnd,
		Parent = content,
	})
	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 14),
		Text = stone.Rarity,
		Color = rarityColor,
		Font = Theme.Fonts.SubHeading,
		TextSize = 9,
		Parent = content,
	})
	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 32),
		Text = traitText(stone.Traits),
		Color = Theme.Colors.SubText,
		Font = Theme.Fonts.Body,
		TextSize = 8,
		Wrapped = true,
		AlignY = Enum.TextYAlignment.Top,
		Parent = content,
	})

	card.MouseButton1Click:Connect(function()
		if onSelect then
			onSelect(stone)
		end
	end)

	return card
end

function Components.EquippedSlot(slotIndex, stone, onClick)
	local hasStone = stone ~= nil
	local color = hasStone and Theme.RarityColor(stone.Rarity) or Theme.Colors.Stroke

	local slot = UIKit.Button({
		Size = UDim2.fromOffset(72, 72),
		Color = hasStone and Theme.Colors.PanelAlt or Theme.Colors.Panel,
		StrokeColor = color,
		Text = "",
		Corner = Theme.CornerSmall,
	})
	slot.AutoButtonColor = false

	if hasStone then
		UIKit.Label({
			Size = UDim2.new(1, -8, 0, 16),
			Position = UDim2.fromOffset(4, 4),
			Text = stone.Rarity,
			Color = color,
			Font = Theme.Fonts.SubHeading,
			TextSize = 8,
			Parent = slot,
		})
		UIKit.Label({
			Size = UDim2.new(1, -8, 0, 36),
			Position = UDim2.fromOffset(4, 22),
			Text = stone.Name,
			Font = Theme.Fonts.Body,
			TextSize = 8,
			Wrapped = true,
			AlignY = Enum.TextYAlignment.Top,
			Parent = slot,
		})
	else
		UIKit.Label({
			Size = UDim2.fromScale(1, 1),
			Text = "Slot " .. slotIndex .. "\nEmpty",
			Color = Theme.Colors.MutedText,
			Font = Theme.Fonts.Body,
			TextSize = 9,
			AlignX = Enum.TextXAlignment.Center,
			Wrapped = true,
			Parent = slot,
		})
	end

	slot.MouseButton1Click:Connect(function()
		if onClick then
			onClick(slotIndex, stone)
		end
	end)

	return slot
end

function Components.FilterChip(text, color, onToggle)
	local active = false
	local chip = UIKit.Button({
		Size = UDim2.fromOffset(math.max(68, #text * 8 + 24), 26),
		Color = Theme.Colors.PanelAlt,
		StrokeColor = color or Theme.Colors.Stroke,
		Text = "",
		Corner = Theme.CornerPill,
	})
	chip.AutoButtonColor = false
	UIKit.Padding(chip, 0, 0, 0, 12, 12)
	local label = UIKit.Label({
		Size = UDim2.fromScale(1, 1),
		Text = text,
		Color = Theme.Colors.SubText,
		Font = Theme.Fonts.SubHeading,
		TextSize = Theme.TextSizes.Small,
		AlignX = Enum.TextXAlignment.Center,
		Parent = chip,
	})

	local function refresh()
		if active then
			UIKit.Tween(chip, Theme.Tween.Fast, { BackgroundColor3 = color or Theme.Colors.Accent })
			label.TextColor3 = Theme.Colors.Overlay
		else
			UIKit.Tween(chip, Theme.Tween.Fast, { BackgroundColor3 = Theme.Colors.PanelAlt })
			label.TextColor3 = Theme.Colors.SubText
		end
	end

	chip.MouseButton1Click:Connect(function()
		active = not active
		refresh()
		if onToggle then
			onToggle(active)
		end
	end)

	local function setActive(value)
		active = value and true or false
		refresh()
	end

	return chip, setActive
end

-- Circular icon button matching the mockup's top-left cluster and
-- right-side navigation. Renders the uploaded art when Assets has an ID
-- for `iconKey`, otherwise a colored disc with a text glyph.
function Components.IconButton(props)
	local Assets = require(script.Parent:WaitForChild("Assets"))
	local size = props.Size or 58
	local accent = props.Accent or Theme.Colors.Accent
	local image = Assets.Image(props.IconKey)

	-- Uploaded artwork already includes its own ring, label and badge,
	-- so when an image exists we render it bare and skip our own chrome.
	local baked = image ~= nil and Assets.HasBakedLabel(props.IconKey)
	local showLabel = props.Label and not baked
	local showBadge = props.Badge and not (image and Assets.HasBakedBadge(props.IconKey))

	local holder = UIKit.New("Frame", {
		Size = UDim2.fromOffset(size, size + (showLabel and 16 or 0)),
		BackgroundTransparency = 1,
		LayoutOrder = props.LayoutOrder,
		Name = props.Name or "IconButton",
	})

	local button = UIKit.Button({
		Size = UDim2.fromOffset(size, size),
		Color = props.Color or Theme.Colors.Panel,
		StrokeColor = accent,
		StrokeThickness = 2,
		Stroke = not image,
		Ornate = false,
		Text = "",
		Corner = Theme.CornerPill,
		Parent = holder,
	})
	button.BackgroundTransparency = image and 1 or 0.08

	if image then
		local img = Instance.new("ImageLabel")
		img.Name = "Art"
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = image
		img.ScaleType = Enum.ScaleType.Fit
		img.Parent = button
	else
		UIKit.Label({
			Size = UDim2.fromScale(1, 1),
			Text = Assets.Glyph(props.IconKey),
			Color = accent,
			Font = Theme.Fonts.Heading,
			TextSize = math.floor(size * 0.3),
			AlignX = Enum.TextXAlignment.Center,
			Parent = button,
		})
	end

	if showLabel then
		UIKit.Label({
			Size = UDim2.new(1, 0, 0, 14),
			Position = UDim2.fromOffset(0, size + 1),
			Text = props.Label,
			Color = Theme.Colors.Text,
			Font = Theme.Fonts.Heading,
			TextSize = 8,
			AlignX = Enum.TextXAlignment.Center,
			Parent = holder,
		})
	end

	if showBadge then
		local badge = UIKit.Panel({
			Size = UDim2.fromOffset(16, 16),
			Position = UDim2.fromOffset(size - 16, 0),
			Color = Theme.Colors.Danger,
			Transparency = 0,
			Corner = Theme.CornerPill,
			Stroke = false,
			Parent = holder,
		})
		UIKit.Label({
			Size = UDim2.fromScale(1, 1),
			Text = props.Badge,
			Font = Theme.Fonts.Heading,
			TextSize = 8,
			AlignX = Enum.TextXAlignment.Center,
			Parent = badge,
		})
	end

	if props.OnClick then
		button.MouseButton1Click:Connect(props.OnClick)
	end

	holder.Parent = props.Parent
	return holder, button
end

-- Resource pill for the top-center cluster.
function Components.ResourcePill(props)
	local Assets = require(script.Parent:WaitForChild("Assets"))
	local accent = props.Accent or Theme.Colors.Accent

	local pill = UIKit.Panel({
		Size = UDim2.fromOffset(props.Width or 130, 40),
		Color = Theme.Colors.Panel,
		Transparency = 0.05,
		StrokeColor = accent,
		StrokeThickness = 2,
		Corner = Theme.CornerPill,
		LayoutOrder = props.LayoutOrder,
		Parent = props.Parent,
	})

	local icon
	local image = Assets.Image(props.IconKey)
	if image then
		icon = Instance.new("ImageLabel")
		icon.Size = UDim2.fromOffset(30, 30)
		icon.Position = UDim2.fromOffset(3, 5)
		icon.BackgroundTransparency = 1
		icon.Image = image
		icon.ScaleType = Enum.ScaleType.Fit
		icon.Parent = pill
	else
		icon = UIKit.Panel({
			Size = UDim2.fromOffset(30, 30),
			Position = UDim2.fromOffset(4, 5),
			Color = accent,
			Transparency = 0,
			Corner = Theme.CornerPill,
			Stroke = false,
			Parent = pill,
		})
		UIKit.Label({
			Size = UDim2.fromScale(1, 1),
			Text = Assets.Glyph(props.IconKey),
			Color = Theme.Colors.Overlay,
			Font = Theme.Fonts.Heading,
			TextSize = 11,
			AlignX = Enum.TextXAlignment.Center,
			Parent = icon,
		})
	end

	local valueLabel = UIKit.Label({
		Size = UDim2.new(1, -44, 1, 0),
		Position = UDim2.fromOffset(38, 0),
		Text = props.Text or "0",
		Font = Theme.Fonts.Heading,
		TextSize = 12,
		AlignX = Enum.TextXAlignment.Center,
		Parent = pill,
	})

	return pill, valueLabel
end

-- Bottom-left currency bar. Uses the full "Money counter" artwork
-- (coin + bar + plus) as the background, with the value laid over the
-- bar region. Falls back to a drawn pill when the art is missing.
function Components.CurrencyBar(props)
	local Assets = require(script.Parent:WaitForChild("Assets"))
	local width = props.Width or 300
	local height = props.Height or 62
	local image = Assets.Image("MoneyCounter")

	local holder = UIKit.New("Frame", {
		Size = UDim2.fromOffset(width, height),
		BackgroundTransparency = 1,
		Name = "CurrencyBar",
		Parent = props.Parent,
	})

	local valueLabel

	if image then
		local art = Instance.new("ImageLabel")
		art.Name = "Art"
		art.Size = UDim2.fromScale(1, 1)
		art.BackgroundTransparency = 1
		art.Image = image
		art.ScaleType = Enum.ScaleType.Fit
		art.Parent = holder

		-- The bar sits between the coin (left) and the plus (right).
		valueLabel = UIKit.Label({
			Size = UDim2.new(0.24, 0, 0.42, 0),
			Position = UDim2.new(0.405, 0, 0.29, 0),
			Text = "0",
			Font = Theme.Fonts.Heading,
			TextSize = 12,
			Color = Theme.Colors.Success,
			AlignX = Enum.TextXAlignment.Center,
			Parent = art,
		})
		valueLabel.TextScaled = true
	else
		local pill = UIKit.Panel({
			Size = UDim2.fromScale(1, 1),
			Color = Theme.Colors.Panel,
			Transparency = 0.05,
			StrokeColor = Theme.Colors.AccentAlt,
			StrokeThickness = 2,
			Corner = Theme.CornerPill,
			Parent = holder,
		})
		valueLabel = UIKit.Label({
			Size = UDim2.new(1, -20, 1, 0),
			Position = UDim2.fromOffset(10, 0),
			Text = "0",
			Font = Theme.Fonts.Heading,
			TextSize = 12,
			Color = Theme.Colors.AccentAlt,
			AlignX = Enum.TextXAlignment.Center,
			Parent = pill,
		})
	end

	return holder, valueLabel
end

return Components
