-- Places the small modeled pieces of the map and the lots: lamps, benches,
-- walls, rails, bridges, floor pieces, minerals, pines, cliffs, belts, stairs,
-- engines, desks, bins and boards. The models are in ServerStorage.Models.Plaza like the
-- buildings, in their own frame: the foot at 0, 0, 0 and the front along -Z.
-- Players bump into the invisible "Solid" blocks only; "Modeled" keeps
-- WorldBuilder from making the visible pieces solid.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local LotSpace = require(ReplicatedStorage.Shared.LotSpace)

local MapPieces = {}

local V = Vector3.new

-- scale: a number, or a Vector3 to stretch the piece along its own axes.
function MapPieces.Place(parent, set, frame, scale)
	local models = ServerStorage.Models:FindFirstChild("Plaza")
	local template = models and models:FindFirstChild(set)
	if not template then
		warn("ServerStorage.Models.Plaza." .. set .. " is missing")
		return nil
	end
	scale = type(scale) == "number" and Vector3.one * scale or scale or Vector3.one
	local model = template:Clone()
	for _, piece in ipairs(model:GetChildren()) do
		piece.Size *= scale
		piece:SetAttribute("Modeled", true)
		piece.CFrame = frame * CFrame.new(piece.Position * scale) * piece.CFrame.Rotation
	end
	for _, mark in ipairs(model.Marks:GetChildren()) do
		mark.Position *= scale
		local light = mark:FindFirstChildOfClass("PointLight")
		if light then
			CollectionService:AddTag(light, "Decor")
		end
	end
	if #model.Marks:GetChildren() == 0 then
		model.Marks:Destroy()
	end
	model.Parent = parent
	return model
end

-- The glowing glass of a lamp model.
function MapPieces.Glass(model)
	return model:FindFirstChild("Plaza_Lamp")
end

-- Three heights of tree from two shapes. The parts keep the names that the wind
-- (MapRuntime) and the factories (Skyline) look for, so they stand loose.
function MapPieces.Pine(parent, foot, height, random)
	local tall = random:NextNumber() < 0.55
	local set, own = tall and "PineA" or "PineB", tall and 64 or 55
	local model = MapPieces.Place(parent, set, CFrame.new(foot) * CFrame.Angles(0, random:NextNumber(0, 6.28), 0), height / own * V(1, 1, 1) * V(random:NextNumber(0.92, 1.12), 1, random:NextNumber(0.92, 1.12)))
	if not model then
		return
	end
	local shade = random:NextNumber(0, 0.25)
	for _, piece in ipairs(model:GetChildren()) do
		local leaves = piece.Name == "Plaza_Pine"
		piece.Name = leaves and "tree_canopy" or "tree_trunk"
		if leaves then
			piece.Color = piece.Color:Lerp(Color3.fromRGB(96, 122, 62), shade)
		end
		piece.Parent = parent
	end
	model:Destroy()
end

---------------------------------------------------------------------------

-- The rail lamps of the first map were a plinth, a collar and a round dome. Two
-- rails that meet at a corner each brought one, so close ones become one lamp.
function MapPieces.RailLamps(map)
	local folder = Instance.new("Model")
	folder.Name = "RailLamps"
	local old, lamps = {}, {}
	for _, piece in ipairs(map:GetChildren()) do
		local part = piece:IsA("BasePart") and string.match(piece.Name, "_lamp_(%a+)%d*$")
		if part == "plinth" or part == "collar" or part == "orb" then
			table.insert(old, piece)
		end
	end
	local function lampAt(position)
		for _, lamp in ipairs(lamps) do
			if ((lamp.At - position) * V(1, 0, 1)).Magnitude < 2 then
				return lamp
			end
		end
	end
	for _, piece in ipairs(old) do
		if string.find(piece.Name, "_plinth%d*$") and not lampAt(piece.Position) then
			local base = piece.Position - V(0, piece.Size.Y / 2, 0)
			local model = MapPieces.Place(folder, "RailLamp", CFrame.new(base), piece.Size.X / 1.8)
			if model then
				table.insert(lamps, { At = base, Glass = MapPieces.Glass(model) })
			end
		end
	end
	for _, piece in ipairs(old) do
		local lamp = lampAt(piece.Position)
		local light = piece:FindFirstChildWhichIsA("Light")
		if lamp and light and not lamp.Glass:FindFirstChildWhichIsA("Light") then
			light.Parent = lamp.Glass
		end
		piece:Destroy()
	end
	folder.Parent = map
