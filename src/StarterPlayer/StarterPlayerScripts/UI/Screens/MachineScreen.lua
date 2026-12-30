-- The windows of the Extractor and the Refinery, opened by the server when the
-- player uses an Inspect prompt. Each machine has three places for stones of
-- its own; the server validates every change.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local StoneRecipe = require(ReplicatedStorage.Shared.StoneRecipe)
local LotSpace = require(ReplicatedStorage.Shared.LotSpace)
local Theme = require(script.Parent.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))
local StoneIcon = require(script.Parent.Parent:WaitForChild("StoneIcon"))
local Format = require(script.Parent.Parent:WaitForChild("Format"))
local StateStore = require(script.Parent.Parent:WaitForChild("StateStore"))
local RemoteBridge = require(script.Parent.Parent:WaitForChild("RemoteBridge"))
local Notifications = require(script.Parent.Parent:WaitForChild("Notifications"))
local Window = require(script.Parent.Parent:WaitForChild("Window"))
local UpgradeBoard = require(script.Parent.Parent:WaitForChild("UpgradeBoard"))

local MachineScreen = {}

-- The size the window is drawn for. All rectangles below are measured on it.
local ART = Vector2.new(1774, 887)
local MAX_SIZE = Vector2.new(1180, 590)
local SLOT_CENTERS = { 654, 906, 1158 }
local CARD_LEFTS = { 536, 929, 1322 }
local CARD = Vector2.new(376, 168)
local ROW_TOPS = { 404, 450, 496 }
local CLOSE_DISTANCE = 18

-- What differs between the machines: the traits that change what it makes, its
-- numbers, and how good a set of stones is for it.
local function creditsText(value)
	return Format.Credits(value) .. " Cr/min"
end

local MACHINES = {
	Extractor = {
		Traits = { ProductionSpeed = true, Yield = true, MutationChance = true },
		Stats = Config.GetExtractorStats,
		Rows = {
			{ "Speed", "%.1fs", "Interval" },
			{ "Yield", "x%.2f", "StonesPerCycle" },
			{ "Gold chance", "%.1f%%", "GoldChance" },
			{ "Raw value", creditsText, "ValuePerMinute" },
			{ "Ore power", Config.PowerText, "OrePower" },
		},
		-- Portrait: a part of the machine, its middle from there, how far parts
		-- may reach, and where the camera stands
		View = { Part = "Section2", Middle = Vector3.new(-1, 9.5, 2), Reach = Vector3.new(21, 14, 13), Camera = Vector3.new(-22, 15, -56) },
	},
	Refinery = {
		Traits = { ProductionSpeed = true, Profit = true },
		Stats = function(parts, totals)
			local stats = Config.GetRefineryStats(parts, totals, StateStore.Snapshot.Refits)
			stats.ValuePerMinute = 60 / stats.SecondsPerStone * stats.StonesPerStone * stats.SaleMultiplier * stats.OrePower
				* Config.MaterialStones.Basic.Value * (1 + stats.JackpotChance / 100 * (Config.JackpotMultiplier - 1))
			return stats
		end,
		Rows = {
			{ "Speed", "%.1fs a stone", "SecondsPerStone" },
			{ "Refined", "x%.2f", "StonesPerStone" },
			{ "Sale price", "x%.2f", "SaleMultiplier" },
			{ "Up to", creditsText, "ValuePerMinute" },
			{ "Ore power", Config.PowerText, "OrePower" },
		},
		View = { Part = "Section5", Middle = Vector3.new(-1, 9, 0), Reach = Vector3.new(17, 14, 13), Camera = Vector3.new(-16, 13, -46) },
	},
}

local function at(x, y)
	return UDim2.fromScale(x / ART.X, y / ART.Y)
end

-- Text that scales with the window. `height` is measured like the rectangles.
local function artLabel(parent, x, y, width, height, props)
	local label = UIKit.Label({
		Size = at(width, height),
		Position = at(x, y),
		Text = props.Text,
		Color = props.Color,
		Font = props.Font or Theme.Fonts.SubHeading,
		AlignX = props.AlignX,
		RichText = props.RichText,
		Parent = parent,
	})
	label.TextScaled = true
	return label
end

