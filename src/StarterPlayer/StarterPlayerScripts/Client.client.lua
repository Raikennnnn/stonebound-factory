-- Stonebound Factory -- client GUI entry point.
-- Layout follows the art mockup: top-left action cluster, top-center
-- resource pills, top-right logo, right-side circular navigation,
-- bottom-left currency pill, bottom-center stone hotbar, bottom-right
-- notifications.
-- Rolling stays lever-only: no client roll button, no roll remote.

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local TextChatService = game:GetService("TextChatService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local UI = script.Parent:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local UIKit = require(UI:WaitForChild("UIKit"))
local Assets = require(UI:WaitForChild("Assets"))
local Components = require(UI:WaitForChild("Components"))
local MoneyCounter = require(UI:WaitForChild("MoneyCounter"))
local StateStore = require(UI:WaitForChild("StateStore"))
local RollSettings = require(UI:WaitForChild("RollSettings"))
local RemoteBridge = require(UI:WaitForChild("RemoteBridge"))
local Notifications = require(UI:WaitForChild("Notifications"))
local Modals = require(UI:WaitForChild("Modals"))
local InventoryModal = require(UI:WaitForChild("InventoryModal"))
local TopBar = require(UI:WaitForChild("TopBar"))
local Navigation = require(UI:WaitForChild("Navigation"))
local Format = require(UI:WaitForChild("Format"))
local Hotbar = require(UI:WaitForChild("Hotbar"))
local RollReveal = require(UI:WaitForChild("RollReveal"))
local UpgradeBoard = require(UI:WaitForChild("UpgradeBoard"))
local ForemanBoard = require(UI:WaitForChild("ForemanBoard"))

local Screens = UI:WaitForChild("Screens")
local MachineScreen = require(Screens:WaitForChild("MachineScreen"))
local SCREEN_MODULES = {
	Factory = require(Screens:WaitForChild("FactoryScreen")),
	Index = require(Screens:WaitForChild("StoneIndexScreen")),
	Upgrades = require(Screens:WaitForChild("UpgradesScreen")),
	Extractor = MachineScreen.For("Extractor"),
	Refinery = MachineScreen.For("Refinery"),
	Settings = require(Screens:WaitForChild("SettingsScreen")),
	Quests = require(Screens:WaitForChild("QuestsScreen")),
}

local stale = playerGui:FindFirstChild("StoneboundUI")
if stale then stale:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "StoneboundUI"
gui.DisplayOrder = 5
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local background = UIKit.New("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
})
background.Parent = gui

local uiScale = Instance.new("UIScale")
uiScale.Parent = background

local topHolder = UIKit.New("Frame", { Name = "TopBar", Size = UDim2.new(1, 0, 0, 90), BackgroundTransparency = 1, ZIndex = 3 })
topHolder.Parent = background

local navHolder = UIKit.New("Frame", { Name = "Navigation", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 })
navHolder.Parent = background

local modalLayer = UIKit.New("Frame", { Name = "ModalLayer", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 10 })
modalLayer.Parent = background

local notificationLayer = UIKit.New("Frame", {
	Name = "NotificationLayer",
	Size = UDim2.fromOffset(330, 300),
	BackgroundTransparency = 1,
	ZIndex = 20,
})
notificationLayer.Parent = background

-- Bottom-left primary currency pill.
local currencyHolder = UIKit.New("Frame", { Name = "CurrencyBar", Size = UDim2.fromOffset(300, 62), BackgroundTransparency = 1, ZIndex = 4 })
currencyHolder.Parent = background
local _, currencyLabel = Components.CurrencyBar({
	Width = 300,
	Height = 62,
	Parent = currencyHolder,
})
MoneyCounter.Init(currencyLabel, gui)

-- Dedicated luck indicator, aligned directly above the money counter.
local luckHolder = UIKit.New("Frame", {
	Name = "LuckIndicator",
	Size = UDim2.fromOffset(300, 62),
	BackgroundTransparency = 1,
	ClipsDescendants = true,
	ZIndex = 4,
})
luckHolder.Parent = background

local luckArt = UIKit.New("ImageLabel", {
	Name = "Art",
	Size = UDim2.fromScale(1, 1),
	Position = UDim2.fromOffset(0, 0),
	BackgroundTransparency = 1,
	Image = Assets.Image("LuckIndicator"),
	ScaleType = Enum.ScaleType.Fit,
	ZIndex = 4,
})
luckArt.Parent = luckHolder