end

---------------------------------------------------------------------------

local BAY = 18 -- studs between two posts of a rail
local WALK = 23.05 -- the floor of the plaza, the bridges and the terrace
local RAIL_TOP, EDGE_TOP = WALK + 3.75, WALK + 6.42

local function block(parent, size, frame)
	local part = Instance.new("Part")
	part.Name = "Solid"
	part.Size, part.CFrame = size, frame
	part.Anchored, part.CanTouch, part.CastShadow = true, false, false
	part.Transparency = 1
	part.Parent = parent
end

-- The height for the lamp on a rail, by the name of the lamp.
function MapPieces.RailHeight(name)
	return string.find(name, "^lot_rail") and EDGE_TOP or RAIL_TOP
end

-- The rails of buildings that are gone (the old Event Forge had some) are not
-- in this list; Shops and Landmarks take those out.
local RAILS = { "^lot_rail_", "^plaza_rail_", "^terrace_rail_", "^bridge_%a+_rail_", "^eggshop_causeway_rail_" }

local function isRail(name)
	for _, pattern in ipairs(RAILS) do
		if string.find(name, pattern) then
			return not string.find(name, "_lamp_")
		end
	end
	return false
end

-- Every straight run of the first map was four bars and many posts. The rails
-- around the lots stood in the side of the platform, so they become its wall
-- with a low curb on top; the others become a rail lower than a player.
function MapPieces.Rails(map)
	local folder = Instance.new("Model")
	folder.Name = "Rails"
	local runs, decks, ends = {}, {}, {}
	for _, piece in ipairs(map:GetChildren()) do
		if piece:IsA("BasePart") then
			if string.find(piece.Name, "^lot_deck") then
				table.insert(decks, piece.Position)
			elseif isRail(piece.Name) then
				if string.find(piece.Name, "_top_rail%d*$") then
					local size, along = piece.Size, piece.Size.X > piece.Size.Z
					table.insert(runs, {
						Middle = V(piece.Position.X, WALK, piece.Position.Z),
						Axis = along and Vector3.xAxis or Vector3.zAxis,
						Long = math.max(size.X, size.Z),
						Lot = string.find(piece.Name, "^lot_rail") ~= nil,
					})
				end
				piece:Destroy()
			end
		end
	end
	for _, run in ipairs(runs) do
		local out = V(run.Axis.Z, 0, run.Axis.X)
		if run.Lot then
			-- The front of the wall looks away from its own lot.
			local near = decks[1]
			for _, deck in ipairs(decks) do
				if ((deck - run.Middle) * V(1, 0, 1)).Magnitude < ((near - run.Middle) * V(1, 0, 1)).Magnitude then
					near = deck
				end
			end
			if (run.Middle - near):Dot(out) < 0 then
				out = -out
			end
		end
		local frame = CFrame.lookAlong(run.Middle, out)
		local bays = math.max(1, math.round(run.Long / BAY))
		local wide = run.Long / bays
		local set = run.Lot and "LotEdge" or "Rail"
		for bay = 0, bays - 1, 2 do
			local pair = bay + 1 < bays
			local x = -run.Long / 2 + wide * (bay + (pair and 1 or 0.5))
			MapPieces.Place(folder, pair and set or set .. "Half", frame * CFrame.new(x, 0, 0), V(wide / BAY, 1, 1))
		end
		for _, side in ipairs({ -1, 1 }) do
			local at = (frame * CFrame.new(side * run.Long / 2, 0, 0)).Position
			local key = string.format("%d,%d", math.round(at.X), math.round(at.Z))
			if not ends[key] then
				ends[key] = true
				MapPieces.Place(folder, set .. "Post", CFrame.lookAlong(at, out))
			end
		end
		local high = run.Lot and 6.3 or 3.7
		block(folder, V(run.Long, high, run.Lot and 1.5 or 0.8), frame * CFrame.new(0, high / 2, 0))
	end
	folder.Parent = map
