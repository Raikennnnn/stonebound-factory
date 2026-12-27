-- The two buttons on the luck board in the player's own lot: Upgrade Luck and
-- Upgrade Platform. Click or tap them, or use E up close.
-- The server decides every purchase; this only shows prices and asks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Theme = require(script.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Assets = require(script.Parent:WaitForChild("Assets"))
local Format = require(script.Parent:WaitForChild("Format"))
local StateStore = require(script.Parent:WaitForChild("StateStore"))
local RemoteBridge = require(script.Parent:WaitForChild("RemoteBridge"))
local Notifications = require(script.Parent:WaitForChild("Notifications"))

local UpgradeBoard = {}

local PIXELS_PER_STUD = 60
local MAX_DISTANCE = 45
-- The visible part of the 670 x 447 button images, without their empty edges.
local ART_OFFSET, ART_SIZE = Vector2.new(74, 38), Vector2.new(522, 364)
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

local buttons = {}
local nextPlatform

function UpgradeBoard.FindOwnLot()
	local folder = workspace:WaitForChild("StoneboundLots")
	while true do
		for _, lot in ipairs(folder:GetChildren()) do
			if lot:GetAttribute("OwnerUserId") == Players.LocalPlayer.UserId then
				return lot
			end
		end
		task.wait(0.5)
	end
end

-- The four corner lamps give the board's position, tilt and size.
-- prefix: "board_luck" or "board_index".
function UpgradeBoard.BoardFrame(lot, prefix)
	local lamps = {}
	for index, suffix in ipairs({ "", "2", "3", "4" }) do
		local lamp = lot:WaitForChild(prefix .. "_frame_lamp" .. suffix, 40)
		if not lamp then
			return nil
		end
		lamps[index] = lamp.Position
	end
	local bottomLeft, topLeft, bottomRight, topRight = table.unpack(lamps)
	local right = (bottomRight - bottomLeft).Unit
	local up = (topLeft - bottomLeft).Unit
	local center = (bottomLeft + topLeft + bottomRight + topRight) / 4
	return CFrame.fromMatrix(center, right, up), (bottomRight - bottomLeft).Magnitude, (topLeft - bottomLeft).Magnitude
end

local function makeButton(props)
	local panel = Instance.new("Part")
	panel.Name = props.Name
	panel.Size = Vector3.new(props.Width, props.Height, 0.1)
	panel.CFrame = props.CFrame
	panel.Anchored = true
	panel.CanCollide = false
	panel.CanTouch = false
	panel.CastShadow = false
	panel.Transparency = 1
	panel.Parent = props.Parent

	-- Clicks only reach a SurfaceGui that lives in PlayerGui.
	local gui = Instance.new("SurfaceGui")
	gui.Name = props.Name
	gui.Adornee = panel
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.LightInfluence = 0
	gui.Brightness = 1.4
	gui.MaxDistance = 220
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer.PlayerGui

	local status = UIKit.Label({
		Size = UDim2.fromScale(1, 0.15),
		Font = Theme.Fonts.Heading,
		Color = props.Color,
		AlignX = Enum.TextXAlignment.Center,
		Parent = gui,
	})
	status.TextScaled = true

	local art = UIKit.New("ImageButton", {
		Name = "Button",
		Size = UDim2.fromScale(0.96, 0.84),
		Position = UDim2.fromScale(0.5, 0.57),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Image = Assets.BoardImage(props.Image),
		ImageRectOffset = ART_OFFSET,
		ImageRectSize = ART_SIZE,
		ScaleType = Enum.ScaleType.Fit,
		Parent = gui,
	})
	UIKit.New("UIAspectRatioConstraint", { AspectRatio = ART_SIZE.X / ART_SIZE.Y, Parent = art })
	local scale = UIKit.New("UIScale", { Parent = art })
	-- The artwork leaves an empty box for this text.
	local price = UIKit.Label({
		Size = UDim2.fromScale(0.56, 0.13),
		Position = UDim2.fromScale(0.5, props.PriceY),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Font = Theme.Fonts.Heading,
		AlignX = Enum.TextXAlignment.Center,
		Parent = art,
	})
	price.TextScaled = true

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = props.PromptName
	prompt.HoldDuration = 0.35
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	-- Below the board, so its box never covers the button and takes the click.
	prompt.ClickablePrompt = false
	local promptSpot = Instance.new("Attachment")
	promptSpot.Position = Vector3.new(0, -props.Height / 2 - 1.6, 0.3)
	promptSpot.Parent = panel
	prompt.Parent = promptSpot

	local burst = UIKit.New("ParticleEmitter", {
		Enabled = false,
		Texture = SPARKLE,
		Color = ColorSequence.new(props.Color),
		LightEmission = 1,
		Size = NumberSequence.new(0.9, 0),
		Lifetime = NumberRange.new(0.5, 1.2),
		Speed = NumberRange.new(4, 12),
		SpreadAngle = Vector2.new(60, 60),
		EmissionDirection = Enum.NormalId.Back,
		Drag = 2,
		Parent = panel,
	})

	local button = { Status = status, Price = price, Art = art, Prompt = prompt }
	local busy, lastUse = false, 0
	local function use()
		local character = Players.LocalPlayer.Character
		if busy or os.clock() - lastUse < 0.3 or not character or (character:GetPivot().Position - panel.Position).Magnitude > MAX_DISTANCE then
			return
		end
		busy = true
		lastUse = os.clock()
		Sounds.At(panel.Position, "Tick")
		scale.Scale = 0.92
		UIKit.Tween(scale, Theme.Tween.Pop, { Scale = 1 })
		local response = props.OnUse()
		if response and response.Ok then
			burst:Emit(40)
			Sounds.At(panel.Position, "Chime")
			Sounds.At(panel.Position, "Coins")
			Notifications.Push("Success", response.Message)
		else
			Notifications.Push("Error", (response and response.Message) or "That did not work. Please try again.")
		end
		busy = false
	end
	button.Panel = panel
	button.Use = use
	art.Activated:Connect(use)
	art.MouseEnter:Connect(function()
		UIKit.Tween(scale, Theme.Tween.Fast, { Scale = 1.05 })
	end)
	art.MouseLeave:Connect(function()
		UIKit.Tween(scale, Theme.Tween.Fast, { Scale = 1 })
	end)
	prompt.Triggered:Connect(use)
	return button
end

-- Catches clicks and taps on a button that its SurfaceGui did not receive.
local function useAt(screenPosition)
	local camera = workspace.CurrentCamera
	local ray = camera:ScreenPointToRay(screenPosition.X, screenPosition.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local panels = {}
	for _, button in pairs(buttons) do
		table.insert(panels, button.Panel)
	end
	params.FilterDescendantsInstances = panels
	local hit = workspace:Raycast(ray.Origin, ray.Direction * MAX_DISTANCE * 2, params)
	for _, button in pairs(buttons) do
		if hit and hit.Instance == button.Panel then
			button.Use()
		end
	end
end

local function watchInput()
	UserInputService.InputBegan:Connect(function(input, handled)
		if not handled and input.UserInputType == Enum.UserInputType.MouseButton1 then
			useAt(input.Position)
		end
	end)
	UserInputService.TouchTap:Connect(function(positions, handled)
		if not handled then
			useAt(positions[1])
		end
	end)
	-- The E hint is only for keyboards and gamepads, and only on the button the
	-- player stands closest to; Roblox would otherwise keep picking the same one.
	task.spawn(function()
		while true do
			local touch = UserInputService:GetLastInputType() == Enum.UserInputType.Touch
				or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and not UserInputService.GamepadEnabled)
			local character = Players.LocalPlayer.Character
			local nearest, best = nil, math.huge
			if character and not touch then
				for _, button in pairs(buttons) do
					local distance = (character:GetPivot().Position - button.Panel.Position).Magnitude
					if distance < best then
						nearest, best = button, distance
					end
				end
			end
			for _, button in pairs(buttons) do
				button.Prompt.Enabled = button == nearest
			end
			task.wait(0.15)
		end
	end)
end

function UpgradeBoard.Init()
	task.spawn(function()
		local lot = UpgradeBoard.FindOwnLot()
		local frame, width, height = UpgradeBoard.BoardFrame(lot, "board_luck")
		if not frame then
			warn("The luck board was not found in", lot.Name)
			return
		end
		-- The buttons replace the plain icons painted on the board.
		for _, child in ipairs(lot:GetChildren()) do
			if child:IsA("BasePart") and (string.find(child.Name, "^board_luck_icon") or child.Name == "board_luck_screen_divider") then
				child.Transparency = 1
			end
		end
		local folder = Instance.new("Folder")
		folder.Name = "UpgradeBoard"
		folder.Parent = workspace
		local buttonWidth, buttonHeight = width * 0.43, height * 0.76
		local function place(side)
			return frame * CFrame.new(side * width * 0.222, 0, 0.8)
		end
		buttons.Luck = makeButton({
			Name = "UpgradeLuck", Image = "Luck", PromptName = "Upgrade Luck", Color = Theme.Colors.Success, PriceY = 0.768,
			CFrame = place(-1), Width = buttonWidth, Height = buttonHeight, Parent = folder,
			OnUse = RemoteBridge.RequestUpgradeLuck,
		})
		buttons.Platform = makeButton({
			Name = "UpgradePlatform", Image = "Platform", PromptName = "Roll Platform", Color = Theme.Colors.Accent, PriceY = 0.782,
			CFrame = place(1), Width = buttonWidth, Height = buttonHeight, Parent = folder,
			OnUse = function()
				if not nextPlatform then
					return { Ok = false, Message = "Every roll platform is already active." }
				end
				return RemoteBridge.RequestUnlockPlatform(nextPlatform.Id)
			end,
		})
		watchInput()
		UpgradeBoard.Refresh()
	end)
end

local function show(button, status, cost, locked)
	local affordable = cost ~= nil and not locked and (StateStore.Snapshot.Credits or 0) >= cost
	button.Status.Text = status
	button.Price.Text = locked and "LOCKED" or cost and Format.Price(cost) .. " Cr" or "MAX"
	button.Price.TextColor3 = (affordable or not cost) and Color3.new(1, 1, 1) or Color3.fromRGB(255, 130, 130)
	button.Art.ImageColor3 = (affordable or not cost) and Color3.new(1, 1, 1) or Color3.fromRGB(165, 165, 175)
	button.Prompt.ActionText = locked and "Buy your Cobble Stone first" or cost and Format.Price(cost) .. " Credits" or "Maxed"
end

function UpgradeBoard.Refresh()
	if not buttons.Platform then
		return
	end
	local snapshot = StateStore.Snapshot
	local locked = snapshot.StarterStonePurchased ~= true

	local level = snapshot.LuckLevel or 0
	local cost = Config.GetLuckUpgradeCost(level)
	local luck = snapshot.BaseLuck or Config.StartingLuck
	show(buttons.Luck, cost and string.format("LUCK %d%% → %d%%", luck, luck + Config.LuckUpgrade.LuckPerLevel) or string.format("LUCK %d%%", luck), cost, locked)

	nextPlatform = nil
	for _, platform in ipairs(StateStore.Platforms) do
		if platform.IsNext then
			nextPlatform = platform
		end
	end
	show(buttons.Platform, string.format("PLATFORMS %d / %d", snapshot.PlatformCount or 1, Config.MaxRollPlatforms), nextPlatform and nextPlatform.UnlockCost, locked)
end

return UpgradeBoard