local luckValueLabel = UIKit.New("TextLabel", {
	Name = "Value",
	Size = UDim2.fromOffset(72, 30),
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.fromOffset(228, 35),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Text = "1.00%",
	-- Match the currency number instead of using a separate outlined style.
	TextColor3 = Color3.fromRGB(85, 240, 145),
	Font = Theme.Fonts.Heading,
	TextSize = 12,
	TextScaled = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Center,
	ZIndex = 5,
})
luckValueLabel.Parent = luckHolder
UIKit.New("UIStroke", { Color = Theme.Colors.Overlay, Thickness = 2, Parent = luckValueLabel })

local loadingScreen = UIKit.New("Frame", {
	Name = "LoadingScreen",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Theme.Colors.Overlay,
	BorderSizePixel = 0,
	ZIndex = 30,
})
loadingScreen.Parent = background
UIKit.Label({
	Size = UDim2.fromScale(1, 1),
	Text = "STONEBOUND FACTORY\nConnecting to your factory...",
	Font = Theme.Fonts.Heading,
	TextSize = 26,
	Color = Theme.Colors.AccentAlt,
	AlignX = Enum.TextXAlignment.Center,
	Wrapped = true,
	ZIndex = 30,
	Parent = loadingScreen,
})

Notifications.Init(notificationLayer)
Modals.Init(modalLayer)
InventoryModal.Init(modalLayer)
RemoteBridge.Init()
UpgradeBoard.Init()
ForemanBoard.Init()

RemoteBridge.OnError:Connect(function(message)
	Notifications.Push("Error", message)
end)

local screenInstances = {}
local currentScreenId
local nav
local hotbar
local applyLayout

local function setIndexOverlayActive(active)
	currencyHolder.Visible = not active
	luckHolder.Visible = not active
	hotbar.Instance.Visible = not active
end

local function hideScreens()
	currentScreenId = nil
	for _, screen in pairs(screenInstances) do
		screen.Instance.Visible = false
	end
	if nav then nav:SetSelected(nil) end
	setIndexOverlayActive(false)
	if applyLayout then applyLayout() end
end

local function showScreen(id)
	if currentScreenId == id then return end
	currentScreenId = id
	setIndexOverlayActive(id == "Index")
	for screenId, screen in pairs(screenInstances) do
		screen.Instance.Visible = (screenId == id)
	end
	if nav then nav:SetSelected(id) end
	local active = screenInstances[id]
	if active then active:Refresh() end
	if applyLayout then applyLayout() end
end

-- Only one panel is open at a time; pressing its own button closes it.
local function closePanels()
	InventoryModal.Close()
	hideScreens()
end

local function toggleInventory()
	if InventoryModal.IsOpen() then
		InventoryModal.Close()
	else
		hideScreens()
		InventoryModal.Open()
	end
end

hotbar = Hotbar.New(background, {
	OnStone = function(stone)
		if not Modals.IsOpen() then
			InventoryModal.OpenDetails(stone)
		end
	end,
	OnBag = toggleInventory,
})

RollReveal.Init(background, function(visible)
	for _, holder in ipairs({ topHolder, navHolder, currencyHolder, luckHolder, hotbar.Instance, notificationLayer }) do
		holder.Visible = visible
	end
end)

local function toggleScreen(id)
	InventoryModal.Close()
	if currentScreenId == id then
		hideScreens()
	else
		showScreen(id)
	end
end

nav = Navigation.New(navHolder, function(id)
	toggleScreen(id)
end)

local topBar = TopBar.New(topHolder, {
	OnMenu = function()
		toggleScreen("Upgrades")
	end,
	OnInventory = toggleInventory,
	OnQuests = function()
		toggleScreen("Quests")
	end,
	OnSettings = function()
		toggleScreen("Settings")
	end,
})

for id, module in pairs(SCREEN_MODULES) do
	local screen = module.New(modalLayer, { OnClose = hideScreens })
	screen.Instance.Visible = false
	screenInstances[id] = screen
end

