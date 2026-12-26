-- Small reusable builder toolkit so screens/components don't duplicate
-- boilerplate Instance-creation and lightweight tween code.

local TweenService = game:GetService("TweenService")
local Theme = require(script.Parent:WaitForChild("Theme"))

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

-- Panel: rounded, stroked, translucent container so the 3D lot behind
-- the HUD stays visible.
function UIKit.Panel(props)
	props = props or {}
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
		button.TextTransparency = entry.Enabled and 0 or 0.4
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
