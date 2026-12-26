local Theme = require(script.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Components = require(script.Parent:WaitForChild("Components"))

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
		ZIndex = 1,
	})
	overlay.Parent = modalLayer
	overlay.MouseButton1Click:Connect(function()
		Modals.Close()
	end)

	host = UIKit.New("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 2,
	})
	host.Parent = modalLayer
end

function Modals.Close()
	if overlay then
		UIKit.Tween(overlay, Theme.Tween.Fast, { BackgroundTransparency = 1 })
	end
	task.delay(0.12, function()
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

	local panel = UIKit.Panel({
		Size = size,
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Color = Theme.Colors.Panel,
		Transparency = Theme.PanelTransparencyStrong,
		StrokeColor = Theme.Colors.StrokeLight,
		StrokeThickness = 2,
		Parent = host,
	})
	UIKit.Padding(panel, 20)
	UIKit.PopIn(panel)
	currentContent = panel
	return panel
end

local function closeButton(panel, onClose)
	local button = UIKit.Button({
		Size = UDim2.fromOffset(30, 30),
		Position = UDim2.new(1, -30, 0, 0),
		Color = Theme.Colors.PanelAlt,
		Text = "✕",
		Corner = Theme.CornerPill,
		Parent = panel,
	})
	button.MouseButton1Click:Connect(function()
		Modals.Close()
		if onClose then
			onClose()
		end
	end)
	return button
end

-- RollResultModal: the stone the server just revealed, with BUY / SKIP.
function Modals.OpenRollResult(result, callbacks)
	local rarityColor = Theme.RarityColor(result.Rarity)
	local panel = openWithPanel(UDim2.fromOffset(420, 420))
	closeButton(panel, callbacks.OnClose)

	UIKit.Label({
		Size = UDim2.new(1, -40, 0, 28),
		Text = "STONE REVEALED",
		Font = Theme.Fonts.Heading,
		TextSize = 13,
		Color = Theme.Colors.AccentAlt,
		Parent = panel,
	})

	local preview = UIKit.Panel({
		Size = UDim2.new(1, 0, 0, 140),
		Position = UDim2.fromOffset(0, 44),
		Color = rarityColor,
		Transparency = 0,
		Stroke = false,
		Parent = panel,
	})
	if Theme.HasGlow(result.Rarity) then
		UIKit.Stroke(preview, Color3.new(1, 1, 1), 3, 0.25)
	end
	UIKit.Label({
		Size = UDim2.fromScale(1, 1),
		Text = result.Rarity,
		Font = Theme.Fonts.Heading,
		TextSize = 19,
		Color = Theme.Colors.Overlay,
		AlignX = Enum.TextXAlignment.Center,
		Parent = preview,
	})

	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 26),
		Position = UDim2.fromOffset(0, 194),
		Text = result.Name,
		Font = Theme.Fonts.SubHeading,
		TextSize = 14,
		Parent = panel,
	})
	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 44),
		Position = UDim2.fromOffset(0, 224),
		Text = Components.TraitText(result.Traits),
		Color = Theme.Colors.SubText,
		TextSize = 10,
		Wrapped = true,
		Parent = panel,
	})
	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.fromOffset(0, 272),
		Text = string.format("Price: %d Credits", result.Price),
		Font = Theme.Fonts.SubHeading,
		Color = Theme.Colors.AccentAlt,
		TextSize = 11,
		Parent = panel,
	})

	local statusLabel = UIKit.Label({
		Size = UDim2.new(1, 0, 0, 20),
		Position = UDim2.fromOffset(0, 300),
		Text = "",
		Color = Theme.Colors.Danger,
		TextSize = 9,
		Wrapped = true,
		Parent = panel,
	})

	local buyButton = UIKit.Button({
		Size = UDim2.new(0.48, -6, 0, 46),
		Position = UDim2.fromOffset(0, 328),
		Color = Theme.Colors.Success,
		Text = "BUY",
		TextColor = Theme.Colors.Overlay,
		Parent = panel,
	})
	local skipButton = UIKit.Button({
		Size = UDim2.new(0.48, -6, 0, 46),
		Position = UDim2.new(0.52, 0, 0, 328),
		Color = Theme.Colors.PanelAlt,
		Text = "SKIP",
		Parent = panel,
	})

	buyButton.MouseButton1Click:Connect(function()
		UIKit.SetEnabled(buyButton, false)
		UIKit.SetEnabled(skipButton, false)
		local response = callbacks.OnBuy()
		if response and response.Ok then
			Modals.Close()
		else
			statusLabel.Text = response and response.Message or "Purchase failed."
			UIKit.SetEnabled(buyButton, true)
			UIKit.SetEnabled(skipButton, true)
		end
	end)
	skipButton.MouseButton1Click:Connect(function()
		callbacks.OnSkip()
		Modals.Close()
	end)
end