applyLayout = function()
	local camera = workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
	local isMobile = viewport.X < Theme.MobileBreakpoint
	local indexMobileOverlay = isMobile and currentScreenId == "Index"
	local inset = GuiService:GetGuiInset()
	local safeBottom = math.max(inset.Y * 0.5, 14)

	uiScale.Scale = isMobile and math.clamp(viewport.X / 520, 0.75, 1) or 1

	topBar:SetCompact(isMobile)
	nav:SetLayout(isMobile)
	topHolder.Visible = not indexMobileOverlay
	navHolder.Visible = not indexMobileOverlay

	local topHeight = isMobile and 74 or 68
	topHolder.Size = UDim2.new(1, 0, 0, topHeight)

	if isMobile then
		-- The bottom belongs to the navigation row and hotbar on phones.
		luckHolder.Position = UDim2.fromOffset(-70, topHeight + 4)
		currencyHolder.Position = UDim2.fromOffset(-70, topHeight + 62)
		notificationLayer.Position = UDim2.new(0.5, -165, 0, topHeight + 130)
		hotbar.Instance.Position = UDim2.new(0.5, 0, 1, -112)
		hotbar:SetWidth(viewport.X / uiScale.Scale - 24)
	else
		currencyHolder.Position = UDim2.new(0, -70, 1, -(56 + safeBottom))
		luckHolder.Position = UDim2.new(0, -70, 1, -(118 + safeBottom))
		notificationLayer.Position = UDim2.new(1, -346, 1, -(300 + safeBottom))
		hotbar.Instance.Position = UDim2.new(0.5, 0, 1, -safeBottom)
		-- Leave room for the notifications, mirrored on the other side.
		hotbar:SetWidth(viewport.X - 2 * 354)
	end
	RollReveal.SetTop(isMobile and topHeight + 130 or topHeight + 8)

	if indexMobileOverlay then
		notificationLayer.Position = UDim2.new(0.5, -165, 0, 8)
	end
end

if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyLayout)
end
applyLayout()

-- The server sends this when the player uses a machine's Inspect prompt.
RemoteBridge.InspectMachine.OnClientEvent:Connect(function(machine, pad)
	local screen = screenInstances[machine]
	if not screen then return end
	InventoryModal.Close()
	screen:SetTarget(pad)
	showScreen(machine)
end)

-- Answers to admin commands. The long list goes into the chat.
RemoteBridge.AdminMessage.OnClientEvent:Connect(function(response)
	local channels = TextChatService:FindFirstChild("TextChannels")
	local general = channels and channels:FindFirstChild("RBXGeneral")
	if response.List and general then
		general:DisplaySystemMessage(response.Message)
		Notifications.Push("Info", "The list of commands is in the chat.")
	else
		Notifications.Push(response.Ok and "Success" or "Error", response.Message)
	end
end)

-- The server sends the results once the stones have landed on the platforms.
RemoteBridge.RollResult.OnClientEvent:Connect(function(results)
	closePanels()
	RollReveal.Play(results)
end)

-- small: only numbers changed, so the ores need no new look.
local function refreshAll(small)
	topBar:Refresh()
	if StateStore.Ready then
		MoneyCounter.Set(StateStore.Snapshot.Credits or 0)
	end
	luckValueLabel.Text = string.format("%.2f%%", StateStore.Snapshot.Luck or 1)
	UpgradeBoard.Refresh()
	ForemanBoard.Refresh()
	topBar:SetQuestsReady(SCREEN_MODULES.Quests.CountReady())
	if not small then
		InventoryModal.Refresh()
		hotbar:Refresh()
	end
	local active = screenInstances[currentScreenId]
	if active and not (small and currentScreenId == "Index") then
		active:Refresh()
	end
end

-- Several changes in one frame are shown once.
local pending, pendingFull = false, false
StateStore.Changed:Connect(function(kind)
	if kind == "Snapshot" or kind == "Platforms" or kind == "Small" then
		pendingFull = pendingFull or kind ~= "Small"
		if not pending then
			pending = true
			task.defer(function()
				local full = pendingFull
				pending, pendingFull = false, false
				refreshAll(not full)
			end)
		end
	end
end)

-- The server first loads the saved factory, which can take a moment. The
-- loading screen stays until it has arrived.
while not StateStore.Ready do
	RemoteBridge.RefreshState()
	if not StateStore.Ready then
		task.wait(0.5)
	end
end
RollSettings.Load(StateStore.Snapshot.Settings)
if Players.LocalPlayer:GetAttribute("ProgressSaved") == false then
	Notifications.Push("Error", "Progress is not saved in this test session.")
end

refreshAll()

UIKit.Tween(loadingScreen, Theme.Tween.Slow, { BackgroundTransparency = 1 })
task.delay(0.5, function() loadingScreen.Visible = false end)

-- What the factory earned while the player was away.
local shift = StateStore.Snapshot.NightShift
if shift and shift.Credits > 0 then
	task.delay(1, Modals.OpenNightShift, shift, function()
		local response = RemoteBridge.RequestClaimNightShift()
		if response then
			Notifications.Push(response.Ok and "Success" or "Error", response.Message)
		end
	end)
end