end

local DECK_LONG = 28

-- Planks between iron beams instead of one box with bars across it.
function MapPieces.Bridges(map)
	local folder = Instance.new("Model")
	folder.Name = "Bridges"
	for _, piece in ipairs(map:GetChildren()) do
		if piece:IsA("BasePart") and (string.find(piece.Name, "^bridge_") or string.find(piece.Name, "^eggshop_causeway")) then
			if string.find(piece.Name, "_plank_band%d*$") then
				piece:Destroy()
			elseif string.find(piece.Name, "_deck$") then
				local size = piece.Size
				local count = math.max(1, math.round(size.X / DECK_LONG))
				local long = size.X / count
				for index = 1, count do
					local at = piece.Position + V(-size.X / 2 + (index - 0.5) * long, -size.Y / 2, 0)
					MapPieces.Place(folder, "Deck", CFrame.new(at), V(long / DECK_LONG, 1, 1))
				end
				piece:Destroy()
			end
		end
	end
	folder.Parent = map
end

-- The vents and the medallions in the floor of the plaza. "vent_glow" stays,
-- unseen: the steam comes out of it (MapRuntime).
function MapPieces.Floor(map)
	local folder = Instance.new("Model")
	folder.Name = "FloorPieces"
	for _, piece in ipairs(map:GetChildren()) do
		if piece:IsA("BasePart") then
			local at = CFrame.new(piece.Position.X, WALK, piece.Position.Z)
			if string.find(piece.Name, "^vent_frame") then
				MapPieces.Place(folder, "Vent", at)
				piece:Destroy()
			elseif string.find(piece.Name, "^vent_louvre") then
				piece:Destroy()
			elseif string.find(piece.Name, "^vent_glow") then
				piece.Transparency = 1
			elseif string.find(piece.Name, "^floor_rune") then
				MapPieces.Place(folder, "Medallion", at)
				piece:Destroy()
			end
		end
	end
	folder.Parent = map
end

-- The minerals on the land stood in groups of three single crystals.
function MapPieces.Minerals(map, land)
	local folder = Instance.new("Model")
	folder.Name = "Minerals"
	local random, groups = Random.new(31), {}
	for _, piece in ipairs(map:GetChildren()) do
		if piece:IsA("BasePart") and string.find(piece.Name, "^mineral_shard") then
			local at, home = piece.Position * V(1, 0, 1), nil
			for _, group in ipairs(groups) do
				if (group.At - at).Magnitude < 20 then
					home = group
				end
			end
			if home then
				home.Tall = math.max(home.Tall, piece.Size.Y)
			else
				table.insert(groups, { At = at, Tall = piece.Size.Y })
			end
			piece:Destroy()
		end
	end
	for index, group in ipairs(groups) do
		local scale = math.clamp(group.Tall / 17, 0.8, 1.3)
		MapPieces.Place(folder, index % 2 == 0 and "ShardA" or "ShardB", CFrame.new(group.At + V(0, land, 0)) * CFrame.Angles(0, random:NextNumber(0, 6.28), 0), scale)
	end
	folder.Parent = map
end

---------------------------------------------------------------------------

local SPAN, SPAN_LONG = 12.5, 13.5 -- how long a piece of wall may be, and how long the model is
local FOOT = V(0, 12, 0) -- the floor of the lot in its own space

