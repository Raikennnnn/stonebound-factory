-- The market stand where refined stones are sold, and the seller behind it.
--
-- The seller looks like a random friend of the lot's owner, or a default
-- avatar if they have none. The server only
-- builds the stand and the character; SellerMotion on each client moves it.

local Players = game:GetService("Players")

local SellBooth = {}

local WOOD = Color3.fromRGB(150, 92, 48)
local LIGHT_WOOD = Color3.fromRGB(178, 114, 62)
local DARK_WOOD = Color3.fromRGB(94, 56, 34)
local BRASS = Color3.fromRGB(214, 156, 58)
local NAVY = Color3.fromRGB(38, 48, 88)
local CREAM = Color3.fromRGB(250, 238, 206)
local YELLOW = Color3.fromRGB(255, 200, 62)
local GLOW = Color3.fromRGB(255, 196, 104)

local STEP_FORWARD = 2.5 -- from the old counter, away from the lot wall
local PAD_DISTANCE = 7.4
local DECK_TOP = 0.4
local COUNTER_TOP = 3.25
local SHELF_TOP = 2.9
local FRIEND_TRIES = 4

-- The seller for players without friends. Clothes and hair are Roblox's own.
local DEFAULT_LOOK = { Shirt = 607785314, Pants = 382537569, HairAccessory = "376548738", Face = 144075659 }
local DEFAULT_SKIN = Color3.fromRGB(234, 184, 146)

-- Where the seller goes: hand target, and the spot to stand at.
-- X is along the counter, Z is toward the back.
local SPOTS = {
	Till = { Hand = Vector3.new(3.7, COUNTER_TOP + 0.85, -1.6), Stand = Vector3.new(3.4, 0, 1.0), Facing = -1 },
	Scale = { Hand = Vector3.new(-3.6, COUNTER_TOP + 1.35, -1.5), Stand = Vector3.new(-3.4, 0, 1.0), Facing = -1 },
	Shelf = { Hand = Vector3.new(0.6, SHELF_TOP + 0.5, 4), Stand = Vector3.new(0, 0, 2.1), Facing = 1 },
	Front = { Hand = Vector3.new(0, COUNTER_TOP + 0.2, -1.2), Stand = Vector3.new(0, 0, 0.7), Facing = -1 },
}

local function piecesOf(plot)
	local pieces = {}
	for _, object in ipairs(plot:GetDescendants()) do
		if object:IsA("BasePart") and string.sub(object.Name, 1, 6) == "booth_" then
			pieces[object.Name] = object
		end
	end
	return pieces
end

