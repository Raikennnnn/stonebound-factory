local TweenService = game:GetService("TweenService")
local Theme = require(script.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local Notifications = {}
local layer

local KIND_STYLE = {
	Success = { Color = Theme.Colors.Success, Icon = "+" },
	Error = { Color = Theme.Colors.Danger, Icon = "!" },
	Warning = { Color = Theme.Colors.Warning, Icon = "!" },
	Info = { Color = Theme.Colors.Accent, Icon = "i" },
	Rare = { Color = Theme.Colors.AccentAlt, Icon = "!" },
}

function Notifications.Init(notificationLayer)
	layer = notificationLayer
	UIKit.ListLayout(layer, Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom)
end

function Notifications.Push(kind, text, duration)
	if not layer then
		return
	end
	local style = KIND_STYLE[kind] or KIND_STYLE.Info
	duration = duration or 3.5

	local toast = UIKit.Panel({
		Size = UDim2.new(0, 300, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Color = Theme.Colors.PanelRaised,
		Transparency = Theme.PanelTransparencyStrong,
		Ornate = true,
		StrokeColor = style.Color,
		StrokeThickness = 2,
		Corner = Theme.CornerSmall,
		Parent = layer,
		LayoutOrder = -math.floor(os.clock() * 1000),
	})
	UIKit.Padding(toast, 12)

	local row = UIKit.New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	})
	row.Parent = toast
	UIKit.ListLayout(row, Enum.FillDirection.Horizontal, 10, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	local badge = UIKit.Panel({
		Size = UDim2.fromOffset(26, 26),
		Color = style.Color,
		Transparency = 0,
		Corner = Theme.CornerPill,
		Stroke = false,
		Parent = row,
	})
	UIKit.Label({
		Size = UDim2.fromScale(1, 1),
		Text = style.Icon,
		Color = Theme.Colors.Overlay,
		Font = Theme.Fonts.Heading,
		TextSize = 16,
		AlignX = Enum.TextXAlignment.Center,
		Parent = badge,
	})

	UIKit.Label({
		Size = UDim2.new(1, -38, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = text,
		Color = Theme.Colors.Text,
		Font = Theme.Fonts.SubHeading,
		TextSize = 14,
		Wrapped = true,
		Parent = row,
	})

	local scale = Instance.new("UIScale")
	scale.Scale = 0.9
	scale.Parent = toast
	UIKit.Tween(scale, Theme.Tween.Pop, { Scale = 1 })

	task.delay(duration, function()
		if not toast or not toast.Parent then
			return
		end
		local outTween = TweenService:Create(toast, Theme.Tween.Normal, { BackgroundTransparency = 1 })
		outTween:Play()
		outTween.Completed:Connect(function()
			toast:Destroy()
		end)
	end)
end

return Notifications