-- The walls of a lot: a pillar with a lantern at every old lamp and beside both
-- gates, and brick wall with a rail between them. Runs before the lot is
-- turned; WorldBuilder finds the lamps by the name "lamp_orb".
function MapPieces.LotWalls(plot)
	local home = plot:GetPivot()
	local walls, pillars = {}, {}
	local function place(piece)
		return home:PointToObjectSpace(piece.Position)
	end
	local old = {}
	for _, piece in ipairs(plot:GetChildren()) do
		if piece:IsA("BasePart") then
			local name = piece.Name
			if string.find(name, "^wall_.*_stone%d*$") then
				local turn = home:ToObjectSpace(piece.CFrame)
				local size = piece.Size
				local x = (math.abs(turn.RightVector.X) * size.X + math.abs(turn.UpVector.X) * size.Y + math.abs(turn.LookVector.X) * size.Z) / 2
				local z = (math.abs(turn.RightVector.Z) * size.X + math.abs(turn.UpVector.Z) * size.Y + math.abs(turn.LookVector.Z) * size.Z) / 2
				local axis = x > z and Vector3.xAxis or Vector3.zAxis
				table.insert(walls, { Middle = turn.Position, Axis = axis, Reach = math.max(x, z) })
			elseif string.find(name, "^lamp_plinth") then
				table.insert(pillars, { At = place(piece), Scale = 0.82 })
			elseif string.find(name, "^gate_pillar%d*$") then
				table.insert(pillars, { At = place(piece), Scale = 1 })
			end
			if string.find(name, "^wall_") or string.find(name, "^lamp_[pco]") or string.find(name, "^gate_[pls]") then
				table.insert(old, piece)
			end
		end
	end
	for _, piece in ipairs(old) do
		piece:Destroy()
	end

	local folder = Instance.new("Model")
	folder.Name = "LotWalls"
	for _, pillar in ipairs(pillars) do
		local model = MapPieces.Place(folder, "Pier", home * CFrame.new(pillar.At * V(1, 0, 1) + FOOT), pillar.Scale)
		if model then
			MapPieces.Glass(model).Name = "lamp_orb"
		end
	end
	for _, wall in ipairs(walls) do
		local middle = wall.Middle:Dot(wall.Axis)
		local low, high = middle - wall.Reach, middle + wall.Reach
		local side = Vector3.one - Vector3.yAxis - wall.Axis
		local stops = {}
		for _, pillar in ipairs(pillars) do
			local along = pillar.At:Dot(wall.Axis)
			if math.abs((pillar.At - wall.Middle):Dot(side)) < 2 and along > low - 3 and along < high + 3 then
				table.insert(stops, along)
			end
		end
		table.sort(stops)
		local turn = CFrame.Angles(0, wall.Axis.X > 0 and 0 or math.pi / 2, 0)
		for index = 1, #stops - 1 do
			local from, to = stops[index], stops[index + 1]
			local count = math.max(1, math.round((to - from) / SPAN))
			local long = (to - from) / count
			for step = 1, count do
				local at = wall.Middle * side + wall.Axis * (from + (step - 0.5) * long) + FOOT
				MapPieces.Place(folder, "Span", home * CFrame.new(at) * turn, V(long / SPAN_LONG, 1, 1))
			end
		end
	end
	folder.Parent = plot
end

---------------------------------------------------------------------------

local BOARD_MIDDLE = 7 -- height of the middle of the board model
local BIN_RIM = 3.7 -- height of the rim of the bin model

