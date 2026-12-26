local Theme = require(script.Parent.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))
local StateStore = require(script.Parent.Parent:WaitForChild("StateStore"))
local RemoteBridge = require(script.Parent.Parent:WaitForChild("RemoteBridge"))
local Modals = require(script.Parent.Parent:WaitForChild("Modals"))
local Notifications = require(script.Parent.Parent:WaitForChild("Notifications"))

local UpgradesScreen = {}

function UpgradesScreen.New(parent)
	local root = UIKit.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	root.Parent = parent

	local layout = UIKit.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	layout.Parent = root
	UIKit.ListLayout(layout, Enum.FillDirection.Vertical, 12)

	local factorySection = UIKit.Panel({
		Size = UDim2.new(1, 0, 0, 110),
		Color = Theme.Colors.Panel,
		StrokeColor = Theme.Colors.Accent,
		LayoutOrder = 1,
		Parent = layout,
	})
	UIKit.Padding(factorySection, 16)
	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 22),
		Text = "FACTORY UPGRADE",
		Font = Theme.Fonts.Heading,
		TextSize = 11,
		Color = Theme.Colors.AccentAlt,
		Parent = factorySection,
	})
	local factoryDetail = UIKit.Label({
		Size = UDim2.new(1, -160, 0, 20),
		Position = UDim2.fromOffset(0, 28),
		Text = "",
		Color = Theme.Colors.SubText,
		TextSize = 9,
		Parent = factorySection,
	})
	local factoryButton = UIKit.Button({
		Size = UDim2.fromOffset(160, 40),
		Position = UDim2.new(1, -160, 0, 24),
		Color = Theme.Colors.Accent,
		TextColor = Theme.Colors.Overlay,
		Text = "UPGRADE",
		Parent = factorySection,
	})
	factoryButton.MouseButton1Click:Connect(function()
		local response = RemoteBridge.RequestUpgrade()
		if response and response.Ok then
			Notifications.Push("Success", response.Message or "Factory upgraded.")
		else
			Notifications.Push("Error", (response and response.Message) or "Upgrade failed.")
		end
	end)

	local platformsSection = UIKit.Panel({
		Size = UDim2.new(1, 0, 1, -122),
		Color = Theme.Colors.Panel,
		LayoutOrder = 2,
		Parent = layout,
	})
	UIKit.Padding(platformsSection, 16)
	UIKit.Label({
		Size = UDim2.new(1, 0, 0, 22),
		Text = "PLATFORMS",
		Font = Theme.Fonts.Heading,
		TextSize = 11,
		Color = Theme.Colors.AccentAlt,
		Parent = platformsSection,
	})
	local platformScroller = UIKit.New("ScrollingFrame", {
		Size = UDim2.new(1, 0, 1, -32),
		Position = UDim2.fromOffset(0, 32),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.fromOffset(0, 0),
	})
	platformScroller.Parent = platformsSection
	UIKit.ListLayout(platformScroller, Enum.FillDirection.Vertical, 8)

	local screen = { Instance = root }

	function screen:Refresh()
		local snapshot = StateStore.Snapshot
		local cost = StateStore.UpgradeCost
		local level = snapshot.FactoryLevel or 1
		local hasStarter = snapshot.StarterStonePurchased == true
		factoryDetail.Text = hasStarter
			and string.format("Level %d → %d  •  Cost: %d Credits", level, level + 1, cost)
			or "Pull the lever and buy your Cobble Stone first"
		UIKit.SetEnabled(factoryButton, hasStarter and (snapshot.Credits or 0) >= cost)

		for _, child in ipairs(platformScroller:GetChildren()) do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		for index, platform in ipairs(StateStore.Platforms or {}) do
			local row = UIKit.Panel({
				Size = UDim2.new(1, 0, 0, 64),
				Color = Theme.Colors.PanelAlt,
				StrokeColor = platform.Unlocked and Theme.Colors.Success or Theme.Colors.Stroke,
				Corner = Theme.CornerSmall,
				LayoutOrder = index,
				Parent = platformScroller,
			})
			UIKit.Padding(row, 12)
			UIKit.Label({
				Size = UDim2.new(0.6, 0, 0, 20),
				Text = platform.Name,
				Font = Theme.Fonts.SubHeading,
				TextSize = 11,
				Parent = row,
			})
			UIKit.Label({
				Size = UDim2.new(0.6, 0, 0, 18),
				Position = UDim2.fromOffset(0, 22),
				Text = platform.Description,
				Color = Theme.Colors.SubText,
				TextSize = 9,
				Parent = row,
			})

			if platform.Unlocked then
				UIKit.Label({
					Size = UDim2.new(0, 120, 1, 0),
					Position = UDim2.new(1, -120, 0, 0),
					Text = "UNLOCKED",
					Color = Theme.Colors.Success,
					Font = Theme.Fonts.SubHeading,
					TextSize = 9,
					AlignX = Enum.TextXAlignment.Right,
					Parent = row,
				})
			else
				local meetsLevel = level >= platform.RequiredLevel
				local unlockButton = UIKit.Button({
					Size = UDim2.new(0, 150, 1, -8),
					Position = UDim2.new(1, -150, 0, 4),
					Color = Theme.Colors.Accent,
					TextColor = Theme.Colors.Overlay,
					Text = string.format("%d Cr  •  Lv %d", platform.UnlockCost, platform.RequiredLevel),
					TextSize = 9,
					Parent = row,
				})
				UIKit.SetEnabled(unlockButton, meetsLevel and (snapshot.Credits or 0) >= platform.UnlockCost)
				unlockButton.MouseButton1Click:Connect(function()
					Modals.OpenConfirmation({
						Title = "Unlock " .. platform.Name .. "?",
						Message = string.format("This will spend %d Credits. Requires Factory Level %d. This platform is upgrade-preview content and does not change rolls yet.", platform.UnlockCost, platform.RequiredLevel),
						ConfirmText = "UNLOCK",
						OnConfirm = function()
							local response = RemoteBridge.RequestUnlockPlatform(platform.Id)
							if response and response.Ok then
								Notifications.Push("Success", response.Message or "Platform unlocked.")
							else
								Notifications.Push("Error", (response and response.Message) or "Could not unlock platform.")
							end
						end,
					})
				end)
			end
		end
	end

	screen:Refresh()
	return screen
end

return UpgradesScreen
