local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Format = require(script.Parent:WaitForChild("Format"))
local Window = require(script.Parent:WaitForChild("Window"))
local StoneIcon = require(script.Parent:WaitForChild("StoneIcon"))

local Modals = {}
local overlay, host
local currentContent

local function clearContent()
	if currentContent then
		currentContent:Destroy()
		currentContent = nil
	end
end

function Modals.Init(modalLayer)
	overlay = UIKit.New("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.Overlay,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Visible = false,
		-- Above every window in this layer, including the inventory.
		ZIndex = 20,
	})
	overlay.Parent = modalLayer
	overlay.MouseButton1Click:Connect(function()
		Modals.Close()
	end)

	host = UIKit.New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 21,
	})
	host.Parent = modalLayer
end

function Modals.IsOpen()
	return currentContent ~= nil
end

function Modals.Close()
	if overlay then
		UIKit.Tween(overlay, Theme.Tween.Fast, { BackgroundTransparency = 1 })
	end
	local closing = currentContent
	task.delay(0.12, function()
		-- Another pop-up may have opened in the meantime.
		if currentContent ~= closing then
			return
		end
		if overlay then
			overlay.Visible = false
		end
		if host then
			host.Visible = false
		end
		clearContent()
	end)
end

local function openWithPanel(size)
	clearContent()
	overlay.Visible = true
	overlay.BackgroundTransparency = 1
	UIKit.Tween(overlay, Theme.Tween.Normal, { BackgroundTransparency = 0.5 })
	host.Visible = true

	local frame = Window.Frame({ Name = "Modal", Size = size, Parent = host })
	UIKit.PopIn(frame)
	currentContent = frame
	return UIKit.New("Frame", {
		Name = "Inner",
		Size = UDim2.new(1, -72, 1, -68),
		Position = UDim2.fromOffset(36, 34),
		BackgroundTransparency = 1,
		Parent = frame,
	})
end

local function closeButton(panel, onClose)
	return Window.CloseButton(panel.Parent, function()
		Modals.Close()
		if onClose then
			onClose()
		end
	end)
end

