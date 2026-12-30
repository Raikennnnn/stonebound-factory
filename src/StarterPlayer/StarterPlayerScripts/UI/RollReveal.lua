-- Shows what a lever pull produced. Every result gets a card with its odds;
-- the ones RollSettings allows also get a 3D cutscene, one at a time.
-- Buying still happens at the platform, so nothing here talks to the server.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Format = require(script.Parent:WaitForChild("Format"))
local Window = require(script.Parent:WaitForChild("Window"))
local StoneIcon = require(script.Parent:WaitForChild("StoneIcon"))
local RollSettings = require(script.Parent:WaitForChild("RollSettings"))
local Cinematics = require(script.Parent:WaitForChild("Cinematics"))

local RollReveal = {}

local CARD_SECONDS = 6
local COUNT_SECONDS = 0.6 -- the odds count up this long
local READ_SECONDS = 0.6 -- the real odds stay at least this long when a click ends the count
local CARD_SIZE = Vector2.new(300, 126)

-- Checked from the top down; `Odds` is the "1 in N" needed.
local TIERS = {
	{ Odds = 1000000, Title = "ONE IN A MILLION!", Power = 5, Hold = 5 },
	{ Odds = 10000, Title = "ONCE IN A LIFETIME!", Power = 4, Hold = 3.6 },
	{ Odds = 1000, Title = "INCREDIBLE ROLL!", Power = 3, Hold = 2.7 },
	{ Odds = 100, Title = "GREAT ROLL!", Power = 2, Hold = 2.1 },
	{ Odds = 0, Title = "NICE ROLL!", Power = 1, Hold = 1.8 },
}

local layer
local cardRow
local playToken = 0
local activeReveal
local activeCinematic
local setHudVisible

local function accentColor(result)
	return Config.GetMutation(result.Mutation).Color or Theme.RarityColor(result.Rarity)
end

local function iconStone(result)
	return { Uid = "roll", Name = result.Name, Rarity = result.Rarity, Mutation = result.Mutation }
end

local function rarityLine(result)
	if result.Mutation and result.Mutation ~= "None" then
		return result.Rarity .. "  •  " .. result.Mutation
	end
	return result.Rarity
end

local function outlined(label, thickness)
	UIKit.New("UIStroke", { Color = Theme.Colors.Overlay, Thickness = thickness, Parent = label })
	return label
end

local function showCards(results, token)
	for index, result in ipairs(results) do
		local card = UIKit.New("Frame", {
			Name = "RollCard" .. index,
			Size = UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y),
			BackgroundTransparency = 1,
			LayoutOrder = index,
			Parent = cardRow,
		})
		local frame = Window.Frame({ Name = "Art", Size = UDim2.fromScale(1, 1), Parent = card })
		frame.SliceScale = 0.24
		frame.Active = false
		local icon = StoneIcon.New({ Size = UDim2.fromOffset(72, 72), Position = UDim2.fromOffset(20, 26), Parent = frame })
		icon:Set(iconStone(result))
		local function line(y, height, text, color, font)
			local label = UIKit.Label({
				Size = UDim2.new(1, -122, 0, height),
				Position = UDim2.fromOffset(100, y),
				Text = text,
				Color = color,
				Font = font or Theme.Fonts.Heading,
				Parent = frame,
			})
			label.TextScaled = true
			return label
		end
		line(20, 19, result.DisplayName or result.Name, Theme.Colors.Text)
		line(41, 24, Format.Odds(result.Odds) or "STARTER STONE", accentColor(result))
		line(68, 16, string.format("%s  •  %s Cr", Format.Power(result), Format.Price(result.Price)), Theme.Colors.Warning, Theme.Fonts.SubHeading)
		local special = Format.SpecialTrait(result.Traits)
		-- Beside a special trait the normal ones get a smaller line: they count in the odds too.
		local others = special and Config.TraitKindsText(result.Traits)
		line(others and 84 or 88, others and 15 or 16, special and special.Name .. ": " .. special.Text or Format.Traits(result.Traits), special and special.Color or #(result.Traits or {}) > 0 and Theme.Colors.Success or Theme.Colors.MutedText, Theme.Fonts.SubHeading)
		if others then
			line(100, 13, others, Theme.Colors.Success, Theme.Fonts.SubHeading)
		end

		local scale = UIKit.New("UIScale", { Scale = 0.6, Parent = card })
		task.delay((index - 1) * 0.08, function()
			UIKit.Tween(scale, Theme.Tween.Pop, { Scale = 1 })
		end)
	end
	task.delay(CARD_SECONDS, function()
		if token == playToken then
			cardRow:ClearAllChildren()
			RollReveal.LayoutCards()
		end
	end)
end

function RollReveal.LayoutCards()
	UIKit.New("UIGridLayout", {
		CellSize = UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y),
		CellPadding = UDim2.fromOffset(8, 4),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = cardRow,
	})