function SellBooth.Build(plot)
	local old = piecesOf(plot)
	local counter, pad, foot = old.booth_counter, old.booth_service_pad, old.booth_foot
	if not (counter and pad and foot) then
		warn("SellBooth needs booth_counter, booth_service_pad and booth_foot")
		return
	end
	local floor = foot.Position.Y - foot.Size.Y / 2
	local front = (pad.Position - counter.Position) * Vector3.new(1, 0, 1)
	front = front.Unit
	local origin = Vector3.new(counter.Position.X, floor, counter.Position.Z) + front * STEP_FORWARD
	local frame = CFrame.lookAlong(origin, front)

	local booth = Instance.new("Model")
	booth.Name = "SellBooth"
	booth:SetAttribute("Frame", frame)

	local function part(name, size, offset, color, material, shape)
		local object = Instance.new("Part")
		object.Name = name
		object.Size = size
		object.CFrame = frame * (typeof(offset) == "CFrame" and offset or CFrame.new(offset))
		object.Color = color
		object.Material = material or Enum.Material.SmoothPlastic
		object.Shape = shape or Enum.PartType.Block
		object.Anchored = true
		object.TopSurface = Enum.SurfaceType.Smooth
		object.BottomSurface = Enum.SurfaceType.Smooth
		object.Parent = booth
		return object
	end
	-- Pieces of the old booth were made for this direction, so they only move.
	local function reuse(source, offset, scale)
		local copy = source:Clone()
		for _, child in ipairs(copy:GetDescendants()) do
			if child:IsA("JointInstance") or child:IsA("WeldConstraint") then
				child:Destroy()
			end
		end
		copy.Name = "stand_" .. source.Name
		copy.Anchored = true
		copy.Size *= scale or 1
		copy.CFrame = CFrame.new(frame * offset) * source.CFrame.Rotation
		copy.Parent = booth
		return copy
	end

	-- Deck
	part("Deck", Vector3.new(13.4, DECK_TOP, 8.6), Vector3.new(0, DECK_TOP / 2, 0.7), DARK_WOOD, Enum.Material.WoodPlanks)
	part("DeckTrim", Vector3.new(13.7, 0.22, 0.3), Vector3.new(0, 0.3, -3.65), BRASS)

	-- Counter: a solid core with separate boards in front
	local bodyHeight = COUNTER_TOP - 0.35 - DECK_TOP
	local middle = DECK_TOP + bodyHeight / 2
	part("CounterCore", Vector3.new(11.8, bodyHeight, 2), Vector3.new(0, middle, -1.95), DARK_WOOD)
	for index = 1, 8 do
		local x = (index - 4.5) * 1.475
		part("CounterBoard", Vector3.new(1.4, bodyHeight - 0.1, 0.22), Vector3.new(x, middle, -3.02 - index % 2 * 0.05), index % 2 == 0 and WOOD or LIGHT_WOOD)
	end
	for _, side in ipairs({ -1, 1 }) do
		part("CounterSide", Vector3.new(0.22, bodyHeight - 0.1, 2), Vector3.new(side * 5.98, middle, -1.95), WOOD)
	end
	part("CounterFoot", Vector3.new(12.3, 0.35, 0.4), Vector3.new(0, DECK_TOP + 0.17, -3.12), NAVY)
	part("CounterBand", Vector3.new(12.3, 0.24, 0.34), Vector3.new(0, COUNTER_TOP - 0.62, -3.16), BRASS)
	-- FactoryVisuals aims the sold stones at this part.
	local top = part("booth_counter", Vector3.new(12.9, 0.35, 3), Vector3.new(0, COUNTER_TOP - 0.175, -2), LIGHT_WOOD)

	-- Posts and beams
	for _, side in ipairs({ -1, 1 }) do
		for _, post in ipairs({ { -3.05, 8.3 }, { 4.45, 9.5 } }) do
			part("PostFoot", Vector3.new(1.1, 0.7, 1.1), Vector3.new(side * 6.15, DECK_TOP + 0.35, post[1]), NAVY)
			part("Post", Vector3.new(0.65, post[2] - DECK_TOP, 0.65), Vector3.new(side * 6.15, (post[2] + DECK_TOP) / 2, post[1]), DARK_WOOD)
			part("PostCollar", Vector3.new(0.9, 0.3, 0.9), Vector3.new(side * 6.15, post[2] - 0.75, post[1]), BRASS)
		end
	end
	part("FrontBeam", Vector3.new(13.2, 0.45, 0.45), Vector3.new(0, 8.25, -3.05), DARK_WOOD)
	part("BackBeam", Vector3.new(13.2, 0.45, 0.45), Vector3.new(0, 9.45, 4.45), DARK_WOOD)

	-- Awning: striped cloth sloping to the front, with a scalloped edge
	local slope = math.atan2(1.2, 7.5)
	local awning = CFrame.new(0, 8.85 + 0.35, 0.1) * CFrame.Angles(-slope, 0, 0)
	local stripes, width, length = 9, 1.56, 10.4
	for index = 1, stripes do
		local x = (index - (stripes + 1) / 2) * width
		local color = index % 2 == 1 and YELLOW or CREAM
		part("Awning", Vector3.new(width, 0.22, length), awning * CFrame.new(x, index % 2 * 0.04, 0), color)
		local edge = awning * CFrame.new(x, 0, -length / 2 + 0.05)
		edge = CFrame.new(edge.Position)
		part("Valance", Vector3.new(width, 0.62, 0.2), edge * CFrame.new(0, -0.22, 0), color)
		part("Scallop", Vector3.new(0.2, width, width), edge * CFrame.new(0, -0.53, 0) * CFrame.Angles(0, math.rad(90), 0), color, nil, Enum.PartType.Cylinder)
	end

	-- Sign on the roof
	local sign = CFrame.new(0, 10.75, -3.3)
	for _, side in ipairs({ -1, 1 }) do
		part("SignLeg", Vector3.new(0.4, 2, 0.4), sign * CFrame.new(side * 3.2, -1.3, 0.2), DARK_WOOD)
		part("SignEdge", Vector3.new(0.35, 2.7, 0.6), sign * CFrame.new(side * 4.75, 0, 0), BRASS)
		part("SignRail", Vector3.new(9.85, 0.35, 0.6), sign * CFrame.new(0, side * 1.2, 0), BRASS)
	end
	local board = part("SignBoard", Vector3.new(9.2, 2.1, 0.35), sign, NAVY)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignText"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0.25
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = "STONE MARKET"
	label.TextSize = 62
	label.TextColor3 = YELLOW
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(18, 22, 44)
	stroke.Thickness = 4
	stroke.Parent = label

	-- Lanterns
	for _, side in ipairs({ -1, 1 }) do
		local lantern = CFrame.new(side * 4.4, 7.2, -3.05)
		part("LanternHook", Vector3.new(0.12, 0.7, 0.12), lantern * CFrame.new(0, 0.7, 0), NAVY)
		part("LanternCap", Vector3.new(0.75, 0.2, 0.75), lantern * CFrame.new(0, 0.42, 0), BRASS)
		part("LanternFoot", Vector3.new(0.6, 0.14, 0.6), lantern * CFrame.new(0, -0.42, 0), BRASS)
		local glass = part("LanternGlass", Vector3.new(0.5, 0.7, 0.5), lantern, GLOW, Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Color = GLOW
		light.Range = 13
		light.Brightness = 0.9
		light.Shadows = false
		light.Parent = glass
	end

	-- Cash register: keys on the seller's side, a display for the customer
	local till = CFrame.new(3.8, COUNTER_TOP, -2)
	part("TillDrawer", Vector3.new(1.9, 0.42, 1.5), till * CFrame.new(0, 0.21, 0), NAVY)
	part("TillHandle", Vector3.new(0.6, 0.1, 0.1), till * CFrame.new(0, 0.22, 0.78), BRASS)
	part("TillBody", Vector3.new(1.7, 0.6, 0.6), till * CFrame.new(0, 0.72, -0.4), BRASS)
	part("TillKeys", Vector3.new(1.5, 0.12, 0.95), till * CFrame.new(0, 0.66, 0.25) * CFrame.Angles(math.rad(28), 0, 0), BRASS)
	for row = 0, 2 do
		for column = -1, 1 do
			part("TillKey", Vector3.new(0.3, 0.1, 0.18), till * CFrame.new(0, 0.66, 0.25) * CFrame.Angles(math.rad(28), 0, 0) * CFrame.new(column * 0.42, 0.1, (row - 1) * 0.28), CREAM)
		end
	end
	part("TillNeck", Vector3.new(0.3, 0.4, 0.2), till * CFrame.new(0, 1.15, -0.4), DARK_WOOD)
	local display = part("TillDisplay", Vector3.new(1.6, 0.62, 0.24), till * CFrame.new(0, 1.6, -0.4), NAVY)
	local displayGui = Instance.new("SurfaceGui")
	displayGui.Name = "DisplayText"
	displayGui.Face = Enum.NormalId.Front
	displayGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	displayGui.PixelsPerStud = 100
	displayGui.LightInfluence = 0
	displayGui.Parent = display
	local displayLabel = Instance.new("TextLabel")
	displayLabel.Name = "Label"
	displayLabel.Size = UDim2.new(1, -16, 1, -10)
	displayLabel.Position = UDim2.fromOffset(8, 5)
	displayLabel.BackgroundTransparency = 1
	displayLabel.Font = Enum.Font.GothamBold
	displayLabel.Text = "OPEN"
	displayLabel.TextScaled = true
	displayLabel.TextColor3 = Color3.fromRGB(126, 255, 170)
	displayLabel.Parent = displayGui

	-- Scale and stones from the original booth
	local post, pan = old.booth_scale_post, old.booth_scale_pan
	local stock = old.booth_stock_stone
	if post and pan then
		reuse(post, Vector3.new(-3.7, COUNTER_TOP + post.Size.Y * 0.25, -2.1), 0.5)
		reuse(pan, Vector3.new(-3.7, COUNTER_TOP + post.Size.Y * 0.5 + 0.09, -2.1), 0.5)
	end
	-- Bell
	part("BellFoot", Vector3.new(0.12, 0.75, 0.75), CFrame.new(1.35, COUNTER_TOP + 0.06, -2.7) * CFrame.Angles(0, 0, math.rad(90)), NAVY, nil, Enum.PartType.Cylinder)
	part("Bell", Vector3.new(0.58, 0.58, 0.58), Vector3.new(1.35, COUNTER_TOP + 0.24, -2.7), BRASS, Enum.Material.Metal, Enum.PartType.Ball)

	-- Shelf at the back
	part("Shelf", Vector3.new(9.4, 0.25, 1.3), Vector3.new(0, SHELF_TOP - 0.125, 4.1), LIGHT_WOOD)
	part("ShelfLow", Vector3.new(9.4, 0.25, 1.3), Vector3.new(0, 1.3, 4.1), WOOD)
	for _, x in ipairs({ -4.55, 0, 4.55 }) do
		part("ShelfLeg", Vector3.new(0.3, SHELF_TOP - DECK_TOP, 1.1), Vector3.new(x, (SHELF_TOP + DECK_TOP) / 2 - 0.1, 4.1), DARK_WOOD)
	end
	if stock then
		for index, x in ipairs({ -3.8, -2.3, -0.9, 2, 3.6 }) do
			reuse(stock, Vector3.new(x, SHELF_TOP + stock.Size.Y * 0.5, 4 + index % 2 * 0.15), 1)
		end
		for _, x in ipairs({ -3, 1.4, 3 }) do
			reuse(stock, Vector3.new(x, 1.42 + stock.Size.Y * 0.5, 4.1), 1)
		end
		if pan then
			reuse(stock, Vector3.new(-3.7, COUNTER_TOP + post.Size.Y * 0.5 + 0.18 + stock.Size.Y * 0.4, -2.1), 0.8)
		end
	end

	-- A crate of stones next to the stand
	local crate = CFrame.new(8.3, 0, -1.6) * CFrame.Angles(0, math.rad(14), 0)
	part("CrateFloor", Vector3.new(2.3, 0.2, 2.3), crate * CFrame.new(0, 0.2, 0), DARK_WOOD)
	for turn = 0, 3 do
		local side = crate * CFrame.Angles(0, turn * math.pi / 2, 0)
		for _, height in ipairs({ 0.5, 1.2 }) do
			part("CrateBoard", Vector3.new(2.4, 0.55, 0.16), side * CFrame.new(0, height, -1.2), height > 1 and LIGHT_WOOD or WOOD)
		end
		part("CrateCorner", Vector3.new(0.3, 1.65, 0.3), side * CFrame.new(1.2, 0.82, -1.2), BRASS)
	end
	if stock then
		for index, spot in ipairs({ Vector3.new(-0.45, 1.1, -0.4), Vector3.new(0.5, 1.15, 0.3), Vector3.new(-0.3, 1.2, 0.5), Vector3.new(0.05, 1.6, 0.05) }) do
			local stone = reuse(stock, crate * spot, 1)
			stone.CFrame *= CFrame.Angles(0, index * 1.3, 0)
		end
	end

	for name, spot in pairs(SPOTS) do
		local hand = Instance.new("Attachment")
		hand.Name = name .. "Hand"
		hand.Parent = top
		hand.WorldPosition = frame * spot.Hand
		hand:SetAttribute("Stand", frame * CFrame.new(spot.Stand + Vector3.new(0, DECK_TOP, 0)) * CFrame.Angles(0, spot.Facing == 1 and math.pi or 0, 0))
	end

	-- MaterialService puts the glowing sell pad here.
	local sellSpot = part("SellSpot", Vector3.new(7.8, 0.12, 7.8), Vector3.new(0, 0.06, -PAD_DISTANCE), BRASS)
	sellSpot.CanCollide = false

	for _, piece in pairs(old) do
		piece:Destroy()
	end
	booth.Parent = plot
end

---------------------------------------------------------------------------
-- Seller
---------------------------------------------------------------------------

-- Up to 200 friends, in random order.
local function friendsOf(player)
	local list = {}
	local ok, pages = pcall(Players.GetFriendsAsync, Players, player.UserId)
	while ok and #list < 200 do
		for _, friend in ipairs(pages:GetCurrentPage()) do
			table.insert(list, { Id = friend.Id, Name = friend.DisplayName or friend.Username })
		end
		if pages.IsFinished then
			break
		end
		ok = pcall(pages.AdvanceToNextPageAsync, pages)
	end
	Random.new():Shuffle(list)
	return list
end

local function createCharacter(getDescription)
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(getDescription(), Enum.HumanoidRigType.R15)
	end)
	return ok and model or nil
