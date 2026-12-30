-- Shows Material Stones moving through every factory: down the Extractor chute,
-- along the belts, stacking in the bins, carried in a crate, poured into the
-- Refinery and sold at the booth.
--
-- The server (MaterialService) only publishes what exists, as attributes:
--   lot "PileStones", "RefinedStones"   "<number of first stone>:<stones>"
--   player "CarriedRaw", "CarriedRefined"   "<stones>"
--   (a stone is a code of seven characters, see Shared/StoneRecipe)
--   player "LastSale"   Credits from the latest sale
-- This script compares them with what it is showing and animates the change.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local StoneRecipe = require(ReplicatedStorage.Shared.StoneRecipe)
local LotSpace = require(ReplicatedStorage.Shared.LotSpace)
local Format = require(script.Parent:WaitForChild("UI"):WaitForChild("Format"))
local MoneyCounter = require(script.Parent.UI:WaitForChild("MoneyCounter"))

local GOLD = Config.MaterialStones.Gold.Color
local WOOD = Color3.fromRGB(134, 88, 48)
local DARK_WOOD = Color3.fromRGB(98, 62, 34)
local BRASS = Color3.fromRGB(196, 144, 60)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

local CRATE_OFFSET = CFrame.new(0, -0.3, -1.6) -- from the HumanoidRootPart
local CRATE_ON_GROUND = CFrame.new(0, -2.5, -2.5)
local LIFT_SECONDS = 0.55
local CRATE_STONE = 0.72 -- size of a stone inside the crate
local CRATE_MAX_SHOWN = 18
local FLYING_MAX = 14 -- more stones at once look the same
local BIN_STONE = 1.75 -- size of a stone on the belts and in the bins
local BIN_SHOWN = 36 -- a fuller bin looks the same, so the pile never towers
local BIN_SHELF = 1.5 -- the pile rests this high above the bin floor, so it shows
local HOP_SECONDS = 0.45
local HOP_GAP = 0.07

local folder = Instance.new("Folder")
folder.Name = "FactoryVisuals"
folder.Parent = workspace

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------

local function puff(position, texture, color, count, size, speed)
	local holder = Instance.new("Attachment")
	holder.WorldPosition = position
	holder.Parent = workspace.Terrain
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = texture
	emitter.Color = ColorSequence.new(color)
	emitter.Size = NumberSequence.new(size, texture == SMOKE and size * 2 or 0)
	emitter.Transparency = NumberSequence.new(texture == SMOKE and 0.55 or 0, 1)
	emitter.LightEmission = texture == SMOKE and 0 or 1
	emitter.Lifetime = NumberRange.new(0.5, 1.1)
	emitter.Speed = NumberRange.new(speed * 0.4, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, texture == SMOKE and 2 or -14, 0)
	emitter.Drag = 2
	emitter.Parent = holder
	emitter:Emit(count)
	task.delay(2, function()
		holder:Destroy()
	end)
end

local function newPart(size, color, material)
	local part = Instance.new("Part")
	part.Size = size
	part.Color = color
	part.Material = material
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- "12:<stone><stone>" -> 12, { stone, stone }
local function readPile(value)
	local first, stones = string.match(value or "", "^(%d+):(.*)$")
	return tonumber(first) or 1, StoneRecipe.Split(stones or "")
end

-- How many stones a text holds.
local function countOf(text)
	return #(text or "") // StoneRecipe.Size
end

---------------------------------------------------------------------------
-- Movers: parts travelling through a list of points, updated every frame
---------------------------------------------------------------------------

local movers = {}

-- points: { { Position = Vector3 or function, Seconds = n, Arc = height }, ... }
-- The first point is the start. Each part rolls while it moves.
local function travel(part, points, options)
	options = options or {}
	local mover = {
		Part = part, Points = points, Index = 2, Elapsed = -(options.Delay or 0),
		Roll = options.Roll or 0, Rest = options.Rest, Done = options.Done,
		FromSize = part.Size, ToSize = options.Size, Total = 0, Spent = 0,
	}
	for index = 2, #points do
		mover.Total += points[index].Seconds
	end
	table.insert(movers, mover)
	return mover
end

local function resolve(position)
	if type(position) == "function" then
		return position()
	end
	return position
end