-- Stats of a machine for a layout of its stones: { [place] = stone }. Special
-- traits in the other machine count here too.
local function statsFor(machine, parts, stones, others)
	local totals = Config.NewTraitTotals()
	for place = 1, Config.SlotsPerMachine do
		if stones[place] then
			Config.AddStoneTraits(totals, stones[place], machine)
		end
		if others and others[place] then
			Config.AddStoneTraits(totals, others[place], machine)
		end
	end
	return MACHINES[machine].Stats(parts, totals)
end

-- The kind of stone that a machine makes with these ores.
local function madeStone(stones)
	local ids = {}
	for place = 1, Config.SlotsPerMachine do
		if stones[place] then
			table.insert(ids, stones[place].Id)
		end
	end
	local kind = StoneRecipe.GetKind(ids)
	if not kind then
		return "Basic Stone"
	elseif kind.Combo then
		return string.format('<font color="#FFCB5A">%s %s</font>', kind.Name, Config.PowerText(Config.GetComboBonus(kind.Combo)))
	end
	return kind.Name .. " Stone"
end

local function traitLine(trait, machine)
	local special = Config.GetSpecialTrait(trait.Name)
	if special then
		return special.Name .. ": " .. special.Text, special.Color
	elseif MACHINES[machine].Traits[trait.Name] then
		return trait.Text, Theme.Colors.Success
	elseif trait.Name == "Luck" then
		return trait.Text, Theme.Colors.AccentAlt
	elseif trait.Assignment ~= "Global" then
		return string.format("%s (%s only)", trait.Text, trait.Assignment), Theme.Colors.MutedText
	end
	return trait.Text .. " (no effect yet)", Theme.Colors.MutedText
end

local function traitSummary(stone, machine)
	local special = Format.SpecialTrait(stone.Traits)
	if special then
		return special.Name, special.Color
	end
	local parts = {}
	for _, trait in ipairs(stone.Traits or {}) do
		if MACHINES[machine].Traits[trait.Name] then
			local suffix = Config.Traits[trait.Name].Suffix
			table.insert(parts, string.format("+%g%s", trait.Value or 0, suffix))
		end
	end
	-- The card is narrow; the full list shows when the stone is selected.
	return #parts > 1 and string.format("%d %s traits", #parts, machine) or parts[1], Theme.Colors.Success
end

-- Both windows are drawn from the same pieces as the other menus.
local function drawFrame(window, machine)
	local function panel(x, y, width, height)
		return UIKit.Panel({ Ornate = true, Size = at(width, height), Position = at(x, y), Parent = window })
	end
	panel(56, 96, 440, 440)
	panel(516, 96, 780, 464)
	panel(1316, 96, 402, 464)
	panel(56, 556, 440, 274)
	panel(516, 580, 1202, 250)
	for _, center in ipairs(SLOT_CENTERS) do
		local dish = UIKit.New("Frame", {
			Size = at(196, 196),
			Position = at(center, 286),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Theme.Colors.Overlay,
			BackgroundTransparency = 0.35,
			Parent = window,
		})
		UIKit.Corner(dish, Theme.CornerPill)
		UIKit.Stroke(dish, Theme.Colors.Accent, 3)
	end
	local function heading(text, x, y, align)
		artLabel(window, x, y, 370, 32, { Text = text, AlignX = align or Enum.TextXAlignment.Center, Font = Theme.Fonts.Heading, Color = Theme.Colors.Warning })
	end
	heading("ORES IN THIS MACHINE", 721, 120)
	heading("SELECTED ORE", 1332, 120)
	heading("BEST ORES", 546, 598, Enum.TextXAlignment.Left)
	UIKit.Plaque({ Text = string.upper(machine), Height = 54, MinWidth = 260, Position = UDim2.new(0.5, 0, 0, -8), AnchorPoint = Vector2.new(0.5, 0), Parent = window })
end

