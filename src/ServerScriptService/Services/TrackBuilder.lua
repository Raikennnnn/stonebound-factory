-- The transit belts around the plaza, their crossings, the stairs up to every
-- lot, and the copper pipes along them.
--
-- The imported track had its bends starting halfway through the lot entrances
-- and pipes running through the stairs. This one has tighter bends, lies low
-- in the floor, and leaves a clean gap at every crossing. The belts push
-- players along through AssemblyLinearVelocity; clients draw the moving seams
-- and arrows from the attributes set at the end.

local Finish = require(script.Parent.Finish)
local MapPieces = require(script.Parent.MapPieces)

local TrackBuilder = {}

local SPEED = 24 -- studs per second; players walk 16
local FLOOR = 23.05 -- top of the plaza floor
local BELT_TOP = 23.45
local HALF_X, HALF_Z = 238, 89.5 -- middle of the bends, from the track's middle
local INNER, OUTER = 14.85, 31 -- bend radius of each lane
local LANE = 14.4
local CURB = 1
local CROSSING = 26 -- width of every crossing and staircase
local LOTS = { -216, 0, 216 } -- their places along the track
local LOT_EDGE = 157.6 -- from the middle of the track to a lot
local BEND_STEPS = 14
local STAIR_RUN = 15.3 -- nine steps
local ELBOW = 1.6 -- how far the end of a pipe reaches
local PIECE = 24 -- length of the curb, divider and pipe models

local V = Vector3.new

-- Goes along a rounded rectangle at `radius`: put(cframe, length) for every
-- straight piece and corner(middle, number) for every bend.
-- gaps: { side = { { from, to }, ... } } along each side's own direction.
local function around(center, radius, gaps, put, corner)
	local sides = {
		{ Name = "North", From = V(-HALF_X, 0, HALF_Z + radius), To = V(HALF_X, 0, HALF_Z + radius) },
		{ Name = "East", From = V(HALF_X + radius, 0, HALF_Z), To = V(HALF_X + radius, 0, -HALF_Z) },
		{ Name = "South", From = V(HALF_X, 0, -HALF_Z - radius), To = V(-HALF_X, 0, -HALF_Z - radius) },
		{ Name = "West", From = V(-HALF_X - radius, 0, -HALF_Z), To = V(-HALF_X - radius, 0, HALF_Z) },
	}
	for index, side in ipairs(sides) do
		local along = (side.To - side.From).Unit
		local length = (side.To - side.From).Magnitude
		local start = 0
		local cuts = gaps[side.Name] or {}
		for cut = 1, #cuts + 1 do
			local stop = cuts[cut] and cuts[cut][1] or length
			if stop - start > 0.1 then
				put(CFrame.lookAlong(center + side.From + along * (start + stop) / 2, along), stop - start)
			end
			start = cuts[cut] and cuts[cut][2] or length
		end
		corner(center + V(HALF_X * (index <= 2 and 1 or -1), 0, HALF_Z * ((index == 1 or index == 4) and 1 or -1)), index, along)
	end
end

-- The three lot crossings on the long sides and one on each short side.
local function crossingGaps()
	local half = CROSSING / 2
	local long, short = {}, { { HALF_Z - half, HALF_Z + half } }
	for index, x in ipairs(LOTS) do
		long[index] = { HALF_X + x - half, HALF_X + x + half }
	end
	return { North = long, South = long, East = short, West = short }
end

-- Fills the way between two points with copies of a model that is PIECE long.
local function row(folder, set, from, to)
	local way = to - from
	local count = math.max(1, math.round(way.Magnitude / PIECE))
	for index = 1, count do
		local at = from + way * (index - 0.5) / count
		MapPieces.Place(folder, set, CFrame.lookAlong(at, way) * CFrame.Angles(0, math.pi / 2, 0), V(way.Magnitude / count / PIECE, 1, 1))
	end
end

local function buildBelts(folder, center)
	local function lane(radius, sign, name)
		local function belt(frame, length)
			local part = Finish.Part(folder, name, V(LANE, 0.4, length), frame, "Screen")
			part.Material = Enum.Material.Fabric
			part.Color = Color3.fromRGB(34, 34, 40)
			part.CanTouch = false
			part.AssemblyLinearVelocity = frame.LookVector * SPEED * sign
		end
		around(center + V(0, BELT_TOP - 0.2, 0), radius, {}, belt, function(middle, _, along)
			-- Short straight pieces, as long as the outside of the lane.
			for step = 1, BEND_STEPS do
				local turn = CFrame.Angles(0, (step - 0.5) / BEND_STEPS * math.pi / 2, 0)
				local ahead = turn:VectorToWorldSpace(along)
				belt(CFrame.lookAlong(middle + ahead:Cross(Vector3.yAxis) * radius, ahead), 2 * (radius + LANE / 2) * math.tan(math.pi / 4 / BEND_STEPS))
			end
		end)
	end
	-- The outer lane runs clockwise, the inner one the other way.
	lane(OUTER, 1, "BeltOuter")
	lane(INNER, -1, "BeltInner")

	local gaps = crossingGaps()
	-- Curbs and the strip between the lanes, from models 24 studs long.
	local function edge(radius, straight, bend, cuts)
		around(center + V(0, FLOOR, 0), radius, cuts, function(frame, length)
			row(folder, straight, frame.Position - frame.LookVector * length / 2, frame.Position + frame.LookVector * length / 2)
		end, function(middle, index)
			MapPieces.Place(folder, bend, CFrame.new(middle) * CFrame.Angles(0, index * math.pi / 2, 0))
		end)
	end
	local inside, outside = INNER - LANE / 2 - CURB / 2, OUTER + LANE / 2 + CURB / 2
	edge(inside, "Curb", "BendIn", gaps)
	edge(outside, "Curb", "BendOut", gaps)
	edge((INNER + OUTER) / 2, "Divider", "BendMid", {})
	return inside, outside
