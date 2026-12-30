-- Puts the modeled buildings on the map: the shops, the Event Forge, the
-- factories, the landmarks and the market stands. The models are in ServerStorage.Models.Plaza, in their own frame: the
-- middle of the floor at 0, 0, 0 and the front along -Z.
--
-- What a model can contain:
--   meshes with Move, Pivot, Axis, Speed, Scale, Index: moving pieces, moved by
--     TransitConveyorVisuals on every client
--   meshes with Cloth: take the color of this copy
--   meshes with Pane: one of three groups of lit windows
--   "Solid": invisible blocks, the only thing players bump into
--   "Text...": plates for words
--   "Marks": attachments named Light and Smoke

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local Fixtures = require(script.Parent.Fixtures)
local Steampunk = require(script.Parent.Steampunk)

local PlazaModels = {}

local DARK_GLASS = Color3.fromRGB(30, 37, 52)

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

-- options: Color, Words = { [text plate] = words }, DarkPane = the group of
-- windows without light, Smoke = { rate, size, speed }
function PlazaModels.Place(parent, set, home, options)
	options = options or {}
	local words, smoke = options.Words, options.Smoke or { 2, 0.7, 1.4 }
	local models = ServerStorage.Models:FindFirstChild("Plaza")
	local template = models and models:FindFirstChild(set)
	if not template then
		warn("ServerStorage.Models.Plaza." .. set .. " is missing")
		return
	end
	local model = template:Clone()
	for _, piece in ipairs(model:GetChildren()) do
		piece.CFrame = home * piece.CFrame
		piece:SetAttribute("Modeled", true)
		if piece:GetAttribute("Cloth") and options.Color then
			piece.Color = options.Color
		end
		if piece:GetAttribute("Move") then
			startMoving(piece, home)
		end
		if options.DarkPane and piece:GetAttribute("Pane") == options.DarkPane then
			piece.Material, piece.Color = Enum.Material.SmoothPlastic, DARK_GLASS
		end
		local text = piece:GetAttribute("Words")
		if text then
			text = words and words[piece.Name] or text
			local gui = Fixtures.Canvas(model, piece.Size.X, piece.Size.Y, piece.CFrame)
			Fixtures.Text(gui, text, piece:GetAttribute("Hue"), 0.5, 0.5, 1, 1)
			piece:Destroy()
		end
	end
	for _, mark in ipairs(model.Marks:GetChildren()) do
		if mark.Name == "Smoke" then
			Steampunk.Smoke(mark, smoke[1], smoke[2], smoke[3])
		else
			CollectionService:AddTag(mark:FindFirstChildOfClass("PointLight"), "Decor")
		end
	end
	model.Parent = parent
	return model
end

return PlazaModels