-- Takes pieces of the imported lot out. The kept ones only mark a place that
-- other scripts look for.
local function clear(plot, prefix, keep)
	for _, piece in ipairs(plot:GetChildren()) do
		if piece:IsA("BasePart") and string.find(piece.Name, "^" .. prefix) then
			if table.find(keep, string.sub(piece.Name, #prefix + 1)) then
				piece.Transparency = 1
				piece.CanCollide = false
			else
				piece:Destroy()
			end
		end
	end
end

-- The luck board and the foreman's board. Their corner lamps stay as marks:
-- UpgradeBoard reads the place, tilt and size of the board from them.
local function placeBoard(plot, prefix)
	local at = {}
	for index, suffix in ipairs({ "", "2", "3", "4" }) do
		local lamp = plot:FindFirstChild(prefix .. "_frame_lamp" .. suffix)
		if not lamp then
			warn("The board needs", prefix .. "_frame_lamp" .. suffix)
			return
		end
		at[index] = lamp.Position
	end
	local across = ((at[3] - at[1]) * V(1, 0, 1)).Unit
	local middle = (at[1] + at[2] + at[3] + at[4]) / 4 - V(0, BOARD_MIDDLE, 0)
	clear(plot, prefix, { "_frame_lamp", "_frame_lamp2", "_frame_lamp3", "_frame_lamp4" })
	MapPieces.Place(plot, "LotBoard", CFrame.fromMatrix(middle, -across, Vector3.yAxis))
end

-- A bin for the stones. MachineParts adds rows of planks on top of the rim, and
-- PartPortrait draws the pieces with this name.
local function placeBin(plot, machine, prefix, name)
	local rim = plot:FindFirstChild(prefix .. "_rim")
	if not rim then
		warn("The bin needs", prefix .. "_rim")
		return
	end
	local foot = rim.Position + V(0, rim.Size.Y / 2 - BIN_RIM, 0)
	clear(plot, prefix, { "_rim", "_floor", "_pad" })
	local model = MapPieces.Place(plot, "Bin", (plot:GetPivot() * LotSpace.Places[machine]).Rotation + foot)
	if model then
		for _, piece in ipairs(model:GetChildren()) do
			if piece:IsA("MeshPart") then
				piece.Name = name
			end
			piece.Parent = plot
		end
		model:Destroy()
	end
end

local STEPS_TOP = 2.9 -- height of the gate in the model of the steps

-- The steps at both gates, the medallions in the floor and the plate where raw
-- stones go into the Refinery. The old steps stay, unseen: players walk on them.
local function layFloor(plot)
	local home = plot:GetPivot()
	for name, turn in pairs({ entrance_threshold = 0, back_threshold = math.pi }) do
		local gate = plot:FindFirstChild(name)
		if gate then
			local at = home:PointToObjectSpace(gate.Position)
			MapPieces.Place(plot, "LotSteps", home * CFrame.new(at.X, at.Y + gate.Size.Y / 2 - STEPS_TOP, at.Z) * CFrame.Angles(0, turn, 0))
		end
	end
	for _, piece in ipairs(plot:GetChildren()) do
		if piece:IsA("BasePart") then
			if string.find(piece.Name, "^entrance_") or string.find(piece.Name, "^back_") then
				piece.Transparency = 1
				piece.CanCollide, piece.CanQuery = true, true
			elseif string.find(piece.Name, "^floor_rune") then
				MapPieces.Place(plot, "Medallion", CFrame.new(piece.Position - V(0, piece.Size.Y / 6, 0)), 0.32)
				piece:Destroy()
			elseif string.find(piece.Name, "^refinery_deposit_ring") then
				piece:Destroy()
			end
		end
	end
	local pad = plot:FindFirstChild("RefineryDepositAnchor")
	if pad then
		pad.Transparency = 1
		pad.CanCollide = false
		MapPieces.Place(plot, "DropPad", (home * LotSpace.Places.Refinery).Rotation + pad.Position - V(0, pad.Size.Y / 2, 0))
	end
end

function MapPieces.LotItems(plot)
	layFloor(plot)
	placeBoard(plot, "board_luck")
	placeBoard(plot, "board_index")
	placeBin(plot, "Extractor", "ore_pickup", "ore_bin")
	placeBin(plot, "Refinery", "refined_pickup", "refined_bin")
	local pad = plot:FindFirstChild("OrePickupAnchor")
	if pad then
		pad.Transparency = 1
		pad.CanCollide = false
	end
end

return MapPieces
