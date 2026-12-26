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

-- StoneDetailsModal. Upgrade/Fuse/Salvage/Favorite are intentionally
-- omitted: the server has no data or remotes for them yet.
function Modals.OpenStoneDetails(stone, context, callbacks)
	local panel = openWithPanel(UDim2.fromOffset(500, 400))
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

	local traitList = UIKit.New("Frame", {
		Size = UDim2.new(1, 0, 0, 116),
		Position = UDim2.fromOffset(0, 114),
		BackgroundTransparency = 1,
		Parent = panel,
	})
	UIKit.ListLayout(traitList, Enum.FillDirection.Vertical, 6)
	if #(stone.Traits or {}) == 0 then
		UIKit.Label({
			Size = UDim2.new(1, 0, 0, 34),
			Text = "This stone has no traits.",
			Color = Theme.Colors.MutedText,
			TextSize = 14,
			Parent = traitList,
		})
	end
	for index, trait in ipairs(stone.Traits or {}) do
		local special = Config.GetSpecialTrait(trait.Name)
		local row = UIKit.Panel({
			Size = UDim2.new(1, 0, 0, 34),
			Color = Theme.Colors.PanelAlt,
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
			Size = UDim2.new(0.58, -24, 1, 0),
			Position = UDim2.new(0.42, 12, 0, 0),
			Text = special and special.Class .. " • " .. special.Text or trait.Text,
			Font = Theme.Fonts.SubHeading,
			Color = special and special.Color or Theme.Colors.Success,
			TextSize = 13,
			AlignX = Enum.TextXAlignment.Right,
			Parent = row,
		})
	end

	local place = stone.PreferredAssignment or stone.Assignment or "Global"
	local worksIn = place == "Global" and "Works for the whole factory" or "Works in: " .. place
	local statusLabel = UIKit.Label({
		Size = UDim2.new(1, 0, 0, 22),
		Position = UDim2.fromOffset(0, 240),
		Text = context.EquippedSlot
			and string.format("In slot %d, used by: %s", context.EquippedSlot, stone.Assignment or "Global")
			or worksIn,
		Color = Theme.Colors.Accent,
		TextSize = 14,
		Parent = panel,
	})
	local function actionButton(text, color, action, failText)
		local button = UIKit.Button({
			Size = UDim2.new(1, 0, 0, 50),
			Position = UDim2.fromOffset(0, 272),
			Color = color,
			TextColor = Theme.Colors.Overlay,
			Text = text,
			TextSize = 16,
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
		actionButton("UNEQUIP", Theme.Colors.Danger, function()
			return callbacks.OnUnequip(context.EquippedSlot)
		end, "Could not unequip.")
	elseif context.HasFreeSlot or context.CanReplace then
		actionButton(context.HasFreeSlot and "EQUIP" or "EQUIP (REPLACE SLOT 1)", Theme.Colors.Success, callbacks.OnEquip, "Could not equip.")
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
		Size = UDim2.new(1, 0, 0, 70),
		Position = UDim2.fromOffset(0, 50),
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

return Modals
