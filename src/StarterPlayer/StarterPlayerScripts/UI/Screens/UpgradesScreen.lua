-- Upgrades window, opened by the top-left MENU button.
-- One card each for the factory level, Luck, and the roll-platform count.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))
local Format = require(script.Parent.Parent:WaitForChild("Format"))
local Window = require(script.Parent.Parent:WaitForChild("Window"))
local StateStore = require(script.Parent.Parent:WaitForChild("StateStore"))
local RemoteBridge = require(script.Parent.Parent:WaitForChild("RemoteBridge"))
local Modals = require(script.Parent.Parent:WaitForChild("Modals"))
local Notifications = require(script.Parent.Parent:WaitForChild("Notifications"))

local UpgradesScreen = {}

local WINDOW_SIZE = Vector2.new(640, 560)
local CARD_HEIGHT = 136
local BUTTON_WIDTH = 168
local MAX_PLATFORMS = 6

local function upgradeCard(parent, title, accent, layoutOrder)
	local card = UIKit.Panel({
		Size = UDim2.new(1, 0, 0, CARD_HEIGHT),
		Color = Theme.Colors.PanelAlt,
		Transparency = 0.25,
		StrokeColor = accent,
		LayoutOrder = layoutOrder,
		Parent = parent,
	})
	UIKit.Padding(card, 16)
	UIKit.Label({
		Size = UDim2.new(1, -(BUTTON_WIDTH + 16), 0, 24),
		Text = title,
		Font = Theme.Fonts.Heading,
		TextSize = 18,
		Color = accent,
		Parent = card,
	})
	local value = UIKit.Label({
		Size = UDim2.new(1, -(BUTTON_WIDTH + 16), 0, 22),
		Position = UDim2.fromOffset(0, 28),
		Font = Theme.Fonts.SubHeading,
		TextSize = 16,
		Parent = card,
	})
	local detail = UIKit.Label({
		Size = UDim2.new(1, -(BUTTON_WIDTH + 16), 0, 36),
		Position = UDim2.fromOffset(0, 54),
		Color = Theme.Colors.SubText,
		TextSize = 14,
		Wrapped = true,
		AlignY = Enum.TextYAlignment.Top,
		Parent = card,
	})
	local button = UIKit.Button({
		Size = UDim2.fromOffset(BUTTON_WIDTH, 56),
		Position = UDim2.fromScale(1, 0.5),
		AnchorPoint = Vector2.new(1, 0.5),
		Color = Theme.Colors.Success,
		TextColor = Theme.Colors.Overlay,
		TextSize = 15,
		Parent = card,
	})
	return card, value, detail, button
end

local function setButton(button, text, enabled)
	button.Text = text
	button.TextColor3 = enabled and Theme.Colors.Overlay or Theme.Colors.Text
	UIKit.SetEnabled(button, enabled)
end

local function notify(response, fallback)
	if response and response.Ok then
		Notifications.Push("Success", response.Message or "Done.")
	else
		Notifications.Push("Error", (response and response.Message) or fallback)
	end
end