end

local function defaultDescription()
	local description = Instance.new("HumanoidDescription")
	for property, value in pairs(DEFAULT_LOOK) do
		description[property] = value
	end
	for _, limb in ipairs({ "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }) do
		description[limb .. "Color"] = DEFAULT_SKIN
	end
	return description
end

-- Yields while the avatar loads.
function SellBooth.Hire(plot, owner)
	local booth = plot:FindFirstChild("SellBooth")
	local counter = booth and booth:FindFirstChild("booth_counter")
	if not counter then
		return
	end
	local model, name
	for index, friend in ipairs(friendsOf(owner)) do
		if index > FRIEND_TRIES then
			break
		end
		name = friend.Name
		model = createCharacter(function()
			return Players:GetHumanoidDescriptionFromUserId(friend.Id)
		end)
		if model then
			break
		end
	end
	if not model then
		model, name = createCharacter(defaultDescription), "Seller"
	end
	if not model or not plot.Parent then
		return -- the owner left, or avatars are unavailable
	end

	model.Name = "Seller"
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	for _, object in ipairs(model:GetDescendants()) do
		if object:IsA("LuaSourceContainer") then
			object:Destroy()
		elseif object:IsA("BasePart") then
			object.CanCollide = false
			object.CanTouch = false
			object.CanQuery = false
		end
	end
	if not humanoid:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = humanoid
	end
	humanoid.EvaluateStateMachine = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	root.Anchored = true
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("SellerName", name)
	model:SetAttribute("RootHeight", humanoid.HipHeight + root.Size.Y / 2)
	model:PivotTo(counter.FrontHand:GetAttribute("Stand") + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0))
	model.Parent = booth
end

return SellBooth