-- A picture of the player's own machine as it looks right now.
local function drawPortrait(viewport, view, machine)
	viewport:ClearAllChildren()
	local lot = UpgradeBoard.FindOwnLot()
	local anchor = lot and lot:FindFirstChild(view.Part, true)
	if not anchor then
		return
	end
	local space = LotSpace.OfMachine(lot, machine)
	local center = anchor.Position + space:VectorToWorldSpace(view.Middle)
	local function copy(root)
		for _, part in ipairs(root:GetDescendants()) do
			if part:IsA("BasePart") and part.Transparency < 1 and part.Archivable then
				local offset = space:VectorToObjectSpace(part.Position - center)
				if math.abs(offset.X) < view.Reach.X and math.abs(offset.Y) < view.Reach.Y and math.abs(offset.Z) < view.Reach.Z and part.Size.Magnitude < 40 then
					local clone = part:Clone()
					clone:ClearAllChildren()
					clone.Parent = viewport
				end
			end
		end
	end
	copy(lot)
	for _, name in ipairs({ "MachineParts", "MachineLooks" }) do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			copy(folder)
		end
	end
	local camera = Instance.new("Camera")
	camera.FieldOfView = 32
	camera.CFrame = CFrame.lookAt(center + space:VectorToWorldSpace(view.Camera), center)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	viewport.LightDirection = space:VectorToWorldSpace(Vector3.new(0.6, -1, 0.9))
end

