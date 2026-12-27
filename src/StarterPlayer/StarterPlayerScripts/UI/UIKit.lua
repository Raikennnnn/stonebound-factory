-- Small reusable builder toolkit so screens/components don't duplicate
-- boilerplate Instance-creation and lightweight tween code.

local TweenService = game:GetService("TweenService")
local Theme = require(script.Parent:WaitForChild("Theme"))
local Assets = require(script.Parent:WaitForChild("Assets"))

local UIKit = {}

-- Roblox Instances reject arbitrary fields, so per-button enabled state
-- lives in this weak-keyed side table.
local buttonState = setmetatable({}, { __mode = "k" })

function UIKit.New(className, props, children)
	local object = Instance.new(className)
	for key, value in pairs(props or {}) do
		if key ~= "Parent" then
			object[key] = value
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = object
	end
	if props and props.Parent then
		object.Parent = props.Parent
	end
	return object
end

function UIKit.Corner(parent, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or Theme.Corner
	corner.Parent = parent
	return corner
end

function UIKit.Stroke(parent, color, thickness, transparency)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or Theme.Colors.Stroke
	stroke.Thickness = thickness or 1
	stroke.Transparency = transparency or 0
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

function UIKit.Padding(parent, all, top, bottom, left, right)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, top or all or 0)
	pad.PaddingBottom = UDim.new(0, bottom or all or 0)
	pad.PaddingLeft = UDim.new(0, left or all or 0)
	pad.PaddingRight = UDim.new(0, right or all or 0)
	pad.Parent = parent
	return pad
end

function UIKit.Gradient(parent, colorSequence, rotation, transparency)
	local gradient = Instance.new("UIGradient")
	gradient.Color = colorSequence
	gradient.Rotation = rotation or 90
	if transparency then
		gradient.Transparency = transparency
	end
	gradient.Parent = parent
	return gradient
end

function UIKit.ListLayout(parent, direction, padding, alignX, alignY)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = direction or Enum.FillDirection.Vertical
	layout.Padding = UDim.new(0, padding or Theme.Gap)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	if alignX then
		layout.HorizontalAlignment = alignX
	end
	if alignY then
		layout.VerticalAlignment = alignY
	end
	layout.Parent = parent
	return layout
end

function UIKit.GridLayout(parent, cellSize, padding)
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = cellSize
	layout.CellPadding = UDim2.fromOffset(padding or Theme.Gap, padding or Theme.Gap)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = parent
	return layout
end

function UIKit.Tween(object, info, goal)
	local tween = TweenService:Create(object, info, goal)
	tween:Play()
	return tween
end

