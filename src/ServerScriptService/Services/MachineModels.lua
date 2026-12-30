-- Puts the Extractor and the Refinery on the factory lot.
--
-- The lot was imported with its first machines: about 500 pieces on one rig.
-- Install takes those out of the template once, before the first lot is made,
-- and puts the modeled machines in (ServerStorage.Models.Machines). Their
-- places are in the lot's own space, so they only have to follow its pivot.
--
-- What every piece says about itself:
--   Section (1 to 6) and Role (Body, Trim): recolored by the ore placed there
--   Move, Axis, Speed, Clock, Index, Count, Radius: how MachineMotion moves it
-- "Section1" to "Section6" are invisible marks on the floor under each part of
-- the machines. Players bump into the invisible "MachineSolid" blocks only.

local ServerStorage = game:GetService("ServerStorage")

local MachineModels = {}

-- The pieces of the first machines, by the start of their names. The pit under
-- the drill (shaft_lining, shaft_rib, shaft_bottom, ore_vein) stays.
local OLD = {
	"ash_pan", "auger_", "bin_", "boiler_", "bucket_", "chimney", "connecting_rod", "conrod_pin", "conveyor_", "cross_shaft_", "crown_gear_", "crusher_",
	"crystal_", "cylinder_", "dome_", "drive_sha", "elevator_", "engine_", "firebox_", "flywheel_", "frame_", "gauge_", "gear_", "governor_", "handwheel_", "house_",
	"intake_", "lantern_", "lift_support_post", "line_shaft", "oiler_", "output_", "piston_", "refined_stone", "refinery_gear_", "safety_valve_", "screw_",
	"shaft_collar", "spoil_chunk", "steam_cylinder",
}

local function isOld(name)
	for _, start in ipairs(OLD) do
		if string.sub(name, 1, #start) == start then
			return true
		end
	end
	return false
end

function MachineModels.Install(template)
	if template:GetAttribute("MachinePieces") then
		return
	end
	local machines = ServerStorage.Models:FindFirstChild("Machines")
	if not machines then
		warn("ServerStorage.Models.Machines is missing, the lots keep their first machines")
		return
	end
	for _, piece in ipairs(template:GetChildren()) do
		if piece:IsA("BasePart") and isOld(piece.Name) then
			piece:Destroy()
		end
	end
	local pivot = template:GetPivot()
	local count = 0
	for _, piece in ipairs(machines:GetChildren()) do
		-- Buckets and belt slats are modeled once and used many times.
		for index = 1, piece:GetAttribute("Count") or 1 do
			local copy = piece:Clone()
			copy:SetAttribute("Index", index)
			copy.CFrame = pivot * piece.CFrame
			copy.Parent = template
			count += 1
		end
	end
	-- Players wait for this many pieces, and get the whole lot at once.
	template:SetAttribute("MachinePieces", count)
	template.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
end

return MachineModels