local function newScreen(machine, parent, options)
	options = options or {}
	local info = MACHINES[machine]
	local first = Config.GetFirstSlot(machine)

	local root = UIKit.New("Frame", {
		Name = machine .. "Screen",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 0,
		Parent = parent,
	})
	local window = UIKit.New("Frame", {
		Name = "Window",
		Size = UDim2.fromScale(0.96, 0.92),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Active = true,
		Parent = root,
	})
	UIKit.New("UIAspectRatioConstraint", { AspectRatio = ART.X / ART.Y, Parent = window })
	UIKit.New("UISizeConstraint", { MaxSize = MAX_SIZE, Parent = window })
	local windowScale = UIKit.New("UIScale", { Parent = window })

	local function closeWindow()
		if options.OnClose then
			options.OnClose()
		end
	end
	local frame = Window.Frame({ Name = "Frame", Size = UDim2.fromScale(1, 1), Parent = window })
	frame.ZIndex = 0
	drawFrame(window, machine)
	Window.CloseButton(window, closeWindow)
	local portrait = UIKit.New("ViewportFrame", {
		Name = "Portrait",
		Size = at(408, 408),
		Position = at(72, 112),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(150, 150, 165),
		LightColor = Color3.fromRGB(255, 236, 205),
		LightDirection = Vector3.new(0.6, -1, 0.9),
		Parent = window,
	})

	-- Machine output
	local output = UIKit.New("Frame", {
		Name = "Output",
		Size = at(412, 246),
		Position = at(70, 570),
		BackgroundTransparency = 1,
		Parent = window,
	})
	local outputTitle = UIKit.Label({
		Size = UDim2.fromScale(0.92, 0.15),
		Position = UDim2.fromScale(0.04, 0.03),
		Font = Theme.Fonts.Heading,
		Color = Theme.Colors.AccentAlt,
		Parent = output,
	})
	outputTitle.TextScaled = true
	local statValues = {}
	for index = 1, #info.Rows + 1 do
		local name = info.Rows[index] and info.Rows[index][1] or "Makes"
		local y = 0.18 + (index - 1) * 0.135
		local label = UIKit.Label({
			Size = UDim2.fromScale(0.3, 0.118),
			Position = UDim2.fromScale(0.04, y),
			Text = name,
			Color = Theme.Colors.SubText,
			Parent = output,
		})
		label.TextScaled = true
		local value = UIKit.Label({
			Size = UDim2.fromScale(0.64, 0.118),
			Position = UDim2.fromScale(0.32, y),
			Font = Theme.Fonts.SubHeading,
			AlignX = Enum.TextXAlignment.Right,
			RichText = true,
			Parent = output,
		})
		value.TextScaled = true
		statValues[index] = value
	end

	local screen = { Instance = root }
	local selectedUid
	local page = 1
	local busy = false
	local inspectPart
	local portraitKey

	-- The stones in a machine: { [place] = stone }.
	local function stonesFrom(slot)
		local stones = {}
		for place = 1, Config.SlotsPerMachine do
			local uid = (StateStore.Snapshot.Equipped or {})[slot + place - 1]
			stones[place] = uid and StateStore.FindStone(uid) or nil
		end
		return stones
	end

	local function send(uid, place)
		if busy then
			return
		end
		busy = true
		local response = RemoteBridge.RequestEquip(uid, first + place - 1)
		busy = false
		if response and response.Ok then
			Notifications.Push("Success", response.Message or machine .. " updated.")
		else
			Notifications.Push("Error", (response and response.Message) or "Could not change that slot.")
		end
		screen:Refresh()
	end

	-- Three stone slots.
	local slots = {}
	for slot, centerX in ipairs(SLOT_CENTERS) do
		local select = UIKit.New("TextButton", {
			Name = "Slot" .. slot,
			Size = at(172, 172),
			Position = at(centerX, 286),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "",
			Parent = window,
		})
		UIKit.Corner(select, Theme.CornerPill)
		local ring = UIKit.Stroke(select, Theme.Colors.AccentAlt, 3)
		ring.Enabled = false
		local icon = StoneIcon.New({ Size = UDim2.fromScale(1, 1), Parent = select })
		local powerLabel = artLabel(window, centerX - 120, 433, 240, 24, { AlignX = Enum.TextXAlignment.Center, Color = Theme.Colors.Warning })
		local nameLabel = artLabel(window, centerX - 120, 401, 240, 30, { AlignX = Enum.TextXAlignment.Center })
		nameLabel.TextStrokeTransparency = 0.2
		local action = UIKit.Button({ Ornate = false,
			Size = at(200, 58),
			Position = at(centerX, 492),
			AnchorPoint = Vector2.new(0.5, 0.5),
			TextColor = Theme.Colors.Overlay,
			Corner = UDim.new(0.25, 0),
			Parent = window,
		})
		action.Name = "SlotAction" .. slot
		action.TextScaled = true
		UIKit.New("UIPadding", {
			PaddingTop = UDim.new(0.2, 0),
			PaddingBottom = UDim.new(0.2, 0),
			Parent = action,
		})

		select.MouseButton1Click:Connect(function()
			local stone = stonesFrom(first)[slot]
			if stone then
				selectedUid = stone.Uid
				screen:Refresh()
			end
		end)
		slots[slot] = { Ring = ring, Icon = icon, Name = nameLabel, Power = powerLabel, Action = action }
		action.MouseButton1Click:Connect(function()
			local mode = slots[slot].Mode
			if mode == "Place" then
				send(selectedUid, slot)
			elseif mode == "Remove" then
				send(nil, slot)
			end
		end)
	end

	-- Details of the selected stone
	local detailIcon = StoneIcon.New({ Size = at(170, 144), Position = at(1432, 164), Parent = window })
	local detailName = artLabel(window, 1336, 318, 362, 34, { AlignX = Enum.TextXAlignment.Center })
	detailName.TextStrokeTransparency = 0.2
	local detailPower = artLabel(window, 1336, 358, 362, 28, { AlignX = Enum.TextXAlignment.Center, Color = Theme.Colors.Warning })
	local detailRows = {}
	for index, top in ipairs(ROW_TOPS) do
		detailRows[index] = artLabel(window, 1340, top, 354, 28, {
			AlignX = Enum.TextXAlignment.Center,
			Font = Theme.Fonts.Body,
		})
	end

	-- Best Stones tray.
	local cards = {}
	for index, left in ipairs(CARD_LEFTS) do
		local card = UIKit.New("TextButton", {
			Name = "Card" .. index,
			Size = at(CARD.X, CARD.Y),
			Position = at(left, 646),
			BackgroundColor3 = Theme.Colors.Overlay,
			BackgroundTransparency = 0.6,
			Text = "",
			Parent = window,
		})
		UIKit.Corner(card, UDim.new(0.1, 0))
		local ring = UIKit.Stroke(card, Theme.Colors.AccentAlt, 3)
		ring.Enabled = false
		local icon = StoneIcon.New({ Size = at(124, 124), Position = at(left + 14, 668), Parent = window })
		cards[index] = {
			Button = card,
			Ring = ring,
			Icon = icon,
			Name = artLabel(window, left + 150, 674, 214, 32, {}),
			Rarity = artLabel(window, left + 150, 712, 214, 26, { RichText = true }),
			Effect = artLabel(window, left + 150, 746, 214, 28, { Font = Theme.Fonts.Body }),
		}
		card.MouseButton1Click:Connect(function()
			local uid = cards[index].Uid
			if uid then
				selectedUid = selectedUid ~= uid and uid or nil
				screen:Refresh()
			end
		end)
	end
	local emptyText = artLabel(window, CARD_LEFTS[1] + 20, 714, CARD.X - 40, 30, {
		Text = "No spare ores",
		AlignX = Enum.TextXAlignment.Center,
		Color = Theme.Colors.SubText,
	})

	local pageLabel = artLabel(window, 1560, 602, 80, 26, { AlignX = Enum.TextXAlignment.Center })
	local function pageButton(x, text, step)
		local button = UIKit.Button({ Ornate = false,
			Size = at(52, 40),
			Position = at(x, 594),
			Color = Theme.Colors.PanelRaised,
			Text = text,
			Corner = UDim.new(0.25, 0),
			Parent = window,
		})
		button.TextScaled = true
		button.MouseButton1Click:Connect(function()
			page += step
			screen:Refresh()
		end)
		return button
	end
	local previousPage = pageButton(1500, "<", -1)
	local nextPage = pageButton(1648, ">", 1)

	function screen:Refresh()
		local snapshot = StateStore.Snapshot
		local parts = snapshot.Parts or {}
		local equipped = stonesFrom(first)
		local others = stonesFrom(Config.GetFirstSlot(machine == "Extractor" and "Refinery" or "Extractor"))
		local current = statsFor(machine, parts, equipped, others)

		-- Spare stones, best for this machine first.
		local isEquipped = {}
		for place = 1, Config.SlotsPerMachine do
			for _, stone in pairs({ equipped[place], others[place] }) do
				isEquipped[stone.Uid] = true
			end
		end
		local spare, worth = {}, {}
		for _, stone in ipairs(snapshot.Inventory or {}) do
			if not isEquipped[stone.Uid] then
				local candidate = table.clone(stone)
				candidate.Assignment = machine
				-- Special traits help the whole factory, so they always lead.
				worth[stone.Uid] = statsFor(machine, parts, { candidate }).ValuePerMinute + (Format.SpecialTrait(stone.Traits) and 1e6 or 0)
				table.insert(spare, stone)
			end
		end
		table.sort(spare, function(a, b)
			if worth[a.Uid] ~= worth[b.Uid] then
				return worth[a.Uid] > worth[b.Uid]
			end
			return a.Uid < b.Uid
		end)

		local selected = selectedUid and StateStore.FindStone(selectedUid) or nil
		if not selected then
			selectedUid = nil
		end
		local placing = selected ~= nil and not isEquipped[selectedUid]

		-- Preview the best slot to put the selected stone in.
		local preview, previewed
		if placing then
			local candidate = table.clone(selected)
			candidate.Assignment = machine
			for slot = 1, Config.SlotsPerMachine do
				local layout = table.clone(equipped)
				layout[slot] = candidate
				local stats = statsFor(machine, parts, layout, others)
				if not preview or stats.ValuePerMinute > preview.ValuePerMinute then
					preview, previewed = stats, layout
				end
			end
		end

		-- What the Extractor puts into the stones that arrive at the Refinery
		local dugPower = machine == "Refinery" and statsFor("Extractor", parts, others, equipped).OrePower or 1
		local waiting = not snapshot.TutorialComplete and not snapshot.StarterStoneEquipped
		outputTitle.Text = machine == "Refinery" and string.format("Basic sells for %s Cr", Format.Credits(current.Prices.Basic * dugPower))
			or waiting and (snapshot.StarterStonePurchased and "IDLE: place your Cobble Stone" or "IDLE: pull the lever first")
			or string.format("Basic %s Cr  •  Gold %s Cr", Format.Credits(Config.MaterialStones.Basic.Value * current.OrePower), Format.Credits(Config.MaterialStones.Gold.Value * current.OrePower))
		local function stat(index, format, key)
			local function show(value)
				return type(format) == "function" and format(value) or string.format(format, value)
			end
			local text = show(current[key])
			local after = preview and show(preview[key])
			if after and after ~= text then
				text = string.format('%s → <font color="#55F091">%s</font>', text, after)
			end
			statValues[index].Text = text
		end
		for index, row in ipairs(info.Rows) do
			stat(index, row[2], row[3])
		end
		statValues[#info.Rows + 1].Text = madeStone(previewed or equipped)

		for slot, view in ipairs(slots) do
			local stone = equipped[slot]
			view.Icon:Set(stone)
			view.Ring.Enabled = stone ~= nil and stone.Uid == selectedUid
			view.Name.Text = stone and (stone.DisplayName or stone.Name) or "Empty"
			view.Name.TextColor3 = stone and Theme.Colors.Text or Theme.Colors.MutedText
			view.Power.Text = stone and Config.PowerText(Config.GetStone(stone.Id).Power) or ""
			view.Mode = placing and "Place" or stone and "Remove" or nil
			view.Action.Visible = view.Mode ~= nil
			view.Action.Text = placing and (stone and "REPLACE" or "PLACE") or "REMOVE"
			view.Action.BackgroundColor3 = placing and Theme.Colors.Success or Theme.Colors.Danger
		end

		detailIcon:Set(selected)
		detailName.Text = selected and (selected.DisplayName or selected.Name) or ""
		detailName.TextColor3 = selected and Theme.RarityColor(selected.Rarity) or Theme.Colors.Text
		detailPower.Text = selected and Format.Power(selected) or ""
		for index, row in ipairs(detailRows) do
			local trait = selected and selected.Traits and selected.Traits[index]
			if trait then
				row.Text, row.TextColor3 = traitLine(trait, machine)
			else
				row.Text = index == 1 and (selected and "No traits" or "Select an ore to see its power") or ""
				row.TextColor3 = Theme.Colors.SubText
			end
		end

		local pages = math.max(1, math.ceil(#spare / #cards))
		page = math.clamp(page, 1, pages)
		pageLabel.Text = string.format("%d / %d", page, pages)
		pageLabel.Visible = pages > 1
		previousPage.Visible = pages > 1
		nextPage.Visible = pages > 1
		emptyText.Visible = #spare == 0
		for index, card in ipairs(cards) do
			local stone = spare[(page - 1) * #cards + index]
			card.Uid = stone and stone.Uid
			card.Icon:Set(stone)
			card.Ring.Enabled = stone ~= nil and stone.Uid == selectedUid
			local mutated = stone and stone.Mutation and stone.Mutation ~= "None"
			card.Name.Text = stone and stone.Name or ""
			card.Rarity.Text = stone and string.format('%s  <font color="#FFCB5A">%s</font>', mutated and stone.Mutation or stone.Rarity, Config.PowerText(Config.GetStone(stone.Id).Power)) or ""
			card.Rarity.TextColor3 = stone and Theme.RarityColor(stone.Rarity) or Theme.Colors.Text
			local summary, summaryColor
			if stone then
				summary, summaryColor = traitSummary(stone, machine)
			end
			local none = stone and #(stone.Traits or {}) == 0 and "No traits" or "No effect here"
			card.Effect.Text = stone and (summary or none) or ""
			card.Effect.TextColor3 = summary and summaryColor or Theme.Colors.MutedText
		end
	end

	-- The Inspect pad. The window closes when the player walks away from it.
	function screen:SetTarget(part)
		inspectPart = part
	end

	root:GetPropertyChangedSignal("Visible"):Connect(function()
		if not root.Visible then
			selectedUid = nil
			page = 1
			return
		end
		drawPortrait(portrait, info.View, machine)
		windowScale.Scale = 0.9
		UIKit.Tween(windowScale, Theme.Tween.Pop, { Scale = 1 })
		while root.Visible do
			local character = Players.LocalPlayer.Character
			if inspectPart and inspectPart.Parent and character
				and (character:GetPivot().Position - inspectPart.Position).Magnitude > CLOSE_DISTANCE then
				closeWindow()
			end
			-- New stones take a moment to show up on the machine.
			local key = inspectPart and inspectPart.Parent and tostring(inspectPart.Parent:GetAttribute("Stones"))
			if key and key ~= portraitKey then
				if portraitKey then
					task.wait(1)
					drawPortrait(portrait, info.View, machine)
				end
				portraitKey = key
			end
			task.wait(0.25)
		end
	end)

	screen:Refresh()
	return screen
end

-- A screen module for one machine, used like every other screen.
function MachineScreen.For(machine)
	return {
		New = function(parent, options)
			return newScreen(machine, parent, options)
		end,
	}
end

return MachineScreen