-- StoneDetailsModal. callbacks: OnClose, OnEquip, OnUnequip, OnCrush, and
-- OnImprove(index or nil), which answers after the server did.
function Modals.OpenStoneDetails(stone, context, callbacks)
	local panel = openWithPanel(UDim2.fromOffset(540, 470))
	closeButton(panel, callbacks.OnClose)

	local icon = StoneIcon.New({ Size = UDim2.fromOffset(100, 100), Spin = true, Parent = panel })
	icon:Set(stone)
	local function headerLine(y, height, text, color, textSize)
		local label = UIKit.Label({
			Size = UDim2.new(1, -164, 0, height),
			Position = UDim2.fromOffset(116, y),
			Text = text,
			Font = Theme.Fonts.Heading,
			TextSize = textSize,
			Color = color,
			Truncate = Enum.TextTruncate.AtEnd,
			Parent = panel,
		})
		return label
	end
	local mutated = stone.Mutation and stone.Mutation ~= "None"
	headerLine(8, 28, stone.DisplayName or stone.Name, Theme.Colors.Text, 20)
	headerLine(38, 22, mutated and stone.Rarity .. "  •  " .. stone.Mutation or stone.Rarity, Theme.RarityColor(stone.Rarity), 15)
	headerLine(62, 24, Format.Odds(stone.Odds) or "Starter stone", Theme.Colors.AccentAlt, 17)
	headerLine(88, 20, Format.Power(stone) .. " in its machine", Theme.Colors.Warning, 15)

	local traitList = UIKit.New("Frame", {
		Size = UDim2.new(1, 0, 0, 116),
		Position = UDim2.fromOffset(0, 114),
		BackgroundTransparency = 1,
		Parent = panel,
	})
	UIKit.ListLayout(traitList, Enum.FillDirection.Vertical, 6)
	local statusLabel
	local function improveButton(parent, index, cost, text)
		local button = UIKit.Button({
			Size = UDim2.fromOffset(104, 28),
			Position = UDim2.new(1, -4, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Color = Theme.Colors.Magenta,
			TextColor = Theme.Colors.Overlay,
			Text = string.format("%s %d ◆", text, cost),
			TextSize = 13,
			Enabled = context.Shards >= cost,
			Parent = parent,
		})
		button.MouseButton1Click:Connect(function()
			if not UIKit.IsEnabled(button) then
				return
			end
			UIKit.SetEnabled(button, false)
			local response = callbacks.OnImprove(index)
			if statusLabel.Parent and not (response and response.Ok) then
				statusLabel.Text = response and response.Message or "That did not work."
				statusLabel.TextColor3 = Theme.Colors.Danger
			end
		end)
	end
	for index, trait in ipairs(stone.Traits or {}) do
		local special = Config.GetSpecialTrait(trait.Name)
		local row = UIKit.Panel({
			Size = UDim2.new(1, 0, 0, 34),
			Color = Theme.Colors.PanelAlt,
			Ornate = true,
			Stroke = special ~= nil,
			StrokeColor = special and special.Color,
			StrokeThickness = 2,
			Corner = Theme.CornerSmall,
			LayoutOrder = index,
			Parent = traitList,
		})
		UIKit.Label({
			Size = UDim2.new(0.42, 0, 1, 0),
			Position = UDim2.fromOffset(12, 0),
			Text = trait.DisplayName or trait.Name,
			Font = special and Theme.Fonts.Heading or nil,
			Color = special and special.Color or Theme.Colors.SubText,
			TextSize = 13,
			Parent = row,
		})
		UIKit.Label({
			Size = UDim2.new(0.58, Config.GetTraitCost(stone, index) and -136 or -24, 1, 0),
			Position = UDim2.new(0.42, 12, 0, 0),
			Text = special and special.Class .. " • " .. special.Text or trait.Text,
			Font = Theme.Fonts.SubHeading,
			Color = special and special.Color or Theme.Colors.Success,
			TextSize = 13,
			AlignX = Enum.TextXAlignment.Right,
			Truncate = Enum.TextTruncate.AtEnd,
			Parent = row,
		})
		local cost = Config.GetTraitCost(stone, index)
		if cost then
			improveButton(row, index, cost, "BETTER")
		end
	end
	local addCost = Config.GetTraitCost(stone)
	if addCost then
		local row = UIKit.New("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, LayoutOrder = 9, Parent = traitList })
		UIKit.Label({
			Size = UDim2.new(1, -124, 1, 0),
			Position = UDim2.fromOffset(12, 0),
			Text = #(stone.Traits or {}) == 0 and "No traits yet. Add a random one:" or "Room for one more random trait:",
			Color = Theme.Colors.MutedText,
			TextSize = 13,
			Parent = row,
		})
		improveButton(row, nil, addCost, "ADD")
	end

	local place = Config.GetBestMachine(stone)
	local worksIn = place == "Global" and "Fits both machines" or "Works best in the " .. place
	statusLabel = UIKit.Label({
		Size = UDim2.new(1, 0, 0, 22),
		Position = UDim2.fromOffset(0, 240),
		Text = context.EquippedSlot
			and string.format("In the %s, place %d", context.Machine, select(2, Config.GetSlotMachine(context.EquippedSlot)))
			or worksIn,
		Color = Theme.Colors.Accent,
		TextSize = 14,
		Parent = panel,
	})
	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 22),
		Position = UDim2.fromOffset(0, 262),
		Text = string.format("You have %d Shards ◆", context.Shards),
		Color = Theme.Colors.Magenta,
		TextSize = 14,
		Parent = panel,
	})
	-- from and width: the button's share of the row.
	local function actionButton(text, color, from, width, action, failText)
		local button = UIKit.Button({
			Size = UDim2.new(width, -6, 0, 52),
			Position = UDim2.new(from, 3, 0, 300),
			Color = color,
			TextColor = Theme.Colors.Overlay,
			Text = text,
			TextSize = 14,
			Parent = panel,
		})
		button.MouseButton1Click:Connect(function()
			local response = action()
			if response and response.Ok then
				Modals.Close()
			else
				statusLabel.Text = response and response.Message or failText
				statusLabel.TextColor3 = Theme.Colors.Danger
			end
		end)
	end
	if context.EquippedSlot then
		local other = context.Machine == "Extractor" and "Refinery" or "Extractor"
		actionButton("TAKE OUT", Theme.Colors.Danger, 0, 0.5, function()
			return callbacks.OnUnequip(context.EquippedSlot)
		end, "Could not take it out.")
		actionButton("MOVE TO " .. string.upper(other), Theme.Colors.Accent, 0.5, 0.5, function()
			return callbacks.OnEquip(other)
		end, "Could not move it.")
	else
		-- The machine its traits work in is the green one.
		for index, machine in ipairs(Config.SlotMachines) do
			local fits = place == machine or place == "Global"
			actionButton(string.upper(machine), fits and Theme.Colors.Success or Theme.Colors.PanelRaised, (index - 1) * 0.37, 0.37, function()
				return callbacks.OnEquip(machine)
			end, "Could not place it.")
		end
		actionButton(string.format("CRUSH\n+%d ◆", Config.GetShardYield(stone)), Theme.Colors.Warning, 0.74, 0.26, callbacks.OnCrush, "Could not crush it.")
	end
