-- Right-side circular navigation matching the mockup, with a hover
-- flyout that names the screen and describes it.

local Theme = require(script.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Components = require(script.Parent:WaitForChild("Components"))

local Navigation = {}

local ITEMS = {
	{ Id = "Roll", Label = "ROLL", IconKey = "Roll", Accent = Theme.Colors.Magenta, Blurb = "Pull the lever" },
	{ Id = "Factory", Label = "FACTORY", IconKey = "Factory", Accent = Theme.Colors.AccentAlt, Blurb = "Manage your production" },
	{ Id = "Index", Label = "INDEX", IconKey = "Index", Accent = Theme.Colors.Accent, Blurb = "Your stone collection" },
}

function Navigation.New(parent, onSelect)
	local root = UIKit.New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = parent,
	})

	local column = UIKit.New("Frame", {
		Size = UDim2.fromOffset(104, 210),
		Position = UDim2.new(1, -112, 0.5, -170),
		BackgroundTransparency = 1,
		Parent = root,
	})
	UIKit.ListLayout(column, Enum.FillDirection.Vertical, 12, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)

	-- Hover flyout, sits to the left of the column.
	local flyout = UIKit.Panel({
		Size = UDim2.fromOffset(216, 62),
		Position = UDim2.new(1, -334, 0.5, -100),
		Color = Theme.Colors.Panel,
		Transparency = 0.05,
		StrokeColor = Theme.Colors.AccentAlt,
		StrokeThickness = 2,
		Visible = false,
		Parent = root,
	})
	UIKit.Padding(flyout, 10)
	local flyTitle = UIKit.Label({
		Size = UDim2.new(1, 0, 0, 18),
		Text = "",
		Font = Theme.Fonts.Heading,
		TextSize = 16,
		Color = Theme.Colors.AccentAlt,
		Parent = flyout,
	})
	local flyBlurb = UIKit.Label({
		Size = UDim2.new(1, 0, 0, 16),
		Position = UDim2.fromOffset(0, 23),
		Text = "",
		TextSize = 13,
		Color = Theme.Colors.SubText,
		Parent = flyout,
	})

	local entries = {}
	local selected

	local function style(id)
		local e = entries[id]
		if not e then return end
		local isSel = id == selected
		local stroke = e.Button:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Thickness = isSel and 3.5 or 2
			stroke.Transparency = isSel and 0 or 0.35
		end
		UIKit.Tween(e.Button, Theme.Tween.Fast, {
			BackgroundTransparency = isSel and 0 or 0.25,
		})
	end

	local Assets = require(script.Parent:WaitForChild("Assets"))
	for index, item in ipairs(ITEMS) do
		-- Skip entries with no uploaded artwork rather than showing a
		-- drawn placeholder next to the finished icons.
		if not Assets.Image(item.IconKey) then
			continue
		end
		local holder, button = Components.IconButton({
			IconKey = item.IconKey,
			Accent = item.Accent,
			Size = 88,
			LayoutOrder = index,
			Parent = column,
			OnClick = function()
				if onSelect then onSelect(item.Id) end
			end,
		})

		button.MouseEnter:Connect(function()
			flyTitle.Text = item.Label
			flyBlurb.Text = item.Blurb
			flyout.Visible = true
		end)
		button.MouseLeave:Connect(function()
			flyout.Visible = false
		end)

		entries[item.Id] = { Holder = holder, Button = button }
	end

	local nav = { Instance = root }

	function nav:SetSelected(id)
		selected = id
		for itemId in pairs(entries) do
			style(itemId)
		end
	end

	function nav:SetLayout(isMobile)
		if isMobile then
			-- Bottom row on phones, away from the safe-area edges.
			column.Size = UDim2.fromOffset(260, 84)
			column.Position = UDim2.new(0.5, -130, 1, -104)
			flyout.Visible = false
		else
			column.Size = UDim2.fromOffset(104, 210)
			column.Position = UDim2.new(1, -112, 0.5, -170)
		end
		local layout = column:FindFirstChildOfClass("UIListLayout")
		if layout then
			layout.FillDirection = isMobile and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical
		end
	end

	return nav
end

return Navigation
