-- Bottom-center stone hotbar. Bought stones fill it in order; once it is full
-- the bag button shows how many more are waiting in the inventory.

local UserInputService = game:GetService("UserInputService")
local Theme = require(script.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Assets = require(script.Parent:WaitForChild("Assets"))
local StoneIcon = require(script.Parent:WaitForChild("StoneIcon"))
local Format = require(script.Parent:WaitForChild("Format"))
local StateStore = require(script.Parent:WaitForChild("StateStore"))

local Hotbar = {}

local MAX_SLOTS = 9
local MIN_SLOTS = 3
local SLOT_SIZE = 64
local GAP = 6
local KEYS = {
	Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three,
	Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six,
	Enum.KeyCode.Seven, Enum.KeyCode.Eight, Enum.KeyCode.Nine,
}

local function smallLabel(parent, position, size, props)
	local label = UIKit.Label({
		Size = size,
		Position = position,
		Font = Theme.Fonts.Heading,
		TextSize = props.TextSize or 12,
		Text = props.Text,
		Color = props.Color,
		AlignX = props.AlignX or Enum.TextXAlignment.Center,
		ZIndex = 3,
		Parent = parent,
	})
	UIKit.New("UIStroke", { Color = Theme.Colors.Overlay, Thickness = 1.5, Parent = label })
	return label
end

-- callbacks: OnStone(stone), OnBag()
function Hotbar.New(parent, callbacks)
	local root = UIKit.New("Frame", {
		Name = "Hotbar",
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Parent = parent,
	})
	UIKit.ListLayout(root, Enum.FillDirection.Horizontal, GAP, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)

	local bar = { Instance = root }
	local visibleSlots = MAX_SLOTS
	local seen -- stone Uids already shown, so only new ones animate

	local function box(name, order)
		local button = UIKit.New("ImageButton", {
			Name = name,
			Size = UDim2.fromOffset(SLOT_SIZE, SLOT_SIZE),
			BackgroundTransparency = 1,
			Image = Assets.Inv("ItemBox") or "",
			ScaleType = Enum.ScaleType.Fit,
			AutoButtonColor = false,
			LayoutOrder = order,
			Parent = root,
		})
		UIKit.Corner(button, UDim.new(0, 12))
		local scale = UIKit.New("UIScale", { Parent = button })
		button.MouseEnter:Connect(function()
			UIKit.Tween(scale, Theme.Tween.Fast, { Scale = 1.08 })
		end)
		button.MouseLeave:Connect(function()
			UIKit.Tween(scale, Theme.Tween.Fast, { Scale = 1 })
		end)
		return button, scale
	end

	local slots = {}
	for index = 1, MAX_SLOTS do
		local button, scale = box("Slot" .. index, index)
		local ring = UIKit.Stroke(button, Theme.Colors.Success, 2)
		ring.Enabled = false
		local icon = StoneIcon.New({
			Size = UDim2.fromScale(0.74, 0.74),
			Position = UDim2.fromScale(0.5, 0.47),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Parent = button,
		})
		-- A small colored gem in the corner marks a special trait.
		local gem = UIKit.New("Frame", {
			Size = UDim2.fromOffset(11, 11),
			Position = UDim2.new(1, -13, 0, 13),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = 45,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 3,
			Parent = button,
		})
		UIKit.Stroke(gem, Theme.Colors.Overlay, 1.5)
		slots[index] = {
			Gem = gem,
			Button = button,
			Scale = scale,
			Ring = ring,
			Icon = icon,
			Key = smallLabel(button, UDim2.fromOffset(8, 5), UDim2.fromOffset(14, 14), {
				Text = UserInputService.KeyboardEnabled and tostring(index) or "",
				Color = Theme.Colors.SubText,
				AlignX = Enum.TextXAlignment.Left,
			}),
			Tag = smallLabel(button, UDim2.new(0, 0, 1, -20), UDim2.new(1, 0, 0, 14), {
				Text = "",
				TextSize = 10,
				Color = Theme.Colors.Success,
			}),
		}
		button.MouseButton1Click:Connect(function()
			if slots[index].Stone then
				callbacks.OnStone(slots[index].Stone)
			end
		end)
	end

	local bag = box("Bag", MAX_SLOTS + 1)
	UIKit.New("ImageLabel", {
		Size = UDim2.fromScale(0.72, 0.72),
		Position = UDim2.fromScale(0.5, 0.46),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = Assets.Image("Inventory") or "",
		ScaleType = Enum.ScaleType.Fit,
		Parent = bag,
	})
	local bagCount = smallLabel(bag, UDim2.new(0, 0, 0, 3), UDim2.new(1, -6, 0, 18), {
		Text = "",
		TextSize = 15,
		Color = Theme.Colors.AccentAlt,
		AlignX = Enum.TextXAlignment.Right,
	})
	bag.MouseButton1Click:Connect(callbacks.OnBag)

	UserInputService.InputBegan:Connect(function(input, handled)
		if handled or not root.Visible then
			return
		end
		local index = table.find(KEYS, input.KeyCode)
		local slot = index and index <= visibleSlots and slots[index]
		if slot and slot.Stone then
			callbacks.OnStone(slot.Stone)
		end
	end)

	-- width: free space for the bar, in pixels.
	function bar:SetWidth(width)
		visibleSlots = math.clamp(math.floor((width + GAP) / (SLOT_SIZE + GAP)) - 1, MIN_SLOTS, MAX_SLOTS)
		root.Size = UDim2.fromOffset((visibleSlots + 1) * (SLOT_SIZE + GAP) - GAP, SLOT_SIZE)
		bar:Refresh()
	end

	function bar:Refresh()
		local snapshot = StateStore.Snapshot
		local inventory = snapshot.Inventory or {}
		local equipped = {}
		for index = 1, 3 do
			local uid = (snapshot.Equipped or {})[index]
			if uid then
				equipped[uid] = true
			end
		end

		for index, slot in ipairs(slots) do
			local stone = inventory[index]
			slot.Button.Visible = index <= visibleSlots
			slot.Stone = stone
			slot.Icon:Set(stone)
			local isEquipped = stone ~= nil and equipped[stone.Uid] == true
			slot.Ring.Enabled = stone ~= nil
			slot.Ring.Color = isEquipped and Theme.Colors.Success or stone and Theme.RarityColor(stone.Rarity) or Theme.Colors.Stroke
			slot.Tag.Text = isEquipped and "IN USE" or ""
			local special = stone and Format.SpecialTrait(stone.Traits)
			slot.Gem.Visible = special ~= nil
			slot.Gem.BackgroundColor3 = special and special.Color or Theme.Colors.Stroke
			if stone and seen and not seen[stone.Uid] then
				slot.Scale.Scale = 1.5
				UIKit.Tween(slot.Scale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
			end
		end
		local extra = #inventory - visibleSlots
		bagCount.Text = extra > 0 and "+" .. extra or ""

		-- Nothing animates until the first real snapshot has been shown.
		if StateStore.Ready then
			seen = {}
			for _, stone in ipairs(inventory) do
				seen[stone.Uid] = true
			end
		end
	end

	return bar
end

return Hotbar