end

function Modals.OpenConfirmation(props)
	local panel = openWithPanel(UDim2.fromOffset(470, 270))
	closeButton(panel, props.OnCancel)

	UIKit.Label({
		Size = UDim2.new(1, -50, 0, 32),
		Text = props.Title or "Are you sure?",
		Font = Theme.Fonts.Heading,
		TextSize = 20,
		Color = Theme.Colors.AccentAlt,
		Parent = panel,
	})
	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 84),
		Position = UDim2.fromOffset(0, 44),
		Text = props.Message or "",
		Color = Theme.Colors.SubText,
		TextSize = 16,
		Wrapped = true,
		Parent = panel,
	})

	local confirmButton = UIKit.Button({
		Size = UDim2.new(0.5, -6, 0, 50),
		Position = UDim2.fromOffset(0, 142),
		TextSize = 16,
		Color = props.DangerConfirm and Theme.Colors.Danger or Theme.Colors.Success,
		TextColor = Theme.Colors.Overlay,
		Text = props.ConfirmText or "CONFIRM",
		Parent = panel,
	})
	local cancelButton = UIKit.Button({
		Size = UDim2.new(0.5, -6, 0, 50),
		Position = UDim2.new(0.5, 6, 0, 142),
		TextSize = 16,
		Color = Theme.Colors.PanelAlt,
		Text = props.CancelText or "CANCEL",
		Parent = panel,
	})

	confirmButton.MouseButton1Click:Connect(function()
		Modals.Close()
		if props.OnConfirm then
			props.OnConfirm()
		end
	end)
	cancelButton.MouseButton1Click:Connect(function()
		Modals.Close()
		if props.OnCancel then
			props.OnCancel()
		end
	end)
end

-- "While you were away". shift: { Credits, Minutes }.
function Modals.OpenNightShift(shift, onCollect)
	local panel = openWithPanel(UDim2.fromOffset(470, 290))
	UIKit.Plaque({ Text = "THE NIGHT SHIFT", Height = 64, Position = UDim2.new(0.5, 0, 0, -32), AnchorPoint = Vector2.new(0.5, 0.5), Parent = panel })
	local hours = shift.Minutes >= 60 and string.format("%d h %02d min", shift.Minutes // 60, shift.Minutes % 60) or string.format("%d min", shift.Minutes)
	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 44),
		Position = UDim2.fromOffset(0, 36),
		Text = string.format("Your factory kept going for %s, at half speed.", hours),
		TextSize = 16,
		Color = Theme.Colors.SubText,
		AlignX = Enum.TextXAlignment.Center,
		Wrapped = true,
		Parent = panel,
	})
	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 50),
		Position = UDim2.fromOffset(0, 86),
		Text = "+" .. Format.Credits(shift.Credits) .. " Credits",
		Font = Theme.Fonts.Heading,
		TextSize = 32,
		Color = Theme.Colors.Success,
		AlignX = Enum.TextXAlignment.Center,
		Parent = panel,
	})
	local collect = UIKit.Button({
		Size = UDim2.new(0.7, 0, 0, 54),
		Position = UDim2.new(0.15, 0, 0, 156),
		Color = Theme.Colors.Success,
		TextColor = Theme.Colors.Overlay,
		Text = "COLLECT",
		TextSize = 18,
		Parent = panel,
	})
	collect.MouseButton1Click:Connect(function()
		Modals.Close()
		onCollect()
	end)
end

return Modals
