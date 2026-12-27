-- Shared window chrome: the brass-and-navy frame artwork also used by the
-- Stone Index, a title, and the round close button.

local Theme = require(script.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Assets = require(script.Parent:WaitForChild("Assets"))

local Window = {}

Window.HeaderHeight = 72

-- Nine-slice values match StoneIndexScreen, which uses the same image.
local SLICE = Rect.new(58, 58, 966, 235)
local SLICE_SCALE = 0.42

-- A bare framed panel. props: Name, Size, MaxSize, Parent
function Window.Frame(props)
	local image = Assets.IndexImage("WindowFrame")
	local frame = UIKit.New("ImageLabel", {
		Name = props.Name or "Window",
		Size = props.Size,
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.Colors.Panel,
		BackgroundTransparency = image and 1 or 0.04,
		Image = image or "",
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = SLICE,
		SliceScale = SLICE_SCALE,
		Active = true,
		Parent = props.Parent,
	})
	if not image then
		UIKit.Corner(frame)
		UIKit.Stroke(frame, Theme.Colors.Accent, 2)
	end
	if props.MaxSize then
		UIKit.New("UISizeConstraint", { MaxSize = props.MaxSize, Parent = frame })
	end
	return frame
end

function Window.CloseButton(parent, onClose)
	local close = UIKit.New("ImageButton", {
		Name = "Close",
		Size = UDim2.fromOffset(44, 44),
		Position = UDim2.new(1, -64, 0, 16),
		BackgroundTransparency = 1,
		Image = Assets.IndexImage("CloseButton") or Assets.Inv("Close") or "",
		ScaleType = Enum.ScaleType.Fit,
		Parent = parent,
	})
	local scale = UIKit.New("UIScale", { Parent = close })
	close.MouseEnter:Connect(function()
		UIKit.Tween(scale, Theme.Tween.Fast, { Scale = 1.08 })
	end)
	close.MouseLeave:Connect(function()
		UIKit.Tween(scale, Theme.Tween.Fast, { Scale = 1 })
	end)
	close.MouseButton1Click:Connect(function()
		if onClose then
			onClose()
		end
	end)
	return close
end

-- A full screen window. props: Name, Title, MaxSize, OnClose, Parent
-- Returns the root to show or hide, the window, and a scrolling body.
function Window.New(props)
	-- ZIndex 0 keeps windows under the confirmation modal in the same layer.
	local root = UIKit.New("Frame", {
		Name = props.Name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 0,
		Parent = props.Parent,
	})
	local window = Window.Frame({
		-- The margins keep the HUD buttons reachable on small screens.
		Size = UDim2.new(1, -8, 1, -140),
		MaxSize = props.MaxSize,
		Parent = root,
	})
	local scale = UIKit.New("UIScale", { Parent = window })

	UIKit.Plaque({ Text = props.Title, Height = 60, Position = UDim2.fromOffset(20, 8), Parent = window })
	-- A thin gilded rule under the header.
	local rule = UIKit.New("Frame", {
		Size = UDim2.new(1, -56, 0, 2),
		Position = UDim2.fromOffset(28, Window.HeaderHeight + 1),
		BackgroundColor3 = Color3.fromRGB(214, 156, 58),
		BorderSizePixel = 0,
		Parent = window,
	})
	UIKit.New("UIGradient", {
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.7, 0.5), NumberSequenceKeypoint.new(1, 1) }),
		Parent = rule,
	})
	Window.CloseButton(window, props.OnClose)

	local body = UIKit.New("ScrollingFrame", {
		Name = "Body",
		Size = UDim2.new(1, -56, 1, -(Window.HeaderHeight + 36)),
		Position = UDim2.fromOffset(28, Window.HeaderHeight + 8),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.fromOffset(0, 0),
		Parent = window,
	})
	UIKit.Padding(body, 8, 4, 4)

	root:GetPropertyChangedSignal("Visible"):Connect(function()
		if root.Visible then
			scale.Scale = 0.9
			UIKit.Tween(scale, Theme.Tween.Pop, { Scale = 1 })
		end
	end)

	return root, window, body
end

return Window
