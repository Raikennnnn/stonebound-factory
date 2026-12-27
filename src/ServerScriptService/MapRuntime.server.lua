-- Prepares the hand-made map when a server starts: its look (MapStyle), see-
-- through glass, ambience, and a "MapMotion" tag on every piece that moves. The
-- TransitConveyorVisuals script on each client does the moving.

local CollectionService = game:GetService("CollectionService")
local ServerScriptService = game:GetService("ServerScriptService")

local MapStyle = require(ServerScriptService.Services.MapStyle)

local map = workspace:WaitForChild("StoneboundMap", 30)

if not map then
	warn("[MapRuntime] StoneboundMap was not found")
	return
end

local function startMapAmbience()
	for _, object in ipairs(map:GetDescendants()) do
		if object:IsA("Sound") and object.Name:match("^MapLife") then
			object:Play()
		end
	end
end

---------------------------------------------------------------------------
-- Glass and moving pieces
---------------------------------------------------------------------------

-- The model arrived with solid "glass", which hid everything inside it.
local GLASS = {
	chamber_glass = 0.82,
	mutation_chamber_glass = 0.78,
	bubbling_tank_shell = 0.7,
	pedestal_dome = 0.75,
}

local function eachPiece(name, callback)
	for _, piece in ipairs(map:GetChildren()) do
		if piece:IsA("BasePart") and string.gsub(piece.Name, "%d+$", "") == name then
			callback(piece, tonumber(string.match(piece.Name, "%d+$")) or 1)
		end
	end
end

local function makeGlass()
	for name, transparency in pairs(GLASS) do
		eachPiece(name, function(piece)
			piece.Material = Enum.Material.Glass
			piece.Transparency = transparency
			piece.Reflectance = 0.08
			piece.CastShadow = false
		end)
	end
	eachPiece("golden_egg", function(piece)
		piece.Material = Enum.Material.Foil
		piece.Color = Color3.fromRGB(255, 196, 70)
		piece.Reflectance = 0.1
		-- Its lamp was so strong that the whole shop turned one flat yellow.
		local lamp = piece:FindFirstChildWhichIsA("PointLight")
		if lamp then
			lamp.Brightness *= 0.35
		end
	end)
	eachPiece("chamber_spotlight_cone", function(piece)
		piece.Material = Enum.Material.Neon
		piece.Transparency = 0.93
		piece.CastShadow = false
	end)
end

-- Clients read the rest pose from "Base", because a piece that streams in late
-- or again may already have been moved.
local function tag(piece, motion, pivot, index)
	piece:SetAttribute("Motion", motion)
	piece:SetAttribute("Base", piece.CFrame)
	piece:SetAttribute("Pivot", pivot or piece.Position)
	piece:SetAttribute("Index", index or 1)
	CollectionService:AddTag(piece, "MapMotion")
end

-- Tags every piece whose name starts with `prefix`, using the nearest center.
local function tagGroups(prefix, centerName, motionOf)
	local centers = {}
	eachPiece(centerName, function(piece, index)
		centers[index] = piece
	end)
	for _, piece in ipairs(map:GetChildren()) do
		if piece:IsA("BasePart") and string.sub(piece.Name, 1, #prefix) == prefix then
			local best, distance = nil, math.huge
			for index, center in pairs(centers) do
				local gap = (center.Position - piece.Position).Magnitude
				if gap < distance then
					best, distance = index, gap
				end
			end
			if best then
				tag(piece, motionOf(centers[best]), centers[best].Position, best)
			end
		end
	end
end

local function tagMovingPieces()
	local function one(name, motion, pivotName)
		eachPiece(name, function(piece, index)
			local pivot = pivotName and map:FindFirstChild(pivotName)
			tag(piece, motion, pivot and pivot.Position, index)
		end)
	end
	one("event_crystal", "ForgeCrystal")
	one("event_containment_ring", "ForgeInnerRing", "event_crystal")
	one("event_gimbal_ring", "ForgeOuterRing", "event_crystal")
	one("event_pedestal_shard", "Shard")
	one("featured_stone_preview", "Featured")
	one("spawn_emblem_diamond", "Emblem")
	one("golden_egg", "Egg", "incubator_collar")
	one("golden_egg_band", "Egg", "incubator_collar")
	one("incubator_energy_ring", "EggScanner")
	one("mutation_core_crystal", "MutationCore")
	one("mutation_containment_ring", "MutationRing")
	one("bubbling_tank_fluid", "Tank")
	one("vent_glow", "Vent")
	one("tree_canopy", "Tree")
	one("waterfall_sheet", "Waterfall")
	eachPiece("waterfall_sheet", function(sheet, index)
		local pool = map:FindFirstChild(index == 1 and "waterfall_pool" or "waterfall_pool" .. index)
		sheet:SetAttribute("Toward", pool and pool.Position)
	end)
	tagGroups("eggshop_gear_", "eggshop_gear_disc", function()
		return "Gear"
	end)
	-- The exchange scale: the beam tips, the pans hang from its ends.
	local beam = map:FindFirstChild("scale_beam")
	if beam then
		tag(beam, "ScaleBeam")
		for _, name in ipairs({ "scale_chain", "scale_pan", "scale_sample_stone", "scale_coin_stack" }) do
			eachPiece(name, function(piece)
				tag(piece, "ScalePan", beam.Position)
			end)
		end
	end
end

task.defer(function()
	MapStyle.Apply(map)
	startMapAmbience()
	makeGlass()
	tagMovingPieces()
end)
