-- Which way a factory lot faces. Lots 1 to 3 look one way, lots 4 to 6 stand
-- across the plaza and are turned around.
--
-- Everything on a lot is designed for the first kind: -Z is the front, belts
-- run toward -X. LotSpace.Of(lot) is the CFrame from that design to the world,
-- so scripts can work in the design and turn the result:
--   design position = space:PointToObjectSpace(world position)
--   world CFrame    = space * design CFrame

-- The two machines stand diagonally in the back corners, with the way out to
-- the back between them. They were modeled in one straight row, so each has a
-- space of its own, in which it still stands in that row:
--   LotSpace.OfMachine(lot, "Extractor") goes from the row to the world.

local LotSpace = {}

-- Where a point of the row (first) stands now (second), and how the machine is
-- turned around it. Studs in the lot's own space.
local function place(from, to, degrees)
	return CFrame.new(to) * CFrame.Angles(0, math.rad(degrees), 0) * CFrame.new(-from)
end
LotSpace.Places = {
	Extractor = place(Vector3.new(13.2, 0, 25.6), Vector3.new(29, 0, 40), 45), -- the raw bin
	Refinery = place(Vector3.new(4.5, 0, 25.6), Vector3.new(-25, 0, 41), -45), -- the crusher
}

function LotSpace.Turned(center)
	return CFrame.new(center) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-center)
end

function LotSpace.Of(lot)
	local center = lot:GetAttribute("TurnedAround")
	return center and LotSpace.Turned(center) or CFrame.identity
end

function LotSpace.OfMachine(lot, machine)
	local space = LotSpace.Of(lot)
	local pivot = space:Inverse() * lot:GetPivot()
	return space * pivot * LotSpace.Places[machine] * pivot:Inverse()
end

-- For clients: waits until every piece of the machines has arrived. Returns
-- false if the lot is removed before that.
function LotSpace.WaitForMachines(lot)
	while lot.Parent do
		local wanted, count = lot:GetAttribute("MachinePieces"), 0
		for _, piece in ipairs(lot:GetDescendants()) do
			if piece:GetAttribute("Machine") then
				count += 1
			end
		end
		if wanted and count >= wanted then
			return true
		end
		task.wait(0.25)
	end
	return false
end

return LotSpace
