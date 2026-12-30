-- Puts the Extractor and the Refinery on the factory lot.
--
-- The lot was imported with its first machines: about 500 pieces on one rig.
-- Install takes those out of the template once, before the first lot is made,
-- and puts the modeled machines in (ServerStorage.Models.Machines). They are
-- modeled in one straight row; LotSpace.Places says where each machine stands.
--
-- What every piece says about itself:
--   Section (1 to 6) and Role (Body, Trim): recolored by the ore placed there
--   Move, Axis, Speed, Clock, Index, Count, Radius: how MachineMotion moves it
-- "Section1" to "Section6" are invisible marks on the floor under each part of
-- the machines. Players bump into the invisible "MachineSolid" blocks only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local LotSpace = require(ReplicatedStorage.Shared.LotSpace)
local LotLayout = require(script.Parent.LotLayout)

local MachineModels = {}

-- The pieces of the first machines, by the start of their names.
local OLD = {
	"ash_pan", "auger_", "bin_", "boiler_", "bucket_", "chimney", "connecting_rod", "conrod_pin", "conveyor_", "cross_shaft_", "crown_gear_", "crusher_",
	"crystal_", "cylinder_", "dome_", "drive_sha", "elevator_", "engine_", "firebox_", "flywheel_", "frame_", "gauge_", "gear_", "governor_", "handwheel_", "house_",
	"intake_", "lantern_", "lift_support_post", "line_shaft", "oiler_", "output_", "piston_", "refined_stone", "refinery_gear_", "safety_valve_", "screw_",
	"shaft_collar", "spoil_chunk", "steam_cylinder",
}

-- Pieces of the lot that go where their machine goes: bins, pads and the pit
-- under the drill.
local FOLLOW = {
	Extractor = { "ore_pickup_", "shaft_", "ore_vein" },
	Refinery = { "refined_pickup_", "refinery_deposit_" },
}
local BETWEEN = 9 -- the Extractor is on the +X side of this in the row

local function startsWith(name, list)
	for _, start in ipairs(list) do
		if string.sub(name, 1, #start) == start then
			return true
		end
	end
	return false
end

local function machineOf(piece)
	local move = piece:GetAttribute("Move")
	if move == "RefinedSlat" then
		return "Refinery"
	elseif move == "RawSlat" or move == "Bucket" then
		return "Extractor" -- loops are modeled around 0, 0, 0
	end
	return piece.Position.X > BETWEEN and "Extractor" or "Refinery"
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
		if piece:IsA("BasePart") and startsWith(piece.Name, OLD) then
			piece:Destroy()
		end
	end
	LotLayout.Apply(template)
	local pivot = template:GetPivot()
	for machine, names in pairs(FOLLOW) do
		local move = pivot * LotSpace.Places[machine] * pivot:Inverse()
		for _, piece in ipairs(template:GetChildren()) do
			if piece:IsA("BasePart") and startsWith(piece.Name, names) then
				LotLayout.Move(piece, move * piece.CFrame)
			end
		end
	end
	local count = 0
	for _, piece in ipairs(machines:GetChildren()) do
		local place = LotSpace.Places[machineOf(piece)]
		local axis = piece:GetAttribute("Axis")
		-- Buckets and belt slats are modeled once and used many times.
		for index = 1, piece:GetAttribute("Count") or 1 do
			local copy = piece:Clone()
			copy:SetAttribute("Index", index)
			copy.CFrame = pivot * place * piece.CFrame
			if axis then
				copy:SetAttribute("Axis", place:VectorToWorldSpace(axis))
			end
			copy.Parent = template
			count += 1
		end
	end
	-- Players wait for this many pieces, and get the whole lot at once.
	template:SetAttribute("MachinePieces", count)
	template.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
end

return MachineModels
