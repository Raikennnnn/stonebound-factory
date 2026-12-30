-- Puts the modeled buildings of the plaza on the map: the shops and the Event
-- Forge. The models are in ServerStorage.Models.Plaza, in their own frame: the
-- middle of the floor at 0, 0, 0 and the front along -Z.
--
-- What a model can contain:
--   meshes with Move, Pivot, Axis, Speed, Scale, Index: moving pieces, moved by
--     TransitConveyorVisuals on every client
--   meshes with Cloth: take the color of the shop
--   "Solid": invisible blocks, the only thing players bump into
--   "Text...": plates for words
--   "Marks": attachments named Light and Smoke

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local Fixtures = require(script.Parent.Fixtures)
local Steampunk = require(script.Parent.Steampunk)

local PlazaModels = {}

local function matches(name, patterns)
	for _, pattern in ipairs(patterns) do
		if string.find(name, pattern) then
			return true
		end
	end
	return false
end

-- Takes pieces of the first map out, by the start of their names.
function PlazaModels.Clear(map, patterns, keep)
	for _, piece in ipairs(map:GetChildren()) do
		if piece:IsA("BasePart") and matches(piece.Name, patterns) and not matches(piece.Name, keep) then
			piece:Destroy()
		end
	end
end

local function startMoving(piece, home)
	piece:SetAttribute("Motion", piece:GetAttribute("Move"))
	piece:SetAttribute("Base", piece.CFrame)
	piece:SetAttribute("Pivot", home:PointToWorldSpace(piece:GetAttribute("Pivot")))
	local axis = piece:GetAttribute("Axis")
	if axis then
		piece:SetAttribute("Axis", home:VectorToWorldSpace(axis))
	end
	CollectionService:AddTag(piece, "MapMotion")
end

-- words: { [text plate] = words } for the plates that are the same in all shops
function PlazaModels.Place(parent, set, home, color, words)
	local models = ServerStorage.Models:FindFirstChild("Plaza")
	local template = models and models:FindFirstChild(set)
	if not template then
		warn("ServerStorage.Models.Plaza." .. set .. " is missing")
		return
	end
	local model = template:Clone()
	for _, piece in ipairs(model:GetChildren()) do
		piece.CFrame = home * piece.CFrame
		if piece:GetAttribute("Cloth") and color then
			piece.Color = color
		end
		if piece:GetAttribute("Move") then
			startMoving(piece, home)
		end
		local text = piece:GetAttribute("Words")
		if text then
			text = words and words[piece.Name] or text
			local gui = Fixtures.Canvas(model, piece.Size.X, piece.Size.Y, piece.CFrame)[1]
			Fixtures.Text(gui, text, piece:GetAttribute("Hue"), 0.5, 0.5, 1, 1)
			piece:Destroy()
		end
	end
	for _, mark in ipairs(model.Marks:GetChildren()) do
		if mark.Name == "Smoke" then
			Steampunk.Smoke(mark, 2, 0.7, 1.4)
		else
			CollectionService:AddTag(mark:FindFirstChildOfClass("PointLight"), "Decor")
		end
	end
	model.Parent = parent
end

return PlazaModels