end

-- A low wooden ramp over the curb, with a lantern at each corner.
local function buildCrossing(folder, position, away)
	local frame = CFrame.lookAlong(position, away)
	local rise = BELT_TOP - FLOOR + 0.06
	local length = 5
	local wedge = Instance.new("WedgePart")
	wedge.Name = "CrossingRamp"
	wedge.Size = V(CROSSING, rise, length)
	-- A wedge is highest at its back, which has to be the belt side.
	wedge.CFrame = frame * CFrame.new(0, rise / 2, -length / 2 + CURB / 2)
	wedge.Anchored = true
	wedge.Transparency = 1
	wedge.CastShadow = false
	wedge.Parent = folder
	MapPieces.Place(folder, "Crossing", frame)
	for _, side in ipairs({ -1, 1 }) do
		MapPieces.Place(folder, "Lantern", frame * CFrame.new(side * (CROSSING / 2 + 0.6), 0, -0.2), 0.9)
	end
end

-- Stone stairs with a landing, up to a lot.
local function buildStairs(folder, foot, away)
	local frame = CFrame.lookAlong(foot, away)
	MapPieces.Place(folder, "Stairs", frame)
	for _, side in ipairs({ -1, 1 }) do
		local x = side * (CROSSING / 2 + 0.45)
		MapPieces.Place(folder, "Lantern", frame * CFrame.new(x, 0, 1.3))
		MapPieces.Place(folder, "Lantern", frame * CFrame.new(x, 7.1, -STAIR_RUN - 0.1), 0.85)
	end
end

-- A copper pipe between two points on the floor, on little brackets.
local function buildPipe(folder, from, to)
	local along = (to - from).Unit
	row(folder, "Pipe", from + along * ELBOW, to - along * ELBOW)
	MapPieces.Place(folder, "PipeEnd", CFrame.fromMatrix(from, -along, Vector3.yAxis))
	MapPieces.Place(folder, "PipeEnd", CFrame.fromMatrix(to, along, Vector3.yAxis))
end

function TrackBuilder.Build(map)
	local north, west = map:FindFirstChild("transit_lane_outer_north"), map:FindFirstChild("transit_lane_outer_west")
	if not (north and west) then
		warn("TrackBuilder needs the imported transit lanes to find the middle")
		return
	end
	local center = V(north.Position.X, 0, west.Position.Z)
	for _, piece in ipairs(map:GetChildren()) do
		if string.find(piece.Name, "^lot_entrance_threshold") then
			-- WorldBuilder uses these to turn a lot toward its entrance.
			piece.Transparency = 1
			piece.CanCollide, piece.CanQuery, piece.CanTouch = false, false, false
		elseif string.find(piece.Name, "^transit_") or string.find(piece.Name, "^lot_stairs_") or string.find(piece.Name, "^lot_entrance_") then
			piece:Destroy()
		end
	end

	local folder = Instance.new("Model")
	folder.Name = "Transit"
	local inside, outside = buildBelts(folder, center)

	-- Crossings on both sides of the belts, and the stairs behind the outer ones.
	local floor = center + V(0, FLOOR, 0)
	for _, z in ipairs({ 1, -1 }) do
		local away = V(0, 0, z)
		for _, x in ipairs(LOTS) do
			buildCrossing(folder, floor + V(x, 0, z * (HALF_Z + inside)), -away)
			buildCrossing(folder, floor + V(x, 0, z * (HALF_Z + outside)), away)
			buildStairs(folder, floor + V(x, 0, z * (LOT_EDGE - STAIR_RUN - 4.5)), away)
		end
		-- Pipes between the staircases
		local line = z * (HALF_Z + outside + 6)
		for _, span in ipairs({ { -196, -20 }, { 20, 196 } }) do
			buildPipe(folder, floor + V(span[1], 0, line), floor + V(span[2], 0, line))
		end
	end
	for _, x in ipairs({ 1, -1 }) do
		local away = V(x, 0, 0)
		buildCrossing(folder, floor + V(x * (HALF_X + inside), 0, 0), -away)
		buildCrossing(folder, floor + V(x * (HALF_X + outside), 0, 0), away)
		local line = x * (HALF_X + outside + 6)
		for _, span in ipairs({ { -84, -20 }, { 20, 84 } }) do
			buildPipe(folder, floor + V(line, 0, span[1]), floor + V(line, 0, span[2]))
		end
	end
	folder.Parent = map

	map:SetAttribute("BeltSpeed", SPEED)
	map:SetAttribute("BeltHalf", Vector2.new(HALF_X, HALF_Z))
	map:SetAttribute("BeltOuterRadius", OUTER)
	map:SetAttribute("BeltInnerRadius", INNER)
	map:SetAttribute("BeltWidth", LANE)
	map:SetAttribute("BeltCenter", center + V(0, BELT_TOP, 0))
end

return TrackBuilder
