-- Extractor Inspection window, opened by the server when the player uses the
-- Inspect prompt. Stones are placed into the player's three shared equipment
-- slots and assigned to the Extractor; the server validates every change.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent.Parent:WaitForChild("Theme"))
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))
local Assets = require(script.Parent.Parent:WaitForChild("Assets"))
local StoneIcon = require(script.Parent.Parent:WaitForChild("StoneIcon"))
local Format = require(script.Parent.Parent:WaitForChild("Format"))
local StateStore = require(script.Parent.Parent:WaitForChild("StateStore"))
local RemoteBridge = require(script.Parent.Parent:WaitForChild("RemoteBridge"))
local Notifications = require(script.Parent.Parent:WaitForChild("Notifications"))

local ExtractorScreen = {}

-- Pixel size of the panel artwork. All rectangles below are measured on it.
local ART = Vector2.new(1774, 887)
local MAX_SIZE = Vector2.new(1180, 590)
local SLOT_CENTERS = { 632, 888, 1148 }
local CARD_LEFTS = { 675, 1008, 1338 }
local ROW_TOPS = { 437, 489, 541 }
local CLOSE_DISTANCE = 18

-- Traits that change what the Extractor makes.
local EXTRACTOR_TRAITS = { ProductionSpeed = true, Yield = true, MutationChance = true }

local function at(x, y)
	return UDim2.fromScale(x / ART.X, y / ART.Y)
end

-- Text that scales with the artwork. `height` is the text size on the artwork.
local function artLabel(parent, x, y, width, height, props)
	local label = UIKit.Label({
		Size = at(width, height),
		Position = at(x, y),
		Text = props.Text,
		Color = props.Color,
		Font = props.Font or Theme.Fonts.SubHeading,
		AlignX = props.AlignX,
		Parent = parent,
	})
	label.TextScaled = true
	return label
end

-- Stats for a slot layout: { [slot] = stone }.
local function statsFor(level, stones)
	local totals = Config.NewTraitTotals()
	for slot = 1, Config.MaxEquipmentSlots do
		if stones[slot] then
			Config.AddStoneTraits(totals, stones[slot], "Extractor")
		end
	end
	return Config.GetExtractorStats(level, totals)
end

local function traitLine(trait)
	local special = Config.GetSpecialTrait(trait.Name)
	if special then
		return special.Name .. ": " .. special.Text, special.Color
	elseif EXTRACTOR_TRAITS[trait.Name] then
		return trait.Text, Theme.Colors.Success
	elseif trait.Name == "Luck" then
		return trait.Text, Theme.Colors.AccentAlt
	elseif trait.Assignment == "Refinery" then
		return trait.Text .. " (Refinery only)", Theme.Colors.MutedText
	end
	return trait.Text .. " (no effect yet)", Theme.Colors.MutedText
end

local function extractorSummary(stone)
	local special = Format.SpecialTrait(stone.Traits)
	if special then
		return special.Name, special.Color
	end
	local parts = {}
	for _, trait in ipairs(stone.Traits or {}) do
		if EXTRACTOR_TRAITS[trait.Name] then
			local suffix = Config.Traits[trait.Name].Suffix
			table.insert(parts, string.format("+%g%s", trait.Value or 0, suffix))
		end
	end
	-- The card is narrow; the full list shows when the stone is selected.
	return #parts > 1 and string.format("%d Extractor traits", #parts) or parts[1], Theme.Colors.Success
end

