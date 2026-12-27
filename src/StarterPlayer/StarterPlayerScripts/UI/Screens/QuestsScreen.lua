-- Quests window: the current customer's order and today's three tasks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))
local Format = require(script.Parent.Parent:WaitForChild("Format"))
local Window = require(script.Parent.Parent:WaitForChild("Window"))
local StateStore = require(script.Parent.Parent:WaitForChild("StateStore"))
local RemoteBridge = require(script.Parent.Parent:WaitForChild("RemoteBridge"))
local Notifications = require(script.Parent.Parent:WaitForChild("Notifications"))

local QuestsScreen = {}

local BUTTON_WIDTH = 128

local function report(response)
	if response and response.Ok then
		Notifications.Push("Success", response.Message, 5)
	else
		Notifications.Push("Error", (response and response.Message) or "That did not work. Please try again.")
	end
end

local function rewardText(item)
	return string.format("%s Credits  •  %d Shard%s", Format.Credits(item.Credits), item.Shards, item.Shards == 1 and "" or "s")
end

local function card(parent, height, accent, order)
	local panel = UIKit.Panel({
		Size = UDim2.new(1, -4, 0, height),
		Ornate = true,
		StrokeColor = accent,
		LayoutOrder = order,
		Parent = parent,
	})
	UIKit.Padding(panel, 14)
	return panel
end

local function textLine(parent, y, height, props)
	return UIKit.Label({
		Size = UDim2.new(1, -(BUTTON_WIDTH + 14), 0, height),
		Position = UDim2.fromOffset(0, y),
		Font = props.Font,
		TextSize = props.TextSize,
		Color = props.Color,
		Text = props.Text,
		Truncate = Enum.TextTruncate.AtEnd,
		RichText = true,
		Parent = parent,
	})
end

local function progressBar(parent, y, color)
	return UIKit.Bar({
		Size = UDim2.new(1, -(BUTTON_WIDTH + 14), 0, 20),
		Position = UDim2.fromOffset(0, y),
		Color = color,
		Parent = parent,
	})
end

local function claimButton(parent, onClick)
	local button = UIKit.Button({
		Size = UDim2.fromOffset(BUTTON_WIDTH, 44),
		Position = UDim2.fromScale(1, 0.5),
		AnchorPoint = Vector2.new(1, 0.5),
		Color = Theme.Colors.Success,
		TextColor = Theme.Colors.Overlay,
		TextSize = 15,
		Parent = parent,
	})
	button.MouseButton1Click:Connect(function()
		if UIKit.IsEnabled(button) then
			onClick()
		end
	end)
	return button
end

local function setClaim(button, item)
	local ready = not item.Claimed and item.Count >= item.Goal
	button.Text = item.Claimed and "DONE" or ready and "CLAIM" or string.format("%d / %d", item.Count, item.Goal)
	button.TextColor3 = ready and Theme.Colors.Overlay or Theme.Colors.Text
	UIKit.SetEnabled(button, ready)
end

-- How many rewards are waiting, for the badge on the QUESTS button.
function QuestsScreen.CountReady()
	local quests = StateStore.Snapshot.Quests or {}
	local ready = quests.Order and quests.Order.Count >= quests.Order.Goal and 1 or 0
	for _, item in ipairs(quests.Tasks or {}) do
		if not item.Claimed and item.Count >= item.Goal then
			ready += 1
		end
	end
	return ready
end