-- StoneDetailsModal. Upgrade/Fuse/Salvage/Favorite are intentionally
-- omitted: the server has no data or remotes for them yet.
function Modals.OpenStoneDetails(stone, context, callbacks)
	local rarityColor = Theme.RarityColor(stone.Rarity)
	local panel = openWithPanel(UDim2.fromOffset(420, 380))
	closeButton(panel, callbacks.OnClose)

	UIKit.Label({
		Size = UDim2.new(1, -40, 0, 26),
		Text = stone.Name,
		Font = Theme.Fonts.Heading,
		TextSize = 14,
		Parent = panel,
	})
	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 20),
		Position = UDim2.fromOffset(0, 28),
		Text = stone.Rarity,
		Color = rarityColor,
		Font = Theme.Fonts.SubHeading,
		TextSize = 10,
		Parent = panel,
	})

	local traitList = UIKit.New("Frame", {
		Size = UDim2.new(1, 0, 0, 100),
		Position = UDim2.fromOffset(0, 58),
		BackgroundTransparency = 1,
	})
	traitList.Parent = panel
	UIKit.ListLayout(traitList, Enum.FillDirection.Vertical, 6)

	for index, trait in ipairs(stone.Traits or {}) do
		local row = UIKit.Panel({
			Size = UDim2.new(1, 0, 0, 30),
			Color = Theme.Colors.PanelAlt,
			Stroke = false,
			Corner = Theme.CornerSmall,
			LayoutOrder = index,
			Parent = traitList,
		})
		UIKit.Label({
			Size = UDim2.new(1, -16, 1, 0),
			Position = UDim2.fromOffset(8, 0),
			Text = string.format("%s  —  %s", trait.Name, trait.Text),
			TextSize = 9,
			Parent = row,
		})
	end

	if context.EquippedSlot then
		UIKit.Label({
			Size = UDim2.new(1, 0, 0, 20),
			Position = UDim2.fromOffset(0, 168),
			Text = "Currently equipped in Slot " .. context.EquippedSlot,
			Color = Theme.Colors.Accent,
			TextSize = 9,
			Parent = panel,
		})
	end

	local statusLabel = UIKit.Label({
		Size = UDim2.new(1, 0, 0, 20),
		Position = UDim2.fromOffset(0, 192),
		Text = "",
		Color = Theme.Colors.Danger,
		TextSize = 9,
		Wrapped = true,
		Parent = panel,
	})

	local actionY = 220
	if context.EquippedSlot then
		local unequipButton = UIKit.Button({
			Size = UDim2.new(1, 0, 0, 44),
			Position = UDim2.fromOffset(0, actionY),
			Color = Theme.Colors.Danger,
			Text = "UNEQUIP",
			Parent = panel,
		})
		unequipButton.MouseButton1Click:Connect(function()
			local response = callbacks.OnUnequip(context.EquippedSlot)
			if response and response.Ok then
				Modals.Close()
			else
				statusLabel.Text = response and response.Message or "Could not unequip."
			end
		end)
	elseif context.HasFreeSlot or context.CanReplace then
		local equipButton = UIKit.Button({
			Size = UDim2.new(1, 0, 0, 44),
			Position = UDim2.fromOffset(0, actionY),
			Color = Theme.Colors.Success,
			TextColor = Theme.Colors.Overlay,
			Text = context.HasFreeSlot and "EQUIP" or "EQUIP (REPLACE SLOT 1)",
			Parent = panel,
		})
		equipButton.MouseButton1Click:Connect(function()
			local response = callbacks.OnEquip()
			if response and response.Ok then
				Modals.Close()
			else
				statusLabel.Text = response and response.Message or "Could not equip."
			end
		end)
	end
end

function Modals.OpenConfirmation(props)
	local panel = openWithPanel(UDim2.fromOffset(360, 200))
	closeButton(panel, props.OnCancel)

	UIKit.Label({
		Size = UDim2.new(1, -40, 0, 24),
		Text = props.Title or "Are you sure?",
		Font = Theme.Fonts.Heading,
		TextSize = 13,
		Parent = panel,
	})
	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 60),
		Position = UDim2.fromOffset(0, 32),
		Text = props.Message or "",
		Color = Theme.Colors.SubText,
		TextSize = 10,
		Wrapped = true,
		Parent = panel,
	})

	local confirmButton = UIKit.Button({
		Size = UDim2.new(0.48, -6, 0, 44),
		Position = UDim2.fromOffset(0, 108),
		Color = props.DangerConfirm and Theme.Colors.Danger or Theme.Colors.Success,
		TextColor = Theme.Colors.Overlay,
		Text = props.ConfirmText or "CONFIRM",
		Parent = panel,
	})
	local cancelButton = UIKit.Button({
		Size = UDim2.new(0.48, -6, 0, 44),
		Position = UDim2.new(0.52, 0, 0, 108),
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

return Modals
