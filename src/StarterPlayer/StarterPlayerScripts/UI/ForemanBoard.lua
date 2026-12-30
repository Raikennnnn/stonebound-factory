-- The foreman's chalkboard beside the way out at the back: the purchase that helps
-- most right now, how close the player is, and a click, tap or E to buy it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Theme = require(script.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Format = require(script.Parent:WaitForChild("Format"))
local StateStore = require(script.Parent:WaitForChild("StateStore"))
local NextGoal = require(script.Parent:WaitForChild("NextGoal"))
local Notifications = require(script.Parent:WaitForChild("Notifications"))
local UpgradeBoard = require(script.Parent:WaitForChild("UpgradeBoard"))

local ForemanBoard = {}

local PIXELS_PER_STUD = 46
local MAX_DISTANCE = 22
local CHALK = Color3.fromRGB(240, 240, 228)
local CHALK_DIM = Color3.fromRGB(176, 190, 184)
local CHALK_YELLOW = Color3.fromRGB(255, 224, 120)
local SLATE = Color3.fromRGB(30, 48, 44)

local view

local function chalk(parent, props)
	local label = UIKit.Label({
		Size = props.Size,
		Position = props.Position,
		Text = props.Text,
		Color = props.Color or CHALK,
		AlignX = props.AlignX or Enum.TextXAlignment.Center,
		Parent = parent,
	})
	label.Font = Enum.Font.PatrickHand
	label.TextScaled = true
	return label
end

local function build(lot)
	local frame, width, height = UpgradeBoard.BoardFrame(lot, "board_index")
	if not frame then
		warn("The foreman's board was not found in", lot.Name)
		return
	end
	-- The chalk replaces the plain icons painted on the board.
	for _, child in ipairs(lot:GetChildren()) do
		if child:IsA("BasePart") and (string.find(child.Name, "^board_index_icon") or child.Name == "board_index_screen_divider") then
			child.Transparency = 1
		end
	end

	local panel = Instance.new("Part")
	panel.Name = "ForemanBoard"
	panel.Size = Vector3.new(width * 0.9, height * 0.8, 0.12)
	panel.CFrame = frame * CFrame.new(0, 0, 0.72)
	panel.Color = SLATE
	panel.Material = Enum.Material.Slate
	panel.Anchored = true
	panel.CanCollide, panel.CanTouch = false, false
	panel.CastShadow = false
	panel.Parent = workspace

	-- Clicks only reach a SurfaceGui that lives in PlayerGui.
	local gui = Instance.new("SurfaceGui")
	gui.Name = "ForemanBoard"
	gui.Adornee = panel
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.LightInfluence = 0.15
	gui.MaxDistance = 200
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer.PlayerGui

	chalk(gui, { Size = UDim2.fromScale(0.9, 0.12), Position = UDim2.fromScale(0.05, 0.03), Text = "NEXT JOB", Color = CHALK_DIM })
	local title = chalk(gui, { Size = UDim2.fromScale(0.92, 0.2), Position = UDim2.fromScale(0.04, 0.15), Color = CHALK_YELLOW })
	local detail = chalk(gui, { Size = UDim2.fromScale(0.9, 0.14), Position = UDim2.fromScale(0.05, 0.36) })
	local bar = UIKit.New("Frame", {
		Size = UDim2.fromScale(0.84, 0.11),
		Position = UDim2.fromScale(0.08, 0.54),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	UIKit.New("UIStroke", { Color = CHALK, Thickness = 3, Parent = bar })
	local fill = UIKit.New("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = CHALK_YELLOW,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Parent = bar,
	})
	local button = UIKit.New("TextButton", {
		Size = UDim2.fromScale(0.84, 0.23),
		Position = UDim2.fromScale(0.5, 0.835),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.Colors.Success,
		AutoButtonColor = true,
		Font = Enum.Font.PatrickHand,
		TextScaled = true,
		TextColor3 = CHALK,
		Parent = gui,
	})
	UIKit.Corner(button, UDim.new(0.18, 0))
	UIKit.New("UIPadding", { PaddingTop = UDim.new(0.1, 0), PaddingBottom = UDim.new(0.1, 0), Parent = button })
	local scale = UIKit.New("UIScale", { Parent = button })

	local spot = Instance.new("Attachment")
	spot.Position = Vector3.new(0, -height * 0.4 - 1.6, 0.3)
	spot.Parent = panel
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Foreman's board"
	prompt.HoldDuration = 0.35
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.ClickablePrompt = false
	prompt.Parent = spot

	view = { Panel = panel, Title = title, Detail = detail, Bar = bar, Fill = fill, Button = button, Prompt = prompt }

	local busy, lastUse = false, 0
	local function use()
		local goal = view.Goal
		local character = Players.LocalPlayer.Character
		if busy or os.clock() - lastUse < 0.3 or not goal or not goal.Use or not character
			or (character:GetPivot().Position - panel.Position).Magnitude > MAX_DISTANCE then
			return
		end
		busy, lastUse = true, os.clock()
		Sounds.At(panel.Position, "Tick")
		scale.Scale = 0.92
		UIKit.Tween(scale, Theme.Tween.Pop, { Scale = 1 })
		local response = goal.Use()
		if response and response.Ok then
			Sounds.At(panel.Position, "Chime")
			Notifications.Push("Success", response.Message)
		else
			Notifications.Push("Error", (response and response.Message) or "That did not work. Please try again.")
		end
		busy = false
	end
	button.Activated:Connect(use)
	prompt.Triggered:Connect(use)

	-- Touch screens tap the board; the E hint would only be in the way.
	local function updateHint()
		prompt.Enabled = UserInputService:GetLastInputType() ~= Enum.UserInputType.Touch
	end
	UserInputService.LastInputTypeChanged:Connect(updateHint)
	updateHint()
	ForemanBoard.Refresh()
end

function ForemanBoard.Init()
	task.spawn(function()
		build(UpgradeBoard.FindOwnLot())
	end)
end

local function timeText(minutes)
	if minutes < 1 then
		return "almost there"
	elseif minutes < 90 then
		return string.format("about %d min", math.ceil(minutes))
	end
	return string.format("about %.1f h", minutes / 60)
end

function ForemanBoard.Refresh()
	if not view or not StateStore.Ready then
		return
	end
	local goal = NextGoal.Get()
	view.Goal = goal
	view.Title.Text = goal.Title
	view.Detail.Text = goal.Detail
	view.Bar.Visible = goal.Cost ~= nil
	view.Button.Visible = goal.Cost ~= nil
	view.Prompt.ActionText = goal.Cost and Format.Price(goal.Cost) .. " Credits" or goal.Title
	if goal.Cost then
		local share = math.clamp((StateStore.Snapshot.Credits or 0) / goal.Cost, 0, 1)
		TweenService:Create(view.Fill, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(share, 1) }):Play()
		local ready = share >= 1
		view.Button.Text = ready and "BUY  " .. Format.Price(goal.Cost) .. " Cr" or Format.Price(goal.Cost) .. " Cr, " .. timeText(goal.Minutes)
		view.Button.BackgroundColor3 = ready and Color3.fromRGB(58, 150, 88) or SLATE
		view.Button.BackgroundTransparency = ready and 0 or 1
	end
end

return ForemanBoard
