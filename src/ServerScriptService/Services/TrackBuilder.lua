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
local LOT_TOP = 28.8
local HALF_X, HALF_Z = 238, 89.5 -- middle of the bends, from the track's middle
local INNER, OUTER = 14.85, 31 -- bend radius of each lane
local LANE = 14.4
local CURB = 1
local CROSSING = 26 -- width of every crossing and staircase
local LOTS = { -216, 0, 216 } -- their places along the track
local LOT_EDGE = 157.6 -- from the middle of the track to a lot
local BEND_STEPS = 14

local V = Vector3.new

-- Calls put(cframe, length, angle) along a rounded rectangle at `radius`.
-- gaps: { side = { { from, to }, ... } } along each side's own direction.
local function around(center, radius, gaps, put)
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
		-- The bend after this side, in short straight pieces.
		local corner = center + V(HALF_X * (index <= 2 and 1 or -1), 0, HALF_Z * ((index == 1 or index == 4) and 1 or -1))
		for step = 1, BEND_STEPS do
			local angle = (step - 0.5) / BEND_STEPS * math.pi / 2
			local turn = CFrame.Angles(0, angle, 0)
			local out = turn:VectorToWorldSpace(along:Cross(Vector3.yAxis))
			put(CFrame.lookAlong(corner + out * radius, turn:VectorToWorldSpace(along)), nil, radius)
		end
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

local function buildBelts(folder, center)
	local function lane(radius, sign, name)
		around(center + V(0, BELT_TOP - 0.2, 0), radius, {}, function(frame, length, bend)
			-- In a bend the pieces are as long as the outside of the lane.
			length = length or 2 * (bend + LANE / 2) * math.tan(math.pi / 4 / BEND_STEPS)
			local part = Finish.Part(folder, name, V(LANE, 0.4, length), frame, "Screen")
			part.Material = Enum.Material.Fabric
			part.Color = Color3.fromRGB(34, 34, 40)
			part.CanTouch = false
			part.AssemblyLinearVelocity = frame.LookVector * SPEED * sign
		end)
	end
	-- The outer lane runs clockwise, the inner one the other way.
	lane(OUTER, 1, "BeltOuter")
	lane(INNER, -1, "BeltInner")

	local gaps = crossingGaps()
	local function edge(radius, width, height, look, cuts, name)
		around(center + V(0, FLOOR + height / 2, 0), radius, cuts, function(frame, length, bend)
			length = length or 2 * (bend + width / 2) * math.tan(math.pi / 4 / BEND_STEPS)
			Finish.Part(folder, name, V(width, height, length), frame, look)
		end)
	end
	local inside, outside = INNER - LANE / 2 - CURB / 2, OUTER + LANE / 2 + CURB / 2
	for _, radius in ipairs({ inside, outside }) do
		edge(radius, CURB, 0.95, "Block", gaps, "Curb")
		edge(radius, CURB * 0.55, 1.15, "Brass", gaps, "CurbTrim")
	end
	edge((INNER + OUTER) / 2, 0.7, BELT_TOP - FLOOR + 0.22, "Brass", {}, "Divider")
	edge(outside + CURB / 2 + 0.25, 0.26, 0.3, "Copper", gaps, "OuterRail")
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
	Finish.Set(wedge, "Wood")
	wedge.Parent = folder
	for _, side in ipairs({ -1, 1 }) do
		Finish.Part(folder, "CrossingEdge", V(0.5, 0.75, length + 0.4), frame * CFrame.new(side * (CROSSING / 2 + 0.05), 0.375, -length / 2 + CURB / 2), "Iron")
		MapPieces.Place(folder, "Lantern", frame * CFrame.new(side * (CROSSING / 2 + 0.6), 0, -0.2), 0.9)
	end
end

-- Slim stone stairs with brass nosing, up to a lot.
local function buildStairs(folder, foot, away)
	local frame = CFrame.lookAlong(foot, away)
	local steps = 9
	local rise, depth = (LOT_TOP - FLOOR) / steps, 1.7
	for index = 1, steps do
		local height = rise * index
		Finish.Part(folder, "Stair", V(CROSSING, height, depth), frame * CFrame.new(0, height / 2, -(index - 0.5) * depth), "Stone")
		Finish.Part(folder, "StairNosing", V(CROSSING, 0.12, 0.22), frame * CFrame.new(0, height - 0.05, -(index - 1) * depth + 0.04), "Brass")
	end
	local run = steps * depth
	local slope = math.atan2(LOT_TOP - FLOOR, run)
	local long = math.sqrt(run ^ 2 + (LOT_TOP - FLOOR) ^ 2)
	for _, side in ipairs({ -1, 1 }) do
		local x = side * (CROSSING / 2 + 0.45)
		local middle = frame * CFrame.new(x, (LOT_TOP - FLOOR) / 2, -run / 2) * CFrame.Angles(slope, 0, 0)
		Finish.Part(folder, "StairSide", V(0.9, 1.5, long), middle, "Block")
		Finish.Part(folder, "StairRail", V(0.4, 0.3, long + 0.3), middle * CFrame.new(0, 2.7, 0), "Copper")
		for _, share in ipairs({ -0.25, 0.25 }) do
			local at = (middle * CFrame.new(0, 1.6, share * long)).Position
			Finish.Part(folder, "StairBaluster", V(0.28, 2.3, 0.28), CFrame.new(at), "Iron")
		end
		MapPieces.Place(folder, "Lantern", frame * CFrame.new(x, 0, 0.5))
		MapPieces.Place(folder, "Lantern", frame * CFrame.new(x, LOT_TOP - FLOOR, -run - 0.6))
	end
	-- Landing, level with the lot.
	local landing = 4.5
	Finish.Part(folder, "StairLanding", V(CROSSING + 1.8, LOT_TOP - FLOOR, landing), frame * CFrame.new(0, (LOT_TOP - FLOOR) / 2, -run - landing / 2), "Stone")
end

-- A copper pipe between two points on the floor, on little brackets.
local function buildPipe(folder, from, to)
	local up = V(0, 1.35, 0)
	Finish.Rod(folder, "Pipe", 0.55, from + up, to + up, "Copper")
	for _, foot in ipairs({ from, to }) do
		Finish.Rod(folder, "PipeEnd", 0.55, foot - V(0, 0.2, 0), foot + up, "Copper")
		Finish.Part(folder, "PipeElbow", Vector3.one * 1.35, CFrame.new(foot + up), "Copper", Enum.PartType.Ball)
		Finish.Column(folder, "PipeFlange", 0.95, 0.3, foot + V(0, 0.15, 0), "Brass")
	end
	local count = math.max(1, math.floor((to - from).Magnitude / 24))
	for index = 1, count do
		local at = from:Lerp(to, (index - 0.5) / count)
		Finish.Part(folder, "PipeBracket", V(1, 0.9, 1), CFrame.new(at + V(0, 0.45, 0)), "Iron")
		Finish.Rod(folder, "PipeBand", 0.75, at + up - (to - from).Unit * 0.35, at + up + (to - from).Unit * 0.35, "Brass")
	end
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
			buildStairs(folder, floor + V(x, 0, z * (LOT_EDGE - 9 * 1.7 - 4.5)), away)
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
