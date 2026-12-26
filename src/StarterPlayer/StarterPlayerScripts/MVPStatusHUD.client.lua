local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Theme = require(script.Parent.UI:WaitForChild("Theme"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("StoneboundRemotes")
local StateUpdated = remotes:WaitForChild("StateUpdated")
local GetState = remotes:WaitForChild("GetState")

local old = playerGui:FindFirstChild("MVPStatusHUD")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "MVPStatusHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 4
gui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Name = "FactoryStatus"
panel.AnchorPoint = Vector2.new(0.5, 1)
panel.Position = UDim2.new(0.5, 0, 1, -16)
panel.Size = UDim2.fromOffset(560, 78)
panel.BackgroundColor3 = Theme.Colors.Panel
panel.BackgroundTransparency = Theme.PanelTransparencyStrong
panel.BorderSizePixel = 0
panel.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = Theme.CornerSmall
corner.Parent = panel

local stroke = Instance.new("UIStroke")
stroke.Color = Theme.Colors.Stroke
stroke.Thickness = 1.5
stroke.Transparency = 0.2
stroke.Parent = panel

local stats = Instance.new("TextLabel")
stats.Name = "Stats"
stats.Size = UDim2.new(1, -28, 0, 25)
stats.Position = UDim2.fromOffset(14, 7)
stats.BackgroundTransparency = 1
stats.TextColor3 = Theme.Colors.Text
stats.Font = Theme.Fonts.SubHeading
stats.TextSize = Theme.TextSizes.Hud
stats.TextScaled = true
stats.TextXAlignment = Enum.TextXAlignment.Center
stats.TextYAlignment = Enum.TextYAlignment.Center
stats.Parent = panel

local statsConstraint = Instance.new("UITextSizeConstraint")
statsConstraint.MinTextSize = 10
statsConstraint.MaxTextSize = Theme.TextSizes.Hud
statsConstraint.Parent = stats

local objective = Instance.new("TextLabel")
objective.Name = "Objective"
objective.Size = UDim2.new(1, -28, 0, 30)
objective.Position = UDim2.fromOffset(14, 39)
objective.BackgroundTransparency = 1
objective.TextColor3 = Theme.Colors.AccentAlt
objective.Font = Theme.Fonts.SubHeading
objective.TextSize = 9
objective.TextScaled = true
objective.TextWrapped = true
objective.TextXAlignment = Enum.TextXAlignment.Center
objective.TextYAlignment = Enum.TextYAlignment.Center
objective.Parent = panel

local objectiveConstraint = Instance.new("UITextSizeConstraint")
objectiveConstraint.MinTextSize = Theme.TextSizes.Micro
objectiveConstraint.MaxTextSize = 9
objectiveConstraint.Parent = objective

local objectives = {
	[1] = "Tutorial: inspect the animated Extractor",
	[2] = "Tutorial: pull your physical lever",
	[3] = "Tutorial: buy the floating Cobble Stone for 250 Credits",
	[4] = "Tutorial: open INVENTORY, select Cobble Stone, then equip it",
	[5] = "Tutorial: watch the Extractor make its first Gold Material Stone",
	[6] = "Tutorial: collect the stone from the conveyor output",
	[7] = "Tutorial: insert your raw stone into the Refinery",
	[8] = "Tutorial: collect the finished stone from the refinery output",
	[9] = "Tutorial: carry it to the Sell Booth and sell it",
	[10] = "Tutorial complete — upgrade, roll, and build your factory",
}

local function apply(snapshot)
	if not snapshot then return end
	stats.Text = string.format(
		"Raw %d   •   Refining %d   •   Ready %d   •   To Sell %d   •   Platforms %d/6",
		snapshot.CarriedStones or 0,
		snapshot.RefineryQueue or 0,
		snapshot.RefinedReady or 0,
		snapshot.CarriedRefined or 0,
		snapshot.PlatformCount or 1
	)
	objective.Text = objectives[snapshot.TutorialStage or 1] or objectives[10]
	objective.TextColor3 = snapshot.TutorialComplete and Theme.Colors.Success or Theme.Colors.AccentAlt
end

StateUpdated.OnClientEvent:Connect(apply)

task.spawn(function()
	for _ = 1, 5 do
		local ok, response = pcall(function()
			return GetState:InvokeServer()
		end)
		if ok and response and response.Snapshot then
			apply(response.Snapshot)
			return
		end
		task.wait(1)
	end
end)

local function resize()
	local camera = workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
	local mobile = viewport.X < 700
	local width = math.clamp(viewport.X - 32, 320, 560)
	local height = mobile and 88 or 78

	panel.Size = UDim2.fromOffset(width, height)
	panel.Position = UDim2.new(0.5, 0, 1, -height)

	stats.Size = UDim2.new(1, -24, 0, mobile and 25 or 24)
	stats.Position = UDim2.fromOffset(12, mobile and 8 or 7)

	objective.Size = UDim2.new(1, -24, 0, mobile and 34 or 30)
	objective.Position = UDim2.fromOffset(12, mobile and 40 or 39)
end

if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
end
resize()

-- Use the same Gotham and blue/gold visual language for world interaction prompts.
local activePrompts = {}
local lastPromptInputTypes = {}

local function clearPrompt(prompt)
	local state = activePrompts[prompt]
	if not state then return end
	for _, connection in ipairs(state.Connections) do
		connection:Disconnect()
	end
	if state.Gui then state.Gui:Destroy() end
	activePrompts[prompt] = nil
end

local function inputLabel(prompt, inputType)
	if inputType == Enum.ProximityPromptInputType.Touch then
		return "TAP"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return prompt.GamepadKeyCode.Name
	end
	return prompt.KeyboardKeyCode.Name
end

local function sizeConstraint(label, minSize, maxSize)
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = minSize
	constraint.MaxTextSize = maxSize
	constraint.Parent = label
end

local function showPrompt(prompt, inputType)
	if not prompt or not prompt.Parent then return end
	lastPromptInputTypes[prompt] = inputType
	clearPrompt(prompt)
	prompt.Style = Enum.ProximityPromptStyle.Custom

	local promptGui = Instance.new("BillboardGui")
	promptGui.Name = "StoneboundPrompt"
	promptGui.Adornee = prompt.Parent
	promptGui.AlwaysOnTop = true
	promptGui.LightInfluence = 0
	promptGui.MaxDistance = prompt.MaxActivationDistance + 10
	promptGui.Size = UDim2.fromOffset(248, 64)
	local promptOffsetY = prompt.Name == "RollPrompt" and 6.2 or 3.2
	promptGui.StudsOffsetWorldSpace = Vector3.new(0, promptOffsetY, 0)
	promptGui.Parent = playerGui

	local promptPanel = Instance.new("Frame")
	promptPanel.Name = "Panel"
	promptPanel.Size = UDim2.fromScale(1, 1)
	promptPanel.BackgroundColor3 = Theme.Colors.Panel
	promptPanel.BackgroundTransparency = 1
	promptPanel.BorderSizePixel = 0
	promptPanel.Parent = promptGui

	local promptCorner = Instance.new("UICorner")
	promptCorner.CornerRadius = Theme.CornerSmall
	promptCorner.Parent = promptPanel

	local promptStroke = Instance.new("UIStroke")
	promptStroke.Color = Theme.Colors.Stroke
	promptStroke.Thickness = 1.5
	promptStroke.Transparency = 1
	promptStroke.Parent = promptPanel

	local key = Instance.new("TextLabel")
	key.Name = "Key"
	key.Size = UDim2.fromOffset(38, 38)
	key.Position = UDim2.fromOffset(8, 13)
	key.BackgroundColor3 = Theme.Colors.AccentAlt
	key.BackgroundTransparency = 0.05
	key.BorderSizePixel = 0
	key.TextColor3 = Theme.Colors.Overlay
	key.Font = Theme.Fonts.SubHeading
	key.TextSize = Theme.TextSizes.Button
	key.TextScaled = true
	key.TextXAlignment = Enum.TextXAlignment.Center
	key.TextYAlignment = Enum.TextYAlignment.Center
	key.Parent = promptPanel
	local keyCorner = Instance.new("UICorner")
	keyCorner.CornerRadius = Theme.CornerPill
	keyCorner.Parent = key
	sizeConstraint(key, Theme.TextSizes.Micro, Theme.TextSizes.Button)

	local action = Instance.new("TextLabel")
	action.Name = "Action"
	action.Size = UDim2.new(1, -58, 0, 23)
	action.Position = UDim2.fromOffset(54, 9)
	action.BackgroundTransparency = 1
	action.TextColor3 = Theme.Colors.Text
	action.Font = Theme.Fonts.SubHeading
	action.TextSize = Theme.TextSizes.Button
	action.TextScaled = true
	action.TextXAlignment = Enum.TextXAlignment.Left
	action.TextYAlignment = Enum.TextYAlignment.Center
	action.Parent = promptPanel
	sizeConstraint(action, Theme.TextSizes.Micro, Theme.TextSizes.Button)

	local object = Instance.new("TextLabel")
	object.Name = "Object"
	object.Size = UDim2.new(1, -58, 0, 18)
	object.Position = UDim2.fromOffset(54, 33)
	object.BackgroundTransparency = 1
	object.TextColor3 = Theme.Colors.SubText
	object.Font = Theme.Fonts.Body
	object.TextSize = Theme.TextSizes.Small
	object.TextScaled = true
	object.TextTruncate = Enum.TextTruncate.AtEnd
	object.TextXAlignment = Enum.TextXAlignment.Left
	object.TextYAlignment = Enum.TextYAlignment.Center
	object.Parent = promptPanel
	sizeConstraint(object, Theme.TextSizes.Micro, Theme.TextSizes.Small)

	local function update()
		key.Text = inputLabel(prompt, inputType)
		action.Text = prompt.ActionText
		object.Text = prompt.ObjectText
		object.Visible = prompt.ObjectText ~= ""
	end

	local connections = {}
	table.insert(connections, prompt:GetPropertyChangedSignal("ActionText"):Connect(update))
	table.insert(connections, prompt:GetPropertyChangedSignal("ObjectText"):Connect(update))
	table.insert(connections, prompt:GetPropertyChangedSignal("KeyboardKeyCode"):Connect(update))
	table.insert(connections, prompt:GetPropertyChangedSignal("GamepadKeyCode"):Connect(update))
	activePrompts[prompt] = { Gui = promptGui, Connections = connections }
	update()
end

local function stylePrompt(instance)
	if instance:IsA("ProximityPrompt") then
		instance.Style = Enum.ProximityPromptStyle.Custom
	end
end

for _, instance in ipairs(workspace:GetDescendants()) do
	stylePrompt(instance)
end
workspace.DescendantAdded:Connect(stylePrompt)

ProximityPromptService.PromptShown:Connect(showPrompt)
ProximityPromptService.PromptHidden:Connect(clearPrompt)
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name ~= "RollPrompt" then return end
	local inputType = lastPromptInputTypes[prompt] or Enum.ProximityPromptInputType.Keyboard
	task.delay(0.2, function()
		if not prompt.Parent or not prompt.Enabled then return end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local adornee = prompt.Parent
		if not root or not adornee:IsA("BasePart") then return end
		if (root.Position - adornee.Position).Magnitude <= prompt.MaxActivationDistance + 1 then
			showPrompt(prompt, inputType)
		end
	end)
end)
