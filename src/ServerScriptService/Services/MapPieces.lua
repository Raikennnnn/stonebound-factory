-- Places the small modeled pieces of the map: lamps, benches, planters, walls,
-- pines and cliffs. The models are in ServerStorage.Models.Plaza like the
-- buildings, in their own frame: the foot at 0, 0, 0 and the front along -Z.
-- Players bump into the invisible "Solid" blocks only.

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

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

local LAMP_KEY = "%d,%d"
local function spot(position)
	return string.format(LAMP_KEY, math.floor(position.X + 0.5), math.floor(position.Z + 0.5))
end

-- The rail lamps of the first map were a plinth, a collar and a round dome.
function MapPieces.RailLamps(map)
	local folder = Instance.new("Model")
	folder.Name = "RailLamps"
	local sets = {}
	for _, piece in ipairs(map:GetChildren()) do
		local part = piece:IsA("BasePart") and string.match(piece.Name, "_lamp_(%a+)%d*$")
		if part == "plinth" or part == "collar" or part == "orb" then
			local key = spot(piece.Position)
			sets[key] = sets[key] or {}
			sets[key][part] = piece
		end
	end
	for _, set in pairs(sets) do
		if set.plinth and set.collar and set.orb then
			local base = set.plinth.Position - V(0, set.plinth.Size.Y / 2, 0)
			local model = MapPieces.Place(folder, "RailLamp", CFrame.new(base), set.plinth.Size.X / 1.8)
			if model then
				for _, piece in pairs(set) do
					for _, child in ipairs(piece:GetChildren()) do
						if child:IsA("Light") then
							child.Parent = MapPieces.Glass(model)
						end
					end
					piece:Destroy()
				end
			end
		end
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

return MapPieces