function UIKit.FadeIn(object, duration)
	local info = TweenInfo.new(duration or 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local targetTransparency = object.BackgroundTransparency
	object.BackgroundTransparency = 1
	UIKit.Tween(object, info, { BackgroundTransparency = targetTransparency })
end

function UIKit.PopIn(object)
	local scale = Instance.new("UIScale")
	scale.Scale = 0.85
	scale.Parent = object
	UIKit.Tween(scale, Theme.Tween.Pop, { Scale = 1 })
	return scale
end

-- The Stone Index artwork, cut so its corners keep their shape at any size.
local ART = {
	GridPanel = { Slice = Rect.new(47, 38, 977, 251), Scale = 0.34 },
	StoneCard = { Slice = Rect.new(104, 104, 685, 919), Scale = 0.13 },
	DetailsPanel = { Slice = Rect.new(89, 89, 660, 934), Scale = 0.2 },
	-- Pills: the whole end keeps its shape, so they scale with their height.
	RarityButton = { Slice = Rect.new(130, 124, 894, 125), Height = 249 },
	ProgressTrack = { Slice = Rect.new(76, 42, 948, 43), Height = 86 },
}

-- An image of the artwork, or nil when it has not been uploaded.
function UIKit.Art(key, props)
	local image = Assets.IndexImage(key)
	if not image then
		return nil
	end
	local art = UIKit.New("ImageLabel", {
		Name = key,
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundTransparency = 1,
		Image = image,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = ART[key].Slice,
		SliceScale = props.Scale or ART[key].Scale or 0.2,
		Visible = props.Visible,
		ZIndex = props.ZIndex,
		LayoutOrder = props.LayoutOrder,
		ClipsDescendants = props.ClipsDescendants,
	})
	art.Parent = props.Parent
	if ART[key].Height then
		local function fit()
			art.SliceScale = math.max(0.02, art.AbsoluteSize.Y / ART[key].Height)
		end
		art:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		fit()
	end
	return art
end

-- The brass name plate of the Stone Index with any text on it. The picture
-- has other words baked into its middle, so only the ends and one empty
-- column between them are used.
function UIKit.Plaque(props)
	local height = props.Height or 58
	local textSize = math.floor(height * 0.42)
	local text = UIKit.Label({
		Size = UDim2.new(0, 0, 1, -math.floor(height * 0.06)),
		AutomaticSize = Enum.AutomaticSize.X,
		Text = props.Text,
		Font = Enum.Font.GothamBlack,
		TextSize = textSize,
		Color = Color3.new(1, 1, 1),
		AlignX = Enum.TextXAlignment.Center,
		ZIndex = 3,
	})
	local plaque = UIKit.New("Frame", {
		Name = "Plaque",
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundTransparency = 1,
		ZIndex = props.ZIndex or 2,
		Parent = props.Parent,
	})
	local image = Assets.IndexImage("TitlePlaque")
	local cap = math.floor(height * 75 / 222)
	if image then
		local function strip(size, position, from, width)
			UIKit.New("ImageLabel", {
				Size = size, Position = position, BackgroundTransparency = 1, Image = image,
				ImageRectOffset = Vector2.new(from, 0), ImageRectSize = Vector2.new(width, 222),
				ScaleType = Enum.ScaleType.Stretch, ZIndex = 1, Parent = plaque,
			})
		end
		strip(UDim2.new(1, -2 * cap + 2, 1, 0), UDim2.fromOffset(cap - 1, 0), 78, 10)
		strip(UDim2.new(0, cap, 1, 0), UDim2.new(), 0, 75)
		strip(UDim2.new(0, cap, 1, 0), UDim2.new(1, -cap, 0, 0), 949, 75)
	end
	UIKit.Gradient(text, ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 242, 180)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 204, 84)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(214, 138, 34)),
	}), 90)
	UIKit.New("UIStroke", { Color = Color3.fromRGB(40, 24, 8), Thickness = 1.5, Parent = text })
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Position = UDim2.fromScale(0.5, 0.5)
	text.Parent = plaque
	local function fit()
		plaque.Size = UDim2.fromOffset(math.max(props.MinWidth or 190, text.TextBounds.X + cap * 2 + 26), height)
	end
	text:GetPropertyChangedSignal("TextBounds"):Connect(fit)
	fit()
	return plaque
end

