-- The market stand where refined stones are sold, and the seller behind it.
--
-- The seller looks like a random friend of the lot's owner, or a default
-- avatar if they have none. The server only
-- builds the stand and the character; SellerMotion on each client moves it.

local Players = game:GetService("Players")

local PlazaModels = require(script.Parent.PlazaModels)

local SellBooth = {}

local BRASS = Color3.fromRGB(214, 156, 58)
local NAVY = Color3.fromRGB(26, 32, 54)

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

	local function part(name, size, offset, color)
		local object = Instance.new("Part")
		object.Name = name
		object.Size = size
		object.CFrame = frame * CFrame.new(offset)
		object.Color = color
		object.Material = Enum.Material.SmoothPlastic
		object.Anchored = true
		object.TopSurface = Enum.SurfaceType.Smooth
		object.BottomSurface = Enum.SurfaceType.Smooth
		object.Parent = booth
		return object
	end
	PlazaModels.Place(booth, "Stand", frame)
	-- FactoryVisuals aims the sold stones at this part.
	local top = part("booth_counter", Vector3.new(12.9, 0.35, 3), Vector3.new(0, COUNTER_TOP - 0.175, -2), NAVY)
	top.Transparency = 1
	top.CastShadow = false

	-- The display in the frame of the cash register, for the customer
	local display = part("TillDisplay", Vector3.new(1.6, 0.62, 0.24), Vector3.new(3.8, COUNTER_TOP + 2.1, -2.4), NAVY)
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