function QuestsScreen.New(parent, options)
	local root, _, body = Window.New({
		Name = "QuestsScreen",
		Title = "QUESTS",
		MaxSize = Vector2.new(680, 600),
		OnClose = options and options.OnClose,
		Parent = parent,
	})
	UIKit.ListLayout(body, Enum.FillDirection.Vertical, 10)

	local waiting = UIKit.Label({
		Size = UDim2.new(1, 0, 0, 60),
		Text = "Finish the tutorial first. The customers will come by themselves.",
		TextSize = 16,
		Color = Theme.Colors.SubText,
		Wrapped = true,
		LayoutOrder = 0,
		Parent = body,
	})

	-- Special order
	local order = card(body, 142, Theme.Colors.AccentAlt, 1)
	local customer = textLine(order, 0, 24, { Font = Theme.Fonts.Heading, TextSize = 18, Color = Theme.Colors.AccentAlt })
	local line = textLine(order, 24, 20, { TextSize = 14, Color = Theme.Colors.SubText })
	local wish = textLine(order, 48, 22, { Font = Theme.Fonts.SubHeading, TextSize = 16 })
	local orderBar, setOrderBar = progressBar(order, 70, Theme.Colors.AccentAlt)
	local orderReward = textLine(order, 94, 20, { TextSize = 14, Color = Theme.Colors.Success })
	local orderClaim = claimButton(order, function()
		report(RemoteBridge.RequestClaimQuest("Order"))
	end)
	orderClaim.Position = UDim2.fromScale(1, 0.32)
	local skip = UIKit.Button({
		Size = UDim2.fromOffset(BUTTON_WIDTH, 32),
		Position = UDim2.fromScale(1, 0.8),
		AnchorPoint = Vector2.new(1, 0.5),
		Color = Theme.Colors.PanelRaised,
		Text = "PASS ON",
		TextSize = 13,
		Parent = order,
	})
	skip.MouseButton1Click:Connect(function()
		report(RemoteBridge.RequestSkipOrder())
	end)

	local heading = UIKit.Label({
		Size = UDim2.new(1, 0, 0, 26),
		Font = Theme.Fonts.Heading,
		TextSize = 17,
		Color = Theme.Colors.Accent,
		LayoutOrder = 2,
		Parent = body,
	})
	local tasks = {}
	for index = 1, 3 do
		local panel = card(body, 88, Theme.Colors.Accent, 2 + index)
		tasks[index] = {
			Panel = panel,
			Text = textLine(panel, 0, 22, { Font = Theme.Fonts.SubHeading, TextSize = 16 }),
			SetBar = select(2, progressBar(panel, 22, Theme.Colors.Accent)),
			Reward = textLine(panel, 42, 20, { TextSize = 14, Color = Theme.Colors.Success }),
			Claim = claimButton(panel, function()
				report(RemoteBridge.RequestClaimQuest(index))
			end),
		}
	end

	local screen = { Instance = root }

	local function updateClock()
		local quests = StateStore.Snapshot.Quests or {}
		local left = math.max(0, (quests.DayEnds or 0) - workspace:GetServerTimeNow())
		heading.Text = string.format("Today's tasks  •  new ones in %d h %02d min", left // 3600, left % 3600 // 60)
	end

	function screen:Refresh()
		local quests = StateStore.Snapshot.Quests or {}
		local started = quests.Tasks ~= nil
		waiting.Visible = not started
		order.Visible = started
		heading.Visible = started
		local wanted = quests.Order
		customer.Text = wanted and wanted.Customer or "Nobody at the counter"
		line.Text = wanted and '"' .. wanted.Line .. '"' or "The next customer is on the way."
		for _, object in ipairs({ wish, orderBar, orderReward, orderClaim, skip }) do
			object.Visible = wanted ~= nil
		end
		if wanted then
			local material = Config.GetMaterialStone(wanted.Material)
			wish.Text = string.format('Sell %d refined <font color="#%s">%s</font>', wanted.Goal, material.Color:Lerp(Color3.new(1, 1, 1), 0.25):ToHex(), material.Name .. (wanted.Goal == 1 and "" or "s"))
			setOrderBar(wanted.Count / wanted.Goal)
			orderReward.Text = rewardText(wanted)
			setClaim(orderClaim, wanted)
		end
		for index, view in ipairs(tasks) do
			local item = (quests.Tasks or {})[index]
			view.Panel.Visible = item ~= nil
			if item then
				view.Text.Text = item.Text
				view.SetBar(item.Count / item.Goal)
				view.Reward.Text = rewardText(item)
				setClaim(view.Claim, item)
			end
		end
		updateClock()
	end

	task.spawn(function()
		while root.Parent do
			task.wait(20)
			if root.Visible then
				updateClock()
			end
		end
	end)
	screen:Refresh()
	return screen
end

return QuestsScreen
