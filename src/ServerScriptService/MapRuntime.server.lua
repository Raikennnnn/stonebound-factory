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
	piece:SetAttribute("Pivot", pivot)
	piece:SetAttribute("Index", index)
	CollectionService:AddTag(piece, "MapMotion")
end

local function tagMovingPieces()
	local function one(name, motion)
		eachPiece(name, function(piece, index)
			tag(piece, motion, piece.Position, index)
		end)
	end
	one("featured_stone_preview", "Featured")
	one("spawn_emblem_diamond", "Emblem")
	one("vent_glow", "Vent")
	one("tree_canopy", "Tree")
	one("waterfall_sheet", "Waterfall")
	eachPiece("waterfall_sheet", function(sheet, index)
		local pool = map:FindFirstChild(index == 1 and "waterfall_pool" or "waterfall_pool" .. index)
		sheet:SetAttribute("Toward", pool and pool.Position)
	end)
end

task.defer(function()
	MapStyle.Apply(map)
	startMapAmbience()
	makeGlass()
	tagMovingPieces()
end)