local movedParts, movedFrames = {}, {}
RunService.RenderStepped:Connect(function(dt)
	table.clear(movedParts)
	table.clear(movedFrames)
	for index = #movers, 1, -1 do
		local mover = movers[index]
		local part = mover.Part
		if not part.Parent then
			table.remove(movers, index)
			continue
		end
		mover.Elapsed += dt
		if mover.Elapsed < 0 then
			continue
		end
		mover.Spent += dt
		local point = mover.Points[mover.Index]
		while point and mover.Elapsed >= point.Seconds do
			mover.Elapsed -= point.Seconds
			mover.Index += 1
			point = mover.Points[mover.Index]
		end
		if not point then
			table.remove(movers, index)
			if mover.Rest then
				part.CFrame = mover.Rest
			end
			if mover.Done then
				mover.Done(part)
			end
			continue
		end
		local alpha = mover.Elapsed / point.Seconds
		local from = resolve(mover.Points[mover.Index - 1].Position)
		local to = resolve(point.Position)
		if from and to then
			local position = from:Lerp(to, alpha)
			if point.Arc then
				position += Vector3.new(0, point.Arc * 4 * alpha * (1 - alpha), 0)
			end
			table.insert(movedParts, part)
			table.insert(movedFrames, CFrame.new(position) * CFrame.Angles(mover.Spent * mover.Roll * 0.6, mover.Spent * 0.8 * math.sign(mover.Roll), mover.Spent * mover.Roll))
		end
		-- A new size every frame is expensive; three steps look the same.
		if mover.ToSize then
			local step = math.min(3, math.floor(mover.Spent / mover.Total * 3) + 1)
			if step ~= mover.SizeStep then
				if not mover.SizeStep then
					part:ClearAllChildren() -- small stones are only a body
				end
				mover.SizeStep = step
				part.Size = mover.FromSize:Lerp(mover.ToSize, step / 3)
			end
		end
	end
	if #movedParts > 0 then
		workspace:BulkMoveTo(movedParts, movedFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

---------------------------------------------------------------------------
-- Crates
---------------------------------------------------------------------------

local lots = {} -- [lot] = visuals
local carriers = {} -- [player] = crate state

local function crateSlot(index)
	local layer = math.floor((index - 1) / 6)
	local spot = (index - 1) % 6
	return CFrame.new((spot % 3 - 1) * 0.74, -0.32 + layer * 0.56, (math.floor(spot / 3) - 0.5) * 0.76)
		* CFrame.Angles(index * 1.3, index * 2.1, index * 0.7)
end

-- Raw chunks and cut stones, three shapes each: a Body, an Accent (cracks or
-- beads) and, on cut stones, a brass Setting. Each is one stud long.
local shapes = ReplicatedStorage:WaitForChild("StoneShapes")

-- Stones made of the same ores share a shape. The better the ore, the richer
-- the cut.
local function shapeOf(stone, refined, tier)
	if refined then
		return shapes["Refined" .. (tier >= 8 and 3 or tier >= 4 and 2 or 1)]
	end
	local sum = 0
	for index = 1, #stone do
		sum += string.byte(stone, index)
	end
	return shapes["Raw" .. sum % 3 + 1]
end

-- The other pieces of the shape hang on the body by welds.
local function addPieces(part, shape, size, accent)
	for _, name in ipairs({ "Accent", "Setting" }) do
		local source = shape:FindFirstChild(name)
		if source then
			local piece = source:Clone()
			piece.Size *= size
			piece.CFrame = part.CFrame * CFrame.new(shape.Body.CFrame:PointToObjectSpace(source.Position) * size)
			if name == "Accent" then
				piece.Color = accent
			end
			piece.CastShadow = false
			piece.Massless = true
			piece.Anchored = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = part, piece
			weld.Parent = piece
			piece.Parent = part
		end
	end
end

-- One light and one sparkle for a whole bin or crate, in the color of its best
-- stone. A light on every stone made the game stutter.
local function newShine(part)
	local light = Instance.new("PointLight")
	light.Range = 11
	light.Enabled = false
	light.Parent = part
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = SPARKLE
	sparkle.LightEmission = 1
	sparkle.Rate = 9
	sparkle.Lifetime = NumberRange.new(0.4, 0.9)
	sparkle.Speed = NumberRange.new(0.5, 1.5)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Size = NumberSequence.new(0.35, 0)
	sparkle.Enabled = false
	sparkle.Parent = part
	local shown
	return function(stones)
		local best
		for _, stone in ipairs(stones) do
			local recipe = StoneRecipe.Read(stone)
			if (recipe.Material.Id ~= "Basic" or recipe.Tier >= 3) and (not best or recipe.Value > best.Value) then
				best = recipe
			end
		end
		if best ~= shown then
			shown = best
			light.Enabled, sparkle.Enabled = best ~= nil, best ~= nil
			if best then
				local color = best.Material.Id ~= "Basic" and best.Material.Color or best.Accent
				light.Color = color
				light.Brightness = math.min(1.6, 0.8 + best.Tier * 0.1)
				sparkle.Color = ColorSequence.new(best.Accent or color)
			end
		end
	end
end

local originals, originalCount = {}, 0

local function buildStone(stone, refined, size, pieces)
	local recipe = StoneRecipe.Read(stone)
	local shape = shapeOf(stone, refined, recipe.Tier)
	local part = shape.Body:Clone()
	part.Size *= size
	local basic = recipe.Material.Id == "Basic"
	part.Color = recipe.Color or recipe.Material.Color
	part.Material = refined and basic and Enum.Material.Glass or recipe.Surface or recipe.Material.Material
	part.Reflectance = recipe.Material.Id == "Star" and 0 or refined and 0.12 or 0.04
	if pieces then
		addPieces(part, shape, size, recipe.Accent or part.Color:Lerp(Color3.new(1, 1, 1), 0.4))
	end
	part.Name = refined and "RefinedStone" or "RawStone"
	part.CastShadow = size >= BIN_STONE
	part.Anchored = true
	return part
end

-- size: only for the crate, whose small stones are only a body.
local function stonePart(stone, refined, size)
	local pieces = not size and (Players.LocalPlayer:GetAttribute("Quality") or 3) > 1
	local key = stone .. (refined and "r" or "") .. (size or "") .. (pieces and "p" or "")
	if not originals[key] then
		if originalCount > 150 then
			originals, originalCount = {}, 0
		end
		originals[key] = buildStone(stone, refined, size or BIN_STONE, pieces)
		originalCount += 1
	end
	local part = originals[key]:Clone()
	part.Parent = folder
	return part
end

-- Hands reach for the crate's grips; works with old and new avatar joints.
local function holdWithHands(carrier, base)
	local character = carrier.Player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end
	for _, side in ipairs({ "Left", "Right" }) do
		local upper, hand = character:FindFirstChild(side .. "UpperArm"), character:FindFirstChild(side .. "Hand")
		if upper and hand then
			local grip = Instance.new("Attachment")
			grip.Name = side .. "Grip"
			grip.Position = Vector3.new(side == "Left" and -1.32 or 1.32, -0.3, 0.15)
			grip.Parent = base
			local ik = Instance.new("IKControl")
			ik.Name = "Crate" .. side
			ik.Type = Enum.IKControlType.Position
			ik.ChainRoot = upper
			ik.EndEffector = hand
			ik.Target = grip
			ik.SmoothTime = 0.04
			ik.Priority = 10
			ik.Parent = humanoid
			table.insert(carrier.Hands, ik)
		end
	end
end

local function removeCrate(carrier)
	if carrier.Crate then
		carrier.Crate:Destroy()
		carrier.Crate = nil
		carrier.Base = nil
	end
	for _, ik in ipairs(carrier.Hands or {}) do
		ik:Destroy()
	end
	carrier.Hands = {}
	carrier.Slots = {}
	carrier.Holder = nil
	carrier.PourUntil = nil
end

-- Old R6 avatars have no hands to place, so their arms are simply raised.
local function raiseR6Arms(character)
	local torso = character:FindFirstChild("Torso")
	local right = torso and torso:FindFirstChild("Right Shoulder")
	local left = torso and torso:FindFirstChild("Left Shoulder")
	if right and left then
		right.Transform = CFrame.Angles(0, 0, math.rad(80))
		left.Transform = CFrame.Angles(0, 0, math.rad(-80))
	end
end

-- Moves the crate: lifting, bobbing with each step, dipping when a stone lands
-- and tipping while it pours.
local function animateCrate(carrier, dt)
	local character = carrier.Player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or not carrier.Root.Parent then
		return
	end
	local now = os.clock()
	local lift = math.min(1, (now - carrier.LiftedAt) / LIFT_SECONDS)
	local eased = TweenService:GetValue(lift, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

	local velocity = carrier.Root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude / 16
	carrier.Walk += (math.min(speed, 1.4) - carrier.Walk) * math.min(1, dt * 10)
	carrier.Step += dt * (2 + carrier.Walk * 10)
	local walk = carrier.Walk

	-- A small spring for the weight of landing stones.
	carrier.DipSpeed += (-carrier.Dip * 160 - carrier.DipSpeed * 14) * dt
	carrier.Dip += carrier.DipSpeed * dt

	local pouring = carrier.PourUntil and now < carrier.PourUntil
	carrier.Tip += ((pouring and 1 or 0) - carrier.Tip) * math.min(1, dt * 9)

	local bob = math.sin(carrier.Step * 2) * (0.025 + walk * 0.1)
	local sway = math.sin(carrier.Step)
	local pose = CRATE_ON_GROUND:Lerp(CRATE_OFFSET, eased)
		* CFrame.new(sway * walk * 0.06, bob + carrier.Dip + carrier.Tip * 0.45, -carrier.Tip * 0.25 - walk * 0.45)
		* CFrame.Angles(math.rad(3 * walk + bob * 18 - carrier.Tip * 38), 0, math.rad(sway * walk * 3.5))
	carrier.BaseWeld.C0 = pose
	if humanoid.RigType == Enum.HumanoidRigType.R6 then
		raiseR6Arms(character)
	end
	if carrier.PourUntil and now >= carrier.PourUntil then
		puff(carrier.Base.Position, SMOKE, WOOD, 6, 0.8, 4)
		removeCrate(carrier)
	end
end

RunService.Stepped:Connect(function(_, dt)
	for _, carrier in pairs(carriers) do
		if carrier.Crate then
			animateCrate(carrier, dt)
		end
	end
end)

-- Boards and stones hang on "Holder", which follows the part on the character.
-- Hanging all of them on the character itself made it one body of a hundred
-- pieces, which slowed everything down.
RunService.PreRender:Connect(function()
	for _, carrier in pairs(carriers) do
		if carrier.Base and carrier.Base.Parent and carrier.Holder then
			carrier.Holder.CFrame = carrier.Base.CFrame
		end
	end
end)

local function weldTo(part, root, offset)
	part.Anchored = false
	part.Massless = true
	part.CFrame = root.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = part
	weld.C0 = offset
	weld.Parent = part
end

local function ensureCrate(carrier)
	local character = carrier.Player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	if carrier.Crate and carrier.Root == root then
		return carrier.Base
	end
	removeCrate(carrier)
	local crate = Instance.new("Folder")
	crate.Name = "StoneCrate"
	-- Only this invisible part hangs on the character; the rest follows it.
	local base = newPart(Vector3.one * 0.2, WOOD, Enum.Material.Wood)
	base.Name = "Base"
	base.Transparency = 1
	weldTo(base, root, CRATE_ON_GROUND)
	base.Parent = crate
	local holder = newPart(Vector3.one * 0.2, WOOD, Enum.Material.Wood)
	holder.Name = "Holder"
	holder.Transparency = 1
	holder.Anchored = true
	holder.CFrame = base.CFrame
	holder.Parent = crate
	carrier.Holder = holder
	local function piece(size, offset, color, material)
		local part = newPart(size, color, material)
		weldTo(part, holder, CFrame.new(offset))
		part.Parent = crate
	end
	piece(Vector3.new(2.5, 0.16, 1.8), Vector3.new(0, -0.75, 0), DARK_WOOD, Enum.Material.WoodPlanks)
	for _, side in ipairs({ -1, 1 }) do
		for _, height in ipairs({ -0.48, 0 }) do
			piece(Vector3.new(2.5, 0.38, 0.14), Vector3.new(0, height, side * 0.88), WOOD, Enum.Material.Wood)
			piece(Vector3.new(0.14, 0.38, 1.8), Vector3.new(side * 1.2, height, 0), WOOD, Enum.Material.Wood)
		end
		for _, edge in ipairs({ -1, 1 }) do
			piece(Vector3.new(0.24, 1.1, 0.24), Vector3.new(side * 1.2, -0.25, edge * 0.88), BRASS, Enum.Material.Metal)
		end
	end
	local label = Instance.new("BillboardGui")
	label.Name = "Count"
	label.Size = UDim2.fromOffset(90, 30)
	label.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	label.Adornee = base
	label.AlwaysOnTop = true
	label.MaxDistance = 60
	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.TextSize = 20
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Parent = label
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(10, 14, 26)
	stroke.Thickness = 2
	stroke.Parent = text
	label.Parent = crate
	crate.Parent = folder
	carrier.Crate = crate
	carrier.Root = root
	carrier.Base = base
	carrier.BaseWeld = base.Weld
	carrier.Slots = {}
	carrier.Shine = newShine(base)
	carrier.LiftedAt = os.clock()
	carrier.Walk, carrier.Step, carrier.Dip, carrier.DipSpeed, carrier.Tip = 0, 0, 0, 0, 0
	holdWithHands(carrier, base)
	return base
end

-- Fills the crate with `contents`. The last `arriving` stones stay hidden until
-- their flight lands.
local function fillCrate(carrier, contents, arriving)
	carrier.Version = (carrier.Version or 0) + 1
	local version = carrier.Version
	if #contents == 0 then
		for _, slot in ipairs(carrier.Slots) do
			slot.Part:Destroy()
		end
		carrier.Slots = {}
		-- An emptied crate stays until it has finished pouring.
		if not carrier.PourUntil then
			removeCrate(carrier)
		elseif carrier.Crate then
			carrier.Crate.Count.Enabled = false
		end
		return
	end
	carrier.PourUntil = nil
	local base = ensureCrate(carrier)
	if not base then
		return
	end
	carrier.Crate.Count.Enabled = true
	carrier.Crate.Count.Text.Text = "x" .. #contents
	local shown = math.min(#contents, CRATE_MAX_SHOWN)
	local all = {}
	for index, item in ipairs(contents) do
		all[index] = item.Stone
	end
	carrier.Shine(all)
	for index = 1, shown do
		local item = contents[index]
		local key = item.Stone .. (item.Refined and "r" or "")
		local slot = carrier.Slots[index]
		if not slot or slot.Key ~= key then
			if slot then
				slot.Part:Destroy()
			end
			local part = stonePart(item.Stone, item.Refined, CRATE_STONE)
			weldTo(part, carrier.Holder, crateSlot(index))
			part.Parent = carrier.Crate
			carrier.Slots[index] = { Part = part, Key = key }
			local wait = index - (#contents - arriving)
			if wait > 0 then
				part.Transparency = 1
				task.delay(HOP_SECONDS + (wait - 1) * HOP_GAP, function()
					part.Transparency = 0
					if carrier.Version == version and carrier.Crate then
						carrier.DipSpeed -= 1.6
					end
				end)
			end
		end
	end
	for index = #carrier.Slots, shown + 1, -1 do
		carrier.Slots[index].Part:Destroy()
		carrier.Slots[index] = nil
	end
end

local function cratePosition(player, index)
	return function()
		local slot = crateSlot(math.min(index, CRATE_MAX_SHOWN))
		local carrier = carriers[player]
		if carrier and carrier.Base and carrier.Base.Parent then
			return (carrier.Base.CFrame * slot).Position
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		return root and (root.CFrame * CRATE_OFFSET * slot).Position
	end
end

---------------------------------------------------------------------------
-- Lots
---------------------------------------------------------------------------

-- bin: the middle of the bin, turned like its lot.
local function binSlot(bin, index, refined)
	index = math.min(index, BIN_SHOWN)
	local columns, rows = 3, refined and 3 or 2
	local perLayer = columns * rows
	local layer = math.floor((index - 1) / perLayer)
	local spot = (index - 1) % perLayer
	local spacingZ = refined and 1.6 or 2
	local offset = Vector3.new(
		(spot % columns - 1) * 1.75,
		BIN_SHELF + (refined and 0.5 or 0.75) + layer * (refined and 0.72 or 1.2),
		(math.floor(spot / columns) - (rows - 1) / 2) * spacingZ
	)
	local turn = refined and CFrame.Angles(0, (index * 0.9) % 0.5 - 0.25, 0) or CFrame.Angles(0, index * 1.9, 0)
	return bin * CFrame.new(offset) * turn
end

-- Moves stones that are still in the bin down into the free places.
local function settle(pile, bin, refined)
	for place, item in ipairs(pile.Items) do
		if item.Landed and item.Place ~= place then
			item.Place = place
			TweenService:Create(item.Part, TweenInfo.new(0.25, Enum.EasingStyle.Bounce), { CFrame = binSlot(bin, place, refined) }):Play()
		end
	end
end

local function setupLot(lot)
	if lots[lot] then
		return
	end
	local function find(name)
		local deadline = os.clock() + 40
		local part = lot:FindFirstChild(name, true)
		while not part and os.clock() < deadline and lot.Parent do
			task.wait(0.5)
			part = lot:FindFirstChild(name, true)
		end
		return part
	end
	local extractor, refinery = LotSpace.OfMachine(lot, "Extractor"), LotSpace.OfMachine(lot, "Refinery")
	local extras = {} -- pieces that belong to this lot but live in the folder
	local parts = {}
	for key, name in pairs({
		BinChute = "bin_chute", BinLip = "bin_chute_lip", InBelt = "conv_deck", InDrop = "conveyor_in_drop_plate", RawBin = "ore_pickup_floor",
		Funnel = "intake_funnel", Port = "output_port_mouth", OutLip = "output_chute_lip", OutBelt = "conveyor_out_belt", OutDrop = "conveyor_out_drop_plate",
		RefinedBin = "refined_pickup_floor", RawLid = "ore_pickup_rim", RefinedLid = "refined_pickup_rim", Counter = "booth_counter",
	}) do
		parts[key] = find(name)
		if not parts[key] then
			warn("Factory visuals need", name, "in", lot.Name)
			return
		end
	end

	-- The bins come with fixed decoration stones; the real ones replace them.
	for _, prefix in ipairs({ "ore_pickup_raw_ore", "refined_pickup_refined_stone" }) do
		for _, child in ipairs(lot:GetDescendants()) do
			if child:IsA("BasePart") and string.sub(child.Name, 1, #prefix) == prefix then
				child.Transparency = 1
			end
		end
	end

	-- Open the bins and give each a wooden shelf for the pile.
	for _, pair in ipairs({ { parts.RawLid, parts.RawBin, extractor }, { parts.RefinedLid, parts.RefinedBin, refinery } }) do
		pair[1].Transparency = 1
		local shelf = newPart(Vector3.new(6.1, 0.25, 5.9), DARK_WOOD, Enum.Material.WoodPlanks)
		shelf.Name = "BinShelf"
		shelf.Anchored = true
		shelf.CFrame = pair[3].Rotation + pair[2].Position + Vector3.new(0, BIN_SHELF - 0.1, 0)
		shelf.Parent = folder
		table.insert(extras, shelf)
	end

	-- Routes are laid out in the straight row the machines were modeled in, and
	-- go to where the machine stands at the end.
	local space = extractor
	local function at(part)
		return space:PointToObjectSpace(part.Position)
	end
	local function top(part, x)
		return at(part) + Vector3.new((x or 0) * part.Size.X / 2, part.Size.Y / 2, 0)
	end
	local radius = BIN_STONE * 0.45
	local up = Vector3.new(0, radius, 0)
	-- Belts run toward -X in the lot model.
	local rawRoute = {
		{ Position = at(parts.BinChute) + Vector3.new(parts.BinChute.Size.X * 0.42, parts.BinChute.Size.Y * 0.42 + radius, 0) },
		{ Position = at(parts.BinLip) + up + Vector3.new(0, 0.3, 0), Seconds = 0.7 },
		{ Position = top(parts.InBelt, 0.85) + up, Seconds = 0.25 },
		{ Position = top(parts.InBelt, -0.9) + up }, -- timed below, at belt speed
		{ Position = top(parts.InDrop, -0.95) + up, Seconds = 0.4 },
	}
	rawRoute[4].Seconds = (rawRoute[4].Position - rawRoute[3].Position).Magnitude / Config.BeltSpeed.Raw
	space = refinery
	local refinedUp = Vector3.new(0, 0.4, 0)
	local refinedRoute = {
		{ Position = at(parts.Port) },
		{ Position = at(parts.OutLip) + Vector3.new(0, 0.7, 0), Seconds = 0.6 },
		{ Position = Vector3.new(at(parts.OutLip).X - 1.6, top(parts.OutBelt).Y, at(parts.OutBelt).Z) + refinedUp, Seconds = 0.25 },
		{ Position = top(parts.OutBelt, -0.96) + refinedUp },
		{ Position = top(parts.OutDrop, -0.95) + refinedUp, Seconds = 0.35 },
	}

	refinedRoute[4].Seconds = (refinedRoute[4].Position - refinedRoute[3].Position).Magnitude / Config.BeltSpeed.Refined
	for route, machine in pairs({ [rawRoute] = extractor, [refinedRoute] = refinery }) do
		for _, point in ipairs(route) do
			point.Position = machine * point.Position
		end
	end

	local visuals = {
		Lot = lot,
		Funnel = parts.Funnel.Position + Vector3.new(0, parts.Funnel.Size.Y / 2, 0),
		Booth = parts.Counter.Position + Vector3.new(0, 1.2, 0),
		RawBin = extractor.Rotation + parts.RawBin.Position,
		RefinedBin = refinery.Rotation + parts.RefinedBin.Position,
	}
	lots[lot] = visuals

	local function owner()
		local id = lot:GetAttribute("OwnerUserId")
		return id and Players:GetPlayerByUserId(id)
	end

	local function watchPile(attribute, route, bin, refined)
		local pile = { Items = {}, Next = nil }
		local middle = newPart(Vector3.new(4, 1, 4), WOOD, Enum.Material.Wood)
		middle.Transparency = 1
		middle.Anchored = true
		middle.Position = bin.Position + Vector3.new(0, 3.4, 0)
		middle.Parent = folder
		table.insert(extras, middle)
		local shine = newShine(middle)
		local function update()
			local first, stones = readPile(lot:GetAttribute(attribute))
			local fresh = pile.Next == nil
			pile.Next = pile.Next or first

			-- Picked up: hop into the owner's crate.
			local taken = {}
			while pile.Items[1] and pile.Items[1].Number < first do
				table.insert(taken, table.remove(pile.Items, 1))
			end
			local player = owner()
			local carried = player and countOf(player:GetAttribute(refined and "CarriedRefined" or "CarriedRaw")) or 0
			local before = refined and player and countOf(player:GetAttribute("CarriedRaw")) or 0
			for index, item in ipairs(taken) do
				local part = item.Part
				item.Landed = false
				-- The stone shrinks into the crate; its chips would keep their size.
				for _, chip in ipairs(part:GetChildren()) do
					if chip:IsA("BasePart") then
						chip:Destroy()
					end
				end
				if player and index <= FLYING_MAX then
					local target = cratePosition(player, before + carried - #taken + index)
					travel(part, {
						{ Position = part.Position },
						{ Position = target, Seconds = HOP_SECONDS, Arc = 2.2 },
					}, {
						Delay = (index - 1) * HOP_GAP, Roll = 7, Size = part.Size * (CRATE_STONE / math.max(part.Size.X, part.Size.Y, part.Size.Z)),
						Done = function(done) done:Destroy() end,
					})
				else
					part:Destroy()
				end
			end
			if #taken > 0 then
				Sounds.At(bin.Position, "CrateLift")
			end

			-- New stones travel to their place at the end of the pile.
			for offset, stone in ipairs(stones) do
				local number = first + offset - 1
				if number >= pile.Next then
					pile.Next = number + 1
					local item = { Number = number, Part = stonePart(stone, refined) }
					table.insert(pile.Items, item)
					item.Place = #pile.Items
					local function land()
						if item.Part.Parent and table.find(pile.Items, item) then
							item.Landed = true
							local place = table.find(pile.Items, item)
							item.Place = place
							item.Part.CFrame = binSlot(bin, place, refined)
							if not fresh then
								puff(item.Part.Position, SMOKE, Color3.fromRGB(150, 145, 140), 4, 0.7, 4)
								Sounds.At(item.Part.Position, "Rock", 0.5, refined and 1.5 or 1)
							end
						end
					end
					if fresh then
						land()
					else
						if refined then
							puff(route[1].Position, SMOKE, Color3.new(1, 1, 1), 8, 1, 5)
							puff(route[1].Position, SPARKLE, StoneRecipe.Read(stone).Accent or Color3.fromRGB(255, 180, 90), 8, 0.4, 9)
						end
						local points = table.clone(route)
						table.insert(points, { Position = function()
							return binSlot(bin, table.find(pile.Items, item) or item.Place, refined).Position
						end, Seconds = 0.35, Arc = 0.6 })
						travel(item.Part, points, { Roll = refined and 0 or 3.5, Done = land })
					end
				end
			end
			settle(pile, bin, refined)
			shine(stones)
		end
		lot:GetAttributeChangedSignal(attribute):Connect(update)
		update()
		return pile
	end

	visuals.Piles = {
		watchPile("PileStones", rawRoute, visuals.RawBin, false),
		watchPile("RefinedStones", refinedRoute, visuals.RefinedBin, true),
	}
	lot.Destroying:Connect(function()
		for _, piece in ipairs(extras) do
			piece:Destroy()
		end
		for _, pile in ipairs(visuals.Piles) do
			for _, item in ipairs(pile.Items) do
				item.Part:Destroy()
			end
		end
		lots[lot] = nil
	end)
end

---------------------------------------------------------------------------
-- Players
---------------------------------------------------------------------------

local function lotOf(player)
	for lot, visuals in pairs(lots) do
		if lot:GetAttribute("OwnerUserId") == player.UserId then
			return visuals
		end
	end
	return nil
end

-- Bigger sales get bigger numbers: 0 for a handful of Credits, 1 for millions.
local function saleSize(amount)
	return math.clamp((math.log10(math.max(1, amount)) - 2) / 5, 0, 1)
end

local function saleText(position, amount)
	local big = saleSize(amount)
	local holder = newPart(Vector3.one * 0.2, Color3.new(), Enum.Material.SmoothPlastic)
	holder.Transparency = 1
	holder.Anchored = true
	holder.Position = position + Vector3.new(0, 1.5, 0)
	holder.Parent = folder
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(420, 80)
	gui.AlwaysOnTop = true
	gui.Parent = holder
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.TextSize = 28 + 20 * big
	text.TextColor3 = GOLD
	text.Text = "+" .. Format.Credits(amount) .. " Credits"
	text.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(10, 14, 26)
	stroke.Thickness = 2.5
	stroke.Parent = text
	if not GuiService.ReducedMotionEnabled then
		local grow = Instance.new("UIScale")
		grow.Scale = 0.4
		grow.Parent = text
		TweenService:Create(grow, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	local hold = 1.2 + 0.6 * big
	TweenService:Create(holder, TweenInfo.new(hold + 0.4, Enum.EasingStyle.Quad), { Position = holder.Position + Vector3.new(0, 4, 0) }):Play()
	local fade = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, hold)
	TweenService:Create(text, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
	task.delay(hold + 0.6, function()
		holder:Destroy()
	end)
end

local COINS = { 6, 11, 16 } -- most coins in one sale, by graphics quality
local COIN_GAP = 0.05

-- Coins hop out of the stand and stream to the seller. For the local player
-- each one then flies on to the money counter with its share of the sale.
local function coinStream(player, from, amount, sold)
	local mine = player == Players.LocalPlayer
	local quality = Players.LocalPlayer:GetAttribute("Quality") or 3
	local count = math.min(COINS[quality] or 16, 4 + math.floor(sold / 2) + math.floor(saleSize(amount) * 8))
	if not mine then
		count = math.ceil(count / 2)
	end
	local last = from
	-- The seller may walk on, respawn or leave meanwhile.
	local function chest()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		last = root and root.Position or last
		return last
	end
	for index = 1, count do
		local coin = newPart(Vector3.new(0.14, 0.8, 0.8), GOLD, Enum.Material.Metal)
		coin.Shape = Enum.PartType.Cylinder
		coin.Anchored = true
		coin.CastShadow = false
		coin.CFrame = CFrame.new(from)
		if quality > 1 then
			local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
			top.Position, bottom.Position = Vector3.new(0, 0.22, 0), Vector3.new(0, -0.22, 0)
			top.Parent, bottom.Parent = coin, coin
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = top, bottom
			trail.Color = ColorSequence.new(GOLD)
			trail.Transparency = NumberSequence.new(0.45, 1)
			trail.LightEmission = 0.5
			trail.Lifetime = 0.22
			trail.FaceCamera = true
			trail.Parent = coin
		end
		coin.Parent = folder
		local angle = index * 2.4
		local side = from + Vector3.new(math.cos(angle) * 2.2, 1.6 + index % 3 * 0.5, math.sin(angle) * 2.2)
		travel(coin, {
			{ Position = from },
			{ Position = side, Seconds = 0.3, Arc = 0.8 },
			{ Position = chest, Seconds = 0.4, Arc = 0.6 },
		}, {
			Roll = 12, Delay = (index - 1) * COIN_GAP,
			Done = function(landed)
				landed:Destroy()
				if mine then
					Sounds.At(last, "Tick", 0.35, 1 + 0.5 * index / count)
					MoneyCounter.Coin(last, amount / count)
				end
			end,
		})
	end
end

local function watchPlayer(player)
	if carriers[player] then
		return
	end
	local carrier = { Player = player, Slots = {}, Hands = {}, Raw = "", Refined = "" }
	carriers[player] = carrier

	local function contents()
		local list = {}
		for _, kind in ipairs({ "Raw", "Refined" }) do
			for _, stone in ipairs(StoneRecipe.Split(carrier[kind])) do
				table.insert(list, { Stone = stone, Refined = kind == "Refined" })
			end
		end
		return list
	end

	-- Stones leaving the crate, from the front, toward a point in the lot.
	local function pour(from, count, target, done)
		local stones = contents()
		carrier.PourUntil = os.clock() + math.min(count, FLYING_MAX) * HOP_GAP + 0.45
		for index = 1, math.min(count, FLYING_MAX) do
			local item = stones[from + index]
			local start = cratePosition(player, from + index)()
			if not item or not start then
				break
			end
			local part = stonePart(item.Stone, item.Refined, CRATE_STONE)
			part.CFrame = CFrame.new(start)
			travel(part, {
				{ Position = start },
				{ Position = target, Seconds = 0.6, Arc = 3 },
			}, {
				Delay = (index - 1) * HOP_GAP, Roll = 8,
				Done = function(landed)
					landed:Destroy()
					done(index)
				end,
			})
		end
	end

	local queued = false
	local function update()
		queued = false
		if not player.Parent then
			return
		end
		local raw = player:GetAttribute("CarriedRaw") or ""
		local refined = player:GetAttribute("CarriedRefined") or ""
		if raw == carrier.Raw and refined == carrier.Refined and carrier.Crate and carrier.Crate.Parent then
			return
		end
		local visuals = lotOf(player)
		local poured = countOf(carrier.Raw) - countOf(raw)
		if visuals and poured > 0 then
			pour(0, poured, visuals.Funnel, function(index)
				if index % 2 == 1 then
					puff(visuals.Funnel, SMOKE, Color3.fromRGB(150, 140, 130), 5, 1, 5)
					Sounds.At(visuals.Funnel, "Rock", 0.7, 0.9)
				end
			end)
		end
		local sold = countOf(carrier.Refined) - countOf(refined)
		if visuals and sold > 0 then
			local amount = player:GetAttribute("LastSale") or 0
			if player == Players.LocalPlayer and amount > 0 then
				MoneyCounter.Expect(amount)
			end
			pour(countOf(carrier.Raw), sold, visuals.Booth, function(index)
				if index == 1 then
					Sounds.At(visuals.Booth, "Sale")
					Sounds.At(visuals.Booth, "Coins")
					puff(visuals.Booth, SPARKLE, GOLD, 24, 0.6, 12)
					coinStream(player, visuals.Booth, amount, sold)
					saleText(visuals.Booth, amount)
				end
			end)
		end
		local arriving = math.max(0, countOf(raw) - countOf(carrier.Raw)) + math.max(0, countOf(refined) - countOf(carrier.Refined))
		carrier.Raw, carrier.Refined = raw, refined
		fillCrate(carrier, contents(), arriving)
	end
	-- Several attributes can change together; handle them once.
	local function queue()
		if not queued then
			queued = true
			task.defer(update)
		end
	end
	player:GetAttributeChangedSignal("CarriedRaw"):Connect(queue)
	player:GetAttributeChangedSignal("CarriedRefined"):Connect(queue)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("HumanoidRootPart", 10)
		removeCrate(carrier)
		fillCrate(carrier, contents(), 0)
	end)
	queue()
end

Players.PlayerAdded:Connect(watchPlayer)
Players.PlayerRemoving:Connect(function(player)
	local carrier = carriers[player]
	if carrier then
		removeCrate(carrier)
		carriers[player] = nil
	end
end)
for _, player in ipairs(Players:GetPlayers()) do
	watchPlayer(player)
end

local lotFolder = workspace:WaitForChild("StoneboundLots")
lotFolder.ChildAdded:Connect(setupLot)
for _, lot in ipairs(lotFolder:GetChildren()) do
	task.spawn(setupLot, lot)
end