end

local function endCinematic()
	if activeCinematic then
		activeCinematic.Destroy()
		activeCinematic = nil
		setHudVisible(true)
	end
end

-- Black bars at the top and bottom, and a reminder that a click skips.
local function letterbox(root)
	for _, edge in ipairs({ 0, 1 }) do
		local bar = UIKit.New("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			Position = UDim2.fromScale(0, edge),
			AnchorPoint = Vector2.new(0, edge),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			Parent = root,
		})
		UIKit.Tween(bar, Theme.Tween.Slow, { Size = UDim2.fromScale(1, 0.085) })
	end
	return UIKit.Label({
		Size = UDim2.new(1, -24, 0, 20),
		Position = UDim2.new(0, 0, 1, -12),
		AnchorPoint = Vector2.new(0, 1),
		Text = "Click to skip",
		TextSize = 14,
		Color = Theme.Colors.SubText,
		AlignX = Enum.TextXAlignment.Right,
		ZIndex = 6,
		Parent = root,
	})
end

-- Runs one reveal and returns once it is finished or skipped. Players with
-- reduced motion turned on get a still picture instead of the cutscene.
local function playReveal(result, tier, token)
	local color = accentColor(result)
	local clicked = false
	local root = UIKit.New("TextButton", {
		Name = "RollReveal",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.Overlay,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 25,
		Parent = layer,
	})
	activeReveal = root
	root.MouseButton1Click:Connect(function()
		clicked = true
	end)
	local function replaced()
		return token ~= playToken or not root.Parent
	end

	local hint = letterbox(root)
	local cinematic = not GuiService.ReducedMotionEnabled and Cinematics.Play(result, tier.Power) or nil
	if cinematic then
		activeCinematic = cinematic
		setHudVisible(false)
		while not cinematic.Finished and not replaced() do
			if clicked then
				cinematic.Skip()
			end
			RunService.RenderStepped:Wait()
		end
	else
		UIKit.Tween(root, Theme.Tween.Normal, { BackgroundTransparency = 0.15 })
		StoneIcon.New({
			Size = UDim2.fromOffset(280, 280),
			Position = UDim2.fromScale(0.5, 0.42),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Parent = root,
		}):Set(iconStone(result))
	end
	if replaced() then
		return
	end
	hint.Text = "Click to continue"
	-- Soft shadow so the text stays readable over bright scenes.
	local shade = UIKit.New("Frame", {
		Size = UDim2.fromScale(1, 0.5),
		Position = UDim2.fromScale(0, 1),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = Theme.Colors.Overlay,
		BorderSizePixel = 0,
		Parent = root,
	})
	UIKit.Gradient(shade, ColorSequence.new(Color3.new(1, 1, 1)), 90, NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.4, 0.35),
		NumberSequenceKeypoint.new(1, 0.2),
	}))

	local function text(offset, height, value, textColor)
		return outlined(UIKit.Label({
			Size = UDim2.new(1, -32, 0, height),
			Position = UDim2.new(0.5, 0, 0.42, offset),
			AnchorPoint = Vector2.new(0.5, 0),
			Text = value,
			Font = Theme.Fonts.Heading,
			TextSize = height,
			Color = textColor,
			AlignX = Enum.TextXAlignment.Center,
			ZIndex = 5,
			Parent = root,
		}), 2.5)
	end
	local title = result.IsNew and "NEW STONE!" or tier.Title
	if result.IsNew and tier.Odds >= 100 then
		title ..= " " .. tier.Title
	end
	text(-220, 36, title, Theme.Colors.AccentAlt)
	local odds = text(150, 48, Format.Odds(result.Odds) or "STARTER STONE", color)
	text(204, 28, result.DisplayName or result.Name, Theme.Colors.Text)
	text(238, 18, rarityLine(result) .. "  •  " .. Format.Power(result), Theme.RarityColor(result.Rarity))
	local reason = Config.PriceReason(result.Mutation, result.Traits)
	text(264, 18, string.format("Buy it at the platform for %s Credits", Format.Price(result.Price)) .. (reason and "  •  " .. reason or ""), Theme.Colors.SubText)

	local special = Format.SpecialTrait(result.Traits)
	if special then
		local banner = text(-178, 28, string.upper(special.Name) .. "  •  " .. special.Text, special.Color)
		local pop = UIKit.New("UIScale", { Scale = 2, Parent = banner })
		UIKit.Tween(pop, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
	end
	text(292, 16, Format.Traits(result.Traits), #(result.Traits or {}) > 0 and Theme.Colors.Success or Theme.Colors.MutedText)

	-- Count up to the real odds, then wait for a click or the timer. The click
	-- that skipped the cutscene must not also skip the result, and one during the
	-- count only ends the count: the last number shown is always the real one.
	clicked = false
	local startedAt = os.clock()
	local closeAt = startedAt + tier.Hold
	if result.Odds and not GuiService.ReducedMotionEnabled then
		odds.TextTransparency = 0.4 -- faded while it is not the real number yet
		while not clicked and not replaced() do
			local alpha = (os.clock() - startedAt) / COUNT_SECONDS
			if alpha >= 1 then
				break
			end
			odds.Text = Format.Odds(1 + (result.Odds - 1) * (1 - (1 - alpha) ^ 3))
			RunService.RenderStepped:Wait()
		end
		if replaced() then
			return
		end
		odds.Text = Format.Odds(result.Odds)
		odds.TextTransparency = 0
		local pop = UIKit.New("UIScale", { Scale = 1.2, Parent = odds })
		UIKit.Tween(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		if clicked then
			clicked = false
			closeAt = os.clock() + READ_SECONDS
		end
	end
	while os.clock() < closeAt and not clicked and not replaced() do
		RunService.RenderStepped:Wait()
	end
	if not replaced() then
		activeReveal = nil
		endCinematic()
		root:Destroy()
	end
end

function RollReveal.Init(parent, onHudVisible)
	layer = parent
	setHudVisible = onHudVisible
	Cinematics.Preload()
	cardRow = UIKit.New("Frame", {
		Name = "RollCards",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.new(1, -24, 0, 230),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Parent = parent,
	})
	RollReveal.LayoutCards()
end

function RollReveal.SetTop(y)
	cardRow.Position = UDim2.new(0.5, 0, 0, y)
end

function RollReveal.Play(results)
	playToken += 1
	local token = playToken
	if activeReveal then
		activeReveal:Destroy()
		activeReveal = nil
	end
	endCinematic()
	cardRow:ClearAllChildren()
	RollReveal.LayoutCards()

	local reveals = {}
	for _, result in ipairs(results) do
		if RollSettings.ShouldAnimate(result) then
			table.insert(reveals, result)
		end
	end
	-- The rarest one goes last.
	table.sort(reveals, function(a, b)
		return (a.Odds or 0) < (b.Odds or 0)
	end)
	for _, result in ipairs(reveals) do
		for _, tier in ipairs(TIERS) do
			if (result.Odds or 0) >= tier.Odds then
				playReveal(result, tier, token)
				break
			end
		end
		if token ~= playToken then
			return
		end
	end
	if token == playToken then
		showCards(results, token)
	end
end

return RollReveal
