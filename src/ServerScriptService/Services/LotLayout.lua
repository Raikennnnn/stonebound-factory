-- Changes the imported lot before the first one is built: opens the back wall
-- between the two machines, so there is a way through to the land behind it,
-- and puts the foreman's board beside that opening.
--
-- Works on the template, in the lot's own space: -Z is the front, +Z the back.

local LotLayout = {}

local GATE_X = -1.65 -- the middle of the front gate; the back one is opposite
local GAP = { From = -10.2, To = 6.9 } -- the wall ends inside the gate pillars
local BOARD = Vector3.new(17.6, 0, 48) -- the middle of the board, left of the opening as you look at it

-- The front gate, copied to the back. Services look up "entrance_threshold"
-- by name, so the copies get names of their own.
local GATE = { "^entrance_threshold$", "^entrance_step%d*$", "^gate_pillar", "^gate_lamp_", "^gate_stile" }

-- Sets a piece of the lot somewhere else. It must leave the imported rig, or
-- its joint would pull it back.
function LotLayout.Move(piece, cframe)
	for _, joint in ipairs(piece:GetChildren()) do
		if joint:IsA("JointInstance") then
			joint:Destroy()
		end
	end
	piece.Anchored = true
	piece.CFrame = cframe
end

-- How far a piece reaches along X, whichever way its mesh was imported.
local function reachX(cframe, size)
	return (math.abs(cframe.RightVector.X) * size.X + math.abs(cframe.UpVector.X) * size.Y + math.abs(cframe.LookVector.X) * size.Z) / 2
end

-- Shortens a wall piece to the part between `from` and `to` along X.
local function cut(piece, pivot, from, to)
	local place = pivot:ToObjectSpace(piece.CFrame)
	local share = (to - from) / (2 * reachX(place, piece.Size))
	local size = piece.Size
	if math.abs(place.RightVector.X) > 0.9 then
		size *= Vector3.new(share, 1, 1)
	elseif math.abs(place.UpVector.X) > 0.9 then
		size *= Vector3.new(1, share, 1)
	else
		size *= Vector3.new(1, 1, share)
	end
	LotLayout.Move(piece, pivot * (place.Rotation + Vector3.new((from + to) / 2, place.Y, place.Z)))
	piece.Size = size
end

local function openBackWall(template, pivot)
	for _, piece in ipairs(template:GetChildren()) do
		if piece:IsA("BasePart") and string.find(piece.Name, "^wall_north_") then
			local place = pivot:ToObjectSpace(piece.CFrame)
			local reach = reachX(place, piece.Size)
			local low, high = place.X - reach, place.X + reach
			if low < GAP.From and high > GAP.To then
				local other = piece:Clone()
				other.Parent = template
				cut(piece, pivot, low, GAP.From)
				cut(other, pivot, GAP.To, high)
			elseif low < GAP.To and high > GAP.From then
				piece:Destroy()
			end
		end
	end

	-- The front gate again, turned to face the land behind the lot.
	local around = pivot * CFrame.new(GATE_X, 0, 0) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-GATE_X, 0, 0) * pivot:Inverse()
	for _, piece in ipairs(template:GetChildren()) do
		for _, pattern in ipairs(GATE) do
			if piece:IsA("BasePart") and string.find(piece.Name, pattern) then
				local copy = piece:Clone()
				copy.Name = string.gsub(piece.Name, "^entrance_", "back_")
				LotLayout.Move(copy, around * piece.CFrame)
				copy.Parent = template
				break
			end
		end
	end
end

local function moveBoard(template, pivot)
	local lamps, pieces = {}, {}
	for _, piece in ipairs(template:GetChildren()) do
		if piece:IsA("BasePart") and string.find(piece.Name, "^board_index_") then
			table.insert(pieces, piece)
			lamps[piece.Name] = piece.Position
		end
	end
	local left, right = lamps.board_index_frame_lamp, lamps.board_index_frame_lamp3
	if not (left and right) then
		warn("The foreman's board needs board_index_frame_lamp and board_index_frame_lamp3")
		return
	end
	-- The board as it stands: X toward its right side, for someone reading it.
	local across = ((right - left) * Vector3.new(1, 0, 1)).Unit
	local middle = Vector3.new((left.X + right.X) / 2, pivot.Y, (left.Z + right.Z) / 2)
	local old = CFrame.fromMatrix(middle, across, Vector3.yAxis)
	local new = pivot * CFrame.new(BOARD) * CFrame.Angles(0, math.pi, 0)
	for _, piece in ipairs(pieces) do
		LotLayout.Move(piece, new * old:ToObjectSpace(piece.CFrame))
	end
end

function LotLayout.Apply(template)
	local pivot = template:GetPivot()
	openBackWall(template, pivot)
	moveBoard(template, pivot)
	-- The brass line across the floor would run under both machines.
	local line = template:FindFirstChild("divider_rail")
	if line then
		line:Destroy()
	end
end

return LotLayout
