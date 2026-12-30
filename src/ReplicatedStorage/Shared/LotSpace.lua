-- Which way a factory lot faces. Lots 1 to 3 look one way, lots 4 to 6 stand
-- across the plaza and are turned around.
--
-- Everything on a lot is designed for the first kind: -Z is the front, belts
-- run toward -X. LotSpace.Of(lot) is the CFrame from that design to the world,
-- so scripts can work in the design and turn the result:
--   design position = space:PointToObjectSpace(world position)
--   world CFrame    = space * design CFrame

local LotSpace = {}

function LotSpace.Turned(center)
	return CFrame.new(center) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-center)
end

function LotSpace.Of(lot)
	local center = lot:GetAttribute("TurnedAround")
	return center and LotSpace.Turned(center) or CFrame.identity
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