function UpgradesScreen.New(parent, options)
	local root, _, body = Window.New({
		Name = "UpgradesScreen",
		Title = "UPGRADES",
		MaxSize = WINDOW_SIZE,
		OnClose = options and options.OnClose,
		Parent = parent,
	})
	UIKit.ListLayout(body, Enum.FillDirection.Vertical, 12)

	local _, factoryValue, factoryDetail, factoryButton = upgradeCard(body, "Factory Level", Theme.Colors.Accent, 1)
	local _, luckValue, luckDetail, luckButton = upgradeCard(body, "Luck", Theme.Colors.Success, 2)
	local platformCard, platformValue, platformDetail, platformButton = upgradeCard(body, "Roll Platforms", Theme.Colors.AccentAlt, 3)

	-- One pip per platform, filled as they are added.
	local pipRow = UIKit.New("Frame", {
		Size = UDim2.new(1, -(BUTTON_WIDTH + 16), 0, 8),
		Position = UDim2.new(0, 0, 1, -8),
		BackgroundTransparency = 1,
		Parent = platformCard,
	})
	UIKit.ListLayout(pipRow, Enum.FillDirection.Horizontal, 6)
	local pips = {}
	for index = 1, MAX_PLATFORMS do
		local pip = UIKit.New("Frame", {
			Size = UDim2.new(1 / MAX_PLATFORMS, -5, 1, 0),
			BorderSizePixel = 0,
			LayoutOrder = index,
			Parent = pipRow,
		})
		UIKit.Corner(pip, Theme.CornerPill)
		pips[index] = pip
	end

	local nextPlatform

	factoryButton.MouseButton1Click:Connect(function()
		if UIKit.IsEnabled(factoryButton) then
			notify(RemoteBridge.RequestUpgrade(), "Upgrade failed.")
		end
	end)

	luckButton.MouseButton1Click:Connect(function()
		if UIKit.IsEnabled(luckButton) then
			notify(RemoteBridge.RequestUpgradeLuck(), "Upgrade failed.")
		end
	end)

	platformButton.MouseButton1Click:Connect(function()
		local platform = nextPlatform
		if not platform or not UIKit.IsEnabled(platformButton) then
			return
		end
		Modals.OpenConfirmation({
			Title = "Add Roll Platform " .. platform.PlatformNumber .. "?",
			Message = string.format("This costs %s Credits. Every lever pull will reveal %d stones.", Format.Price(platform.UnlockCost), platform.PlatformNumber),
			ConfirmText = "ADD",
			OnConfirm = function()
				notify(RemoteBridge.RequestUnlockPlatform(platform.Id), "Could not add the platform.")
			end,
		})
	end)

	local screen = { Instance = root }

	function screen:Refresh()
		local snapshot = StateStore.Snapshot
		local credits = snapshot.Credits or 0
		local cost = StateStore.UpgradeCost
		local level = snapshot.FactoryLevel or 1
		local hasStarter = snapshot.StarterStonePurchased == true

		factoryValue.Text = string.format("Level %d → %d", level, level + 1)
		factoryDetail.Text = hasStarter
			and "+25% base machine speed and sale value per level."
			or "Pull the lever and buy your Cobble Stone first."
		setButton(
			factoryButton,
			hasStarter and string.format("UPGRADE\n%s Credits", Format.Price(cost)) or "LOCKED",
			hasStarter and credits >= cost
		)

		local luck = snapshot.BaseLuck or Config.StartingLuck
		local luckCost = Config.GetLuckUpgradeCost(snapshot.LuckLevel or 0)
		luckValue.Text = luckCost and string.format("%d%% → %d%%", luck, luck + Config.LuckUpgrade.LuckPerLevel) or string.format("%d%%", luck)
		luckDetail.Text = "Rare stones, mutations and traits appear more often."
		setButton(
			luckButton,
			not hasStarter and "LOCKED" or luckCost and string.format("UPGRADE\n%s Credits", Format.Price(luckCost)) or "MAXED",
			hasStarter and luckCost ~= nil and credits >= luckCost
		)

		local count = snapshot.PlatformCount or 1
		nextPlatform = nil
		for _, platform in ipairs(StateStore.Platforms or {}) do
			if platform.IsNext then
				nextPlatform = platform
			end
		end
		platformValue.Text = string.format("%d / %d", count, MAX_PLATFORMS)
		for index, pip in ipairs(pips) do
			pip.BackgroundColor3 = index <= count and Theme.Colors.AccentAlt or Theme.Colors.Disabled
		end
		if nextPlatform then
			platformDetail.Text = "Each platform reveals one more stone per lever pull."
			setButton(
				platformButton,
				string.format("ADD PLATFORM\n%s Credits", Format.Price(nextPlatform.UnlockCost)),
				credits >= nextPlatform.UnlockCost
			)
		else
			platformDetail.Text = count >= MAX_PLATFORMS and "Every platform is active." or ""
			setButton(platformButton, count >= MAX_PLATFORMS and "MAXED" or "...", false)
		end
	end

	screen:Refresh()
	return screen
end

return UpgradesScreen