-- A progress bar in the jeweled track. Returns the holder and a function
-- (share, color). props: Size, Position, AnchorPoint, Color, Segments, Parent
function UIKit.Bar(props)
	local holder = UIKit.New("Frame", {
		Name = "Bar",
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundTransparency = 1,
		LayoutOrder = props.LayoutOrder,
		Parent = props.Parent,
	})
	local height = props.Size.Y.Offset
	local art = UIKit.Art("ProgressTrack", { Parent = holder })
	local inset = art and math.ceil(height * 78 / 86) or 0
	local channel = UIKit.New("Frame", {
		Size = UDim2.new(1, -2 * inset, art and 0.36 or 1, 0),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(8, 14, 30),
		BackgroundTransparency = art and 1 or 0,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = holder,
	})
	local fill = UIKit.New("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = props.Color, BorderSizePixel = 0, ZIndex = 2, Parent = channel })
	UIKit.Corner(fill, UDim.new(0, 3))
	UIKit.Gradient(fill, ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 170)), 90)
	for index = 1, (props.Segments or 1) - 1 do
		UIKit.New("Frame", {
			Size = UDim2.new(0, 2, 1, 2),
			Position = UDim2.new(index / props.Segments, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.fromRGB(10, 18, 40),
			BorderSizePixel = 0,
			ZIndex = 3,
			Parent = channel,
		})
	end
	return holder, function(share, color)
		fill.BackgroundColor3 = color or props.Color
		fill.Visible = share > 0
		UIKit.Tween(fill, Theme.Tween.Normal, { Size = UDim2.fromScale(math.clamp(share, 0, 1), 1) })
	end
end

-- Panel: rounded, stroked, translucent container so the 3D lot behind
-- the HUD stays visible. props.Ornate: true or the name of an Index artwork
-- to use its frame instead, with StrokeColor as a soft accent line.
function UIKit.Panel(props)
	props = props or {}
	if props.Ornate then
		local art = UIKit.Art(props.Ornate == true and "GridPanel" or props.Ornate, {
			Size = props.Size, Position = props.Position, AnchorPoint = props.AnchorPoint, Visible = props.Visible, ZIndex = props.ZIndex,
			LayoutOrder = props.LayoutOrder, ClipsDescendants = props.ClipsDescendants, Parent = props.Parent,
		})
		if art then
			if props.AutomaticSize then
				art.AutomaticSize = props.AutomaticSize
			end
			if props.StrokeColor then
				art.ImageColor3 = Color3.new(1, 1, 1):Lerp(props.StrokeColor, 0.25)
			end
			return art
		end
	end
	local transparency = props.Transparency
	if transparency == nil then
		transparency = Theme.PanelTransparency
	end
	local frame = UIKit.New("Frame", {
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundColor3 = props.Color or Theme.Colors.Panel,
		BackgroundTransparency = transparency,
		BorderSizePixel = 0,
		Visible = props.Visible,
		ZIndex = props.ZIndex,
		LayoutOrder = props.LayoutOrder,
		ClipsDescendants = props.ClipsDescendants,
	})
	UIKit.Corner(frame, props.Corner or Theme.Corner)
	if props.Stroke ~= false then
		UIKit.Stroke(frame, props.StrokeColor or Theme.Colors.Stroke, props.StrokeThickness or 1.5, props.StrokeTransparency or 0.35)
	end
	if props.AutomaticSize then
		frame.AutomaticSize = props.AutomaticSize
	end
	frame.Parent = props.Parent
	return frame
end

function UIKit.Label(props)
	props = props or {}
	local label = UIKit.New("TextLabel", {
		Size = props.Size or UDim2.new(1, 0, 0, 24),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundTransparency = 1,
		Text = props.Text or "",
		TextColor3 = props.Color or Theme.Colors.Text,
		Font = props.Font or Theme.Fonts.Body,
		TextSize = props.TextSize or Theme.TextSizes.Body,
		TextXAlignment = props.AlignX or Enum.TextXAlignment.Left,
		TextYAlignment = props.AlignY or Enum.TextYAlignment.Center,
		TextWrapped = props.Wrapped,
		TextTruncate = props.Truncate,
		RichText = props.RichText,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
	})
	if props.AutomaticSize then
		label.AutomaticSize = props.AutomaticSize
	end
	label.Parent = props.Parent
	return label
end

function UIKit.Button(props)
	props = props or {}
	local baseColor = props.Color or Theme.Colors.PanelRaised
	local hoverColor = props.HoverColor or baseColor:Lerp(Color3.new(1, 1, 1), 0.08)
	local disabledColor = Theme.Colors.Disabled

	local button = UIKit.New("TextButton", {
		Size = props.Size or UDim2.new(1, 0, 0, 44),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundColor3 = baseColor,
		BorderSizePixel = 0,
		Text = props.Text or "",
		TextColor3 = props.TextColor or Theme.Colors.Text,
		Font = props.Font or Theme.Fonts.SubHeading,
		TextSize = props.TextSize or Theme.TextSizes.Button,
		AutoButtonColor = false,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
	})
	UIKit.Corner(button, props.Corner or Theme.CornerSmall)
	if props.Stroke ~= false then
		UIKit.Stroke(button, props.StrokeColor or Theme.Colors.Stroke, 1.5, 0.4)
	end
	if props.AutomaticSize then
		button.AutomaticSize = props.AutomaticSize
	end

	-- Glowing brass-tipped frame, with the button's color as a glossy inside.
	-- The frame covers the button's own text, so a caption repeats it.
	local art, fill, caption
	if props.Stroke ~= false and props.Ornate ~= false then
		art = UIKit.Art("RarityButton", { ZIndex = 1, Parent = button })
	end
	if art then
		local stroke = button:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke:Destroy()
		end
		button.BackgroundTransparency = 1
		fill = UIKit.New("Frame", {
			Size = UDim2.new(1, -18, 0.66, 0),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = baseColor,
			BorderSizePixel = 0,
			Visible = props.Color ~= nil and props.Color ~= Theme.Colors.PanelRaised and props.Color ~= Theme.Colors.PanelAlt,
			ZIndex = 2,
			Parent = button,
		})
		UIKit.Corner(fill, Theme.CornerPill)
		UIKit.Gradient(fill, ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.48, Color3.fromRGB(214, 214, 222)),
			ColorSequenceKeypoint.new(0.52, Color3.fromRGB(176, 176, 190)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(140, 140, 160)),
		}), 90)
		caption = UIKit.Label({
			Size = UDim2.new(1, -20, 1, 0),
			Position = UDim2.fromOffset(10, 0),
			Font = props.Font or Theme.Fonts.Heading,
			AlignX = Enum.TextXAlignment.Center,
			ZIndex = 3,
			Parent = button,
		})
		local function mirror()
			caption.Text = button.Text
			caption.TextSize = button.TextSize
			caption.TextColor3 = fill.Visible and button.TextColor3 or Theme.Colors.Text
			fill.BackgroundColor3 = button.BackgroundColor3
		end
		for _, property in ipairs({ "Text", "TextSize", "TextColor3", "BackgroundColor3" }) do
			button:GetPropertyChangedSignal(property):Connect(mirror)
		end
		mirror()
	end

	local enabled = props.Enabled
	if enabled == nil then
		enabled = true
	end

	local function isEnabled()
		local entry = buttonState[button]
		return entry and entry.Enabled
	end

	local function applyState()
		local entry = buttonState[button]
		if not entry then
			return
		end
		local color = entry.Enabled and entry.BaseColor or entry.DisabledColor
		UIKit.Tween(button, Theme.Tween.Fast, { BackgroundColor3 = color })
		button.Active = entry.Enabled
		button.AutoButtonColor = false
		button.TextTransparency = art and 1 or entry.Enabled and 0 or 0.4
		if art then
			caption.TextTransparency = entry.Enabled and 0 or 0.25
			art.ImageColor3 = entry.Enabled and Color3.new(1, 1, 1) or Color3.fromRGB(140, 146, 165)
			fill.BackgroundTransparency = entry.Enabled and 0 or 0.65
		end
	end

	buttonState[button] = {
		Enabled = enabled,
		BaseColor = baseColor,
		HoverColor = hoverColor,
		DisabledColor = disabledColor,
		Apply = applyState,
	}

	button.Destroying:Connect(function()
		buttonState[button] = nil
	end)

	button.MouseEnter:Connect(function()
		if isEnabled() then
			UIKit.Tween(button, Theme.Tween.Fast, { BackgroundColor3 = hoverColor })
		end
	end)
	button.MouseLeave:Connect(function()
		if isEnabled() then
			UIKit.Tween(button, Theme.Tween.Fast, { BackgroundColor3 = baseColor })
		end
	end)
	button.MouseButton1Down:Connect(function()
		if isEnabled() then
			UIKit.Tween(button, Theme.Tween.Fast, { BackgroundColor3 = baseColor:Lerp(Color3.new(0, 0, 0), 0.15) })
		end
	end)
	button.MouseButton1Up:Connect(function()
		if isEnabled() then
			UIKit.Tween(button, Theme.Tween.Fast, { BackgroundColor3 = hoverColor })
		end
	end)

	applyState()
	if art then
		button.BackgroundTransparency = 1
	end
	button.Parent = props.Parent
	return button
end

function UIKit.SetEnabled(button, value)
	local entry = buttonState[button]
	if not entry then
		return
	end
	entry.Enabled = value and true or false
	entry.Apply()
end

function UIKit.IsEnabled(button)
	local entry = buttonState[button]
	return entry ~= nil and entry.Enabled
end

function UIKit.Pill(props)
	props = props or {}
	local pill = UIKit.Panel({
		Size = props.Size or UDim2.fromOffset(70, 22),
		Color = props.Color or Theme.Colors.PanelRaised,
		Corner = Theme.CornerPill,
		Stroke = false,
		Parent = props.Parent,
		LayoutOrder = props.LayoutOrder,
	})
	UIKit.Label({
		Size = UDim2.fromScale(1, 1),
		Text = props.Text or "",
		Color = props.TextColor or Theme.Colors.Text,
		Font = Theme.Fonts.SubHeading,
		TextSize = props.TextSize or Theme.TextSizes.Small,
		AlignX = Enum.TextXAlignment.Center,
		Parent = pill,
	})
	return pill
end

return UIKit