function ExtractorScreen.New(parent, options)
	options = options or {}

	local root = UIKit.New("Frame", {
		Name = "ExtractorScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 0,
		Parent = parent,
	})
	local window = UIKit.New("ImageLabel", {
		Name = "Window",
		Size = UDim2.fromScale(0.96, 0.92),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = Assets.MachineImage("Extractor") or "",
		ScaleType = Enum.ScaleType.Stretch,
		Active = true,
		Parent = root,
	})
	UIKit.New("UIAspectRatioConstraint", { AspectRatio = ART.X / ART.Y, Parent = window })
	UIKit.New("UISizeConstraint", { MaxSize = MAX_SIZE, Parent = window })
	local windowScale = UIKit.New("UIScale", { Parent = window })

	-- The X is drawn in the artwork; this is its click area.
	local close = UIKit.New("TextButton", {
		Name = "Close",
		Size = at(104, 104),
		Position = at(1644, 80),
		BackgroundTransparency = 1,
		Text = "",
		Parent = window,
	})
	local function closeWindow()
		if options.OnClose then
			options.OnClose()
		end
	end
	close.MouseButton1Click:Connect(closeWindow)

	-- Machine output, over the base of the drawn machine.
	local output = UIKit.Panel({
		Size = at(450, 196),
		Position = at(74, 606),
		Color = Theme.Colors.Overlay,
		Transparency = 0.12,
		StrokeColor = Theme.Colors.Accent,
		Corner = UDim.new(0.06, 0),
		Parent = window,
	})
	output.Name = "Output"
	local outputTitle = UIKit.Label({
		Size = UDim2.fromScale(0.92, 0.17),
		Position = UDim2.fromScale(0.04, 0.03),
		Font = Theme.Fonts.Heading,
		Color = Theme.Colors.AccentAlt,
		Parent = output,
	})
	outputTitle.TextScaled = true
	local statValues = {}
	for index, name in ipairs({ "Speed", "Yield", "Gold chance", "Raw value" }) do
		local y = 0.23 + (index - 1) * 0.185
		local label = UIKit.Label({
			Size = UDim2.fromScale(0.34, 0.16),
			Position = UDim2.fromScale(0.04, y),
			Text = name,
			Color = Theme.Colors.SubText,
			Parent = output,
		})
		label.TextScaled = true
		local value = UIKit.Label({
			Size = UDim2.fromScale(0.57, 0.16),
			Position = UDim2.fromScale(0.39, y),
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

	local function equippedStones()
		local stones = {}
		for slot = 1, Config.MaxEquipmentSlots do
			local uid = (StateStore.Snapshot.Equipped or {})[slot]
			stones[slot] = uid and StateStore.FindStone(uid) or nil
		end
		return stones
	end

	local function send(uid, slot)
		if busy then
			return
		end
		busy = true
		local response = RemoteBridge.RequestEquip(uid, slot, uid and "Extractor" or nil)
		busy = false
		if response and response.Ok then
			Notifications.Push("Success", response.Message or "Extractor updated.")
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
			Size = at(136, 136),
			Position = at(centerX, 424),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "",
			Parent = window,
		})
		UIKit.Corner(select, Theme.CornerPill)
		local ring = UIKit.Stroke(select, Theme.Colors.AccentAlt, 3)
		ring.Enabled = false
		local icon = StoneIcon.New({ Size = UDim2.fromScale(1, 1), Parent = select })
		local nameLabel = artLabel(window, centerX - 112, 500, 224, 28, { AlignX = Enum.TextXAlignment.Center })
		nameLabel.TextStrokeTransparency = 0.2
		local action = UIKit.Button({
			Size = at(184, 50),
			Position = at(centerX, 576),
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
			local stone = equippedStones()[slot]
			if stone then
				selectedUid = stone.Uid
				screen:Refresh()
			end
		end)
		slots[slot] = { Ring = ring, Icon = icon, Name = nameLabel, Action = action }
		action.MouseButton1Click:Connect(function()
			local mode = slots[slot].Mode
			if mode == "Place" then
				send(selectedUid, slot)
			elseif mode == "Remove" then
				send(nil, slot)
			end
		end)
	end

	-- Details of the selected stone.
	local detailIcon = StoneIcon.New({ Size = at(150, 126), Position = at(1427, 246), Parent = window })
	local detailName = artLabel(window, 1400, 380, 204, 32, { AlignX = Enum.TextXAlignment.Center })
	detailName.TextStrokeTransparency = 0.2
	local detailRows = {}
	for index, top in ipairs(ROW_TOPS) do
		detailRows[index] = artLabel(window, 1347, top + 8, 308, 26, {
			AlignX = Enum.TextXAlignment.Center,
			Font = Theme.Fonts.Body,
		})
	end

	-- Best Stones tray.
	local cards = {}
	for index, left in ipairs(CARD_LEFTS) do
		local card = UIKit.New("TextButton", {
			Name = "Card" .. index,
			Size = at(303, 108),
			Position = at(left, 676),
			BackgroundTransparency = 1,
			Text = "",
			Parent = window,
		})
		UIKit.Corner(card, UDim.new(0.1, 0))
		local ring = UIKit.Stroke(card, Theme.Colors.AccentAlt, 3)
		ring.Enabled = false
		local icon = StoneIcon.New({ Size = at(90, 86), Position = at(left + 17, 687), Parent = window })
		cards[index] = {
			Button = card,
			Ring = ring,
			Icon = icon,
			Name = artLabel(window, left + 122, 688, 172, 28, {}),
			Rarity = artLabel(window, left + 122, 718, 172, 22, {}),
			Effect = artLabel(window, left + 122, 744, 172, 26, { Font = Theme.Fonts.Body }),
		}
		card.MouseButton1Click:Connect(function()
			local uid = cards[index].Uid
			if uid then
				selectedUid = selectedUid ~= uid and uid or nil
				screen:Refresh()
			end
		end)
	end
	local emptyText = artLabel(window, CARD_LEFTS[1] + 118, 716, 176, 26, {
		Text = "No spare stones",
		AlignX = Enum.TextXAlignment.Center,
		Color = Theme.Colors.SubText,
	})

	local pageLabel = artLabel(window, 1452, 642, 90, 26, { AlignX = Enum.TextXAlignment.Center })
	local function pageButton(x, text, step)
		local button = UIKit.Button({
			Size = at(52, 40),
			Position = at(x, 635),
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
	local previousPage = pageButton(1394, "<", -1)
	local nextPage = pageButton(1548, ">", 1)

	function screen:Refresh()
		local snapshot = StateStore.Snapshot
		local level = snapshot.FactoryLevel or 1
		local equipped = equippedStones()
		local current = statsFor(level, equipped)

		-- Spare stones, best for the Extractor first.
		local isEquipped = {}
		for slot = 1, Config.MaxEquipmentSlots do
			if equipped[slot] then
				isEquipped[equipped[slot].Uid] = true
			end
		end
		local spare, worth = {}, {}
		for _, stone in ipairs(snapshot.Inventory or {}) do
			if not isEquipped[stone.Uid] then
				local totals = Config.NewTraitTotals()
				local candidate = table.clone(stone)
				candidate.Assignment = "Extractor"
				Config.AddStoneTraits(totals, candidate, "Extractor")
				-- Special traits help the whole factory, so they always lead.
				worth[stone.Uid] = Config.GetExtractorStats(1, totals).ValuePerMinute + (Format.SpecialTrait(stone.Traits) and 1000 or 0)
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
		local preview
		if placing then
			local candidate = table.clone(selected)
			candidate.Assignment = "Extractor"
			for slot = 1, Config.MaxEquipmentSlots do
				local layout = table.clone(equipped)
				layout[slot] = candidate
				local stats = statsFor(level, layout)
				if not preview or stats.ValuePerMinute > preview.ValuePerMinute then
					preview = stats
				end
			end
		end

		local waiting = not snapshot.TutorialComplete and not snapshot.StarterStoneEquipped
		outputTitle.Text = waiting and (snapshot.StarterStonePurchased and "IDLE: place your Cobble Stone" or "IDLE: pull the lever first")
			or string.format("Basic %d Cr  •  Gold %d Cr", Config.MaterialStones.Basic.Value, Config.MaterialStones.Gold.Value)
		local function stat(index, format, key)
			local text = string.format(format, current[key])
			local after = preview and string.format(format, preview[key])
			if after and after ~= text then
				text = string.format('%s → <font color="#55F091">%s</font>', text, after)
			end
			statValues[index].Text = text
		end
		stat(1, "%.1fs", "Interval")
		stat(2, "x%.2f", "StonesPerCycle")
		stat(3, "%.1f%%", "GoldChance")
		stat(4, "%.0f Cr/min", "ValuePerMinute")

		for slot, view in ipairs(slots) do
			local stone = equipped[slot]
			local elsewhere = stone and stone.Assignment ~= "Extractor"
			view.Icon:Set(stone)
			view.Ring.Enabled = stone ~= nil and stone.Uid == selectedUid
			view.Name.Text = stone and (elsewhere and "In " .. (stone.Assignment or "use") or stone.DisplayName or stone.Name) or ""
			view.Name.TextColor3 = elsewhere and Theme.Colors.Warning or Theme.Colors.Text
			view.Mode = placing and "Place" or stone and "Remove" or nil
			view.Action.Visible = view.Mode ~= nil
			view.Action.Text = placing and (stone and "REPLACE" or "PLACE") or "REMOVE"
			view.Action.BackgroundColor3 = placing and Theme.Colors.Success or Theme.Colors.Danger
		end

		detailIcon:Set(selected)
		detailName.Text = selected and (selected.DisplayName or selected.Name) or ""
		detailName.TextColor3 = selected and Theme.RarityColor(selected.Rarity) or Theme.Colors.Text
		for index, row in ipairs(detailRows) do
			local trait = selected and selected.Traits and selected.Traits[index]
			if trait then
				row.Text, row.TextColor3 = traitLine(trait)
			else
				row.Text = index == 1 and (selected and "No traits" or "Select a stone to see its effects") or ""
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
			card.Rarity.Text = stone and (mutated and stone.Mutation or stone.Rarity) or ""
			card.Rarity.TextColor3 = stone and Theme.RarityColor(stone.Rarity) or Theme.Colors.Text
			local summary, summaryColor
			if stone then
				summary, summaryColor = extractorSummary(stone)
			end
			local none = stone and #(stone.Traits or {}) == 0 and "No traits" or "No Extractor effect"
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
		windowScale.Scale = 0.9
		UIKit.Tween(windowScale, Theme.Tween.Pop, { Scale = 1 })
		while root.Visible do
			local character = Players.LocalPlayer.Character
			if inspectPart and inspectPart.Parent and character
				and (character:GetPivot().Position - inspectPart.Position).Magnitude > CLOSE_DISTANCE then
				closeWindow()
			end
			task.wait(0.25)
		end
	end)

	screen:Refresh()
	return screen
end

return ExtractorScreen
