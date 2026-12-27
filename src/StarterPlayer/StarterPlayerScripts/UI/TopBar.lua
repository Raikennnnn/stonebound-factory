-- Top-left action cluster, top-center resource pills, top-right logo.
-- Replaces the old full-width HUD bar so the 3D lot stays visible.

local Theme = require(script.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Assets = require(script.Parent:WaitForChild("Assets"))
local Components = require(script.Parent:WaitForChild("Components"))
local StateStore = require(script.Parent:WaitForChild("StateStore"))

local TopBar = {}

local function flash(label)
	UIKit.Tween(label, Theme.Tween.Fast, { TextColor3 = Theme.Colors.AccentAlt })
	task.delay(0.18, function()
		if label and label.Parent then
			UIKit.Tween(label, Theme.Tween.Normal, { TextColor3 = Theme.Colors.Text })
		end
	end)
end

function TopBar.New(parent, callbacks)
	local root = UIKit.New("Frame", {
		Size = UDim2.new(1, 0, 0, 90),
		BackgroundTransparency = 1,
		Parent = parent,
	})

	-- Top-left cluster: MENU / INVENTORY / QUESTS / SETTINGS
	local leftCluster = UIKit.New("Frame", {
		Size = UDim2.fromOffset(360, 76),
		Position = UDim2.fromOffset(228, 2),
		BackgroundTransparency = 1,
		Parent = root,
	})
	UIKit.ListLayout(leftCluster, Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

	Components.IconButton({
		IconKey = "Menu", Label = "MENU", Accent = Theme.Colors.StrokeLight, Size = 70,
		LayoutOrder = 1, Parent = leftCluster, OnClick = callbacks.OnMenu,
	})
	Components.IconButton({
		IconKey = "Inventory", Label = "INVENTORY", Accent = Theme.Colors.AccentAlt, Size = 70,
		LayoutOrder = 2, Parent = leftCluster, OnClick = callbacks.OnInventory,
	})
	local quests = Components.IconButton({
		IconKey = "Quests", Label = "QUESTS", Accent = Theme.Colors.Warning, Badge = "!", Size = 70,
		LayoutOrder = 3, Parent = leftCluster, OnClick = callbacks.OnQuests,
	})
	Components.IconButton({
		IconKey = "Settings", Label = "SETTINGS", Accent = Theme.Colors.StrokeLight, Size = 70,
		LayoutOrder = 4, Parent = leftCluster, OnClick = callbacks.OnSettings,
	})

	-- Rewards waiting to be collected.
	local questBadge = UIKit.Panel({
		Size = UDim2.fromOffset(24, 24),
		Position = UDim2.fromOffset(-2, -2),
		Color = Theme.Colors.Success,
		Transparency = 0,
		Corner = Theme.CornerPill,
		StrokeColor = Theme.Colors.Overlay,
		Parent = quests,
	})
	questBadge.ZIndex = 5
	questBadge.Visible = false
	local questCount = UIKit.Label({
		Size = UDim2.fromScale(1, 1),
		Font = Theme.Fonts.Heading,
		TextSize = 14,
		Color = Theme.Colors.Overlay,
		AlignX = Enum.TextXAlignment.Center,
		Parent = questBadge,
	})

	-- Top-right logo
	local logoHolder = UIKit.New("Frame", {
		Size = UDim2.fromOffset(210, 62),
		Position = UDim2.new(1, -224, 0, 12),
		BackgroundTransparency = 1,
		Parent = root,
	})
	-- Real logo art only. Until an ID exists in Assets.Icons.Logo this
	-- corner stays empty rather than showing placeholder text.
	local logoImage = Assets.Image("Logo")
	if logoImage then
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = logoImage
		img.ScaleType = Enum.ScaleType.Fit
		img.Parent = logoHolder
	else
		logoHolder.Visible = false
	end

	local bar = { Instance = root }

	function bar:Refresh()
		-- The drawn resource pills were removed pending real artwork.
		-- Credits are shown by the bottom-left CurrencyBar; Ore and
		-- Factory Level currently have no on-screen readout.
		return StateStore.GetTraitTotals()
	end

	function bar:SetQuestsReady(count)
		questBadge.Visible = count > 0
		questCount.Text = tostring(count)
	end

	function bar:SetCompact(isMobile)
		leftCluster.Position = UDim2.fromOffset(isMobile and 180 or 228, 2)
		logoHolder.Visible = not isMobile
		root.Size = UDim2.new(1, 0, 0, isMobile and 70 or 64)
	end

	bar:Refresh()
	return bar
end

return TopBar
