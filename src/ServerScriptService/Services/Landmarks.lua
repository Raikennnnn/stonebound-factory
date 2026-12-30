-- The three landmarks of the plaza: the Stone Gallery (a shell with three bell
-- jars), the spawn circle with its arch, clock and direction post, and the Hall
-- of Fame with its podium. They take the place of the imported blocky versions.
--
-- The models are placed by PlazaModels, each in its own frame: the front looks
-- along -Z, +X is on the left of someone standing in front of it, and Y = 0 is
-- the plaza floor.

local Fixtures = require(script.Parent.Fixtures)
local PlazaModels = require(script.Parent.PlazaModels)

local Landmarks = {}

local CF = CFrame.new
local rgb = Color3.fromRGB
local FLOOR = 23.05
local SHIFT = require(script.Parent.MapPlace).Shift
local GOLD, PALE = rgb(255, 208, 110), rgb(214, 224, 236)
local canvas, text = Fixtures.Canvas, Fixtures.Text

local function angles(x, y, z)
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

local function place(map, set, name, home, words)
	local model = PlazaModels.Place(map, set, home, { Words = words })
	if model then
		model.Name = name
	end
	return model
end

local function sign(parent, words, foot)
	PlazaModels.Place(parent, "StandSign", foot, { Words = { TextName = words, TextNameBack = words } })
end

---------------------------------------------------------------------------

local function buildGallery(map)
	local home = CF(-436, FLOOR, -98.55) + SHIFT
	local parent = place(map, "Gallery", "StoneGallery", home)
	-- The turning stones are drawn by each client at these pieces, in the jars.
	local heart = home * CF(0, 1.65, 3)
	for index, angle in ipairs({ 58, 0, -58 }) do
		local stone = map:FindFirstChild("featured_stone_preview" .. (index == 1 and "" or index))
		if stone then
			local factor = 0.34 / (stone:GetAttribute("Scale") or 1)
			stone.Size *= factor
			stone:SetAttribute("Scale", 0.34)
			stone.CFrame = CF((heart * angles(0, angle, 0) * CF(0, 4.35, 7.4)).Position)
			stone.CanCollide = false
		end
	end
	sign(parent, "STONE GALLERY", CF(-473.5, FLOOR, -123.8) + SHIFT)
end

local function buildSpawn(map)
	local home = CF(-555.05, FLOOR, -98.55) + SHIFT
	local parent = place(map, "Spawn", "SpawnCircle", home)
	-- The gem keeps the name, sound and light of the old one, so clients still
	-- lift and turn it.
	local setting = PlazaModels.Place(map, "SpawnGem", home * CF(0, 2.7, 0))
	local gem = setting and setting:FindFirstChildOfClass("MeshPart")
	local old = map:FindFirstChild("spawn_emblem_diamond")
	if gem then
		gem.Name = "spawn_emblem_diamond"
		gem.Color, gem.Material = rgb(64, 190, 206), Enum.Material.Glass
		gem.Reflectance, gem.Transparency = 0.16, 0.08
		gem:SetAttribute("Scale", 0.6)
		if old then
			for _, child in ipairs(old:GetChildren()) do
				child.Parent = gem
			end
			old:Destroy()
		end
		gem.Parent = map
		setting:Destroy()
	end
	PlazaModels.Place(parent, "Arch", home * CF(0, 0, 40.35))
	-- Beside the way in, so it never hides the name on the arch
	PlazaModels.Place(parent, "SignPost", home * CF(20, 1.95, -18))
end

---------------------------------------------------------------------------
-- Hall of Fame
---------------------------------------------------------------------------

local MEDALS = { rgb(255, 200, 84), rgb(206, 214, 226), rgb(204, 128, 78) }

local function boardFace(parent, frame, width, height, title)
	local gui = canvas(parent, width, height, frame)
	-- Heights in studs from the top, so every board reads the same.
	local function y(studs)
		return studs / height
	end
	text(gui, title, GOLD, 0.5, y(2.75), 0.86, y(1.15))
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(0.5, y(3.65))
	line.Size = UDim2.new(0.8, 0, 0, 5)
	line.BackgroundColor3 = rgb(158, 112, 52)
	line.BorderSizePixel = 0
	line.Parent = gui
	for rank, color in ipairs(MEDALS) do
		local at = y(3.4 + rank * 1.55)
		local medal = Instance.new("Frame")
		medal.AnchorPoint = Vector2.new(0.5, 0.5)
		medal.Position = UDim2.fromScale(0.17, at)
		medal.Size = UDim2.fromOffset(66, 66)
		medal.BackgroundColor3 = color
		medal.Parent = gui
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = medal
		text(medal, tostring(rank), rgb(30, 24, 20), 0.5, 0.5, 0.7, 0.7)
		local empty = Instance.new("Frame")
		empty.AnchorPoint = Vector2.new(0, 0.5)
		empty.Position = UDim2.fromScale(0.3, at)
		empty.Size = UDim2.new(0.58, 0, 0, 46)
		empty.BackgroundColor3 = rgb(40, 46, 62)
		empty.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 14)
		corner.Parent = empty
	end
	text(gui, "COMING SOON", PALE, 0.5, y(9.5), 0.72, y(0.62))
end

local function buildHall(map)
	local home = CF(-637, FLOOR, -98.55) * angles(0, -90, 0) + SHIFT
	local parent = place(map, "Hall", "HallOfFame", home)
	-- The boards stand on a circle around a point in front of the hall.
	local bend = 34
	local eye = home * CF(0, 0, -bend)
	for index, title in ipairs({ "RICHEST", "LUCKIEST", "COLLECTORS", "REFITTERS", "ROLLERS" }) do
		local side = index - 3
		local height = 13.4 - math.abs(side) * 0.9
		local foot = eye * angles(0, -side * 15.5, 0) * CF(0, 2.7, bend)
		boardFace(parent, foot * CF(0, (height - 0.5) / 2, -0.54), 6.9, height - 0.5, title)
	end
end

---------------------------------------------------------------------------

local OLD = {
	"^FeaturedStoneShowcase", "^vault_", "^chamber_", "^offer_plate", "^refresh_timer",
	"^spawn_ring", "^spawn_inner", "^spawn_plinth", "^spawn_deck", "^spawn_lamp", "^spawn_emblem_f", "^spawn_path_%a+_marker",
	"^gantry_", "^direction_", "^leaderboard_", "^podium_", "^board_", "^sign_",
}

-- The signs beside the lots and the Event Forge, two-sided.
local function buildSigns(map)
	local parent = Instance.new("Model")
	parent.Name = "Signs"
	parent.Parent = map
	for index, x in ipairs({ -414.2, -630.2, -846.2 }) do
		sign(parent, "FACTORY LOT " .. index, CF(x, FLOOR, 43.4) + SHIFT)
	end
	for index, x in ipairs({ -416.9, -632.9, -848.9 }) do
		sign(parent, "FACTORY LOT " .. index + 3, CF(x, FLOOR, -240.5) * angles(0, 180, 0) + SHIFT)
	end
	sign(parent, "EVENT FORGE", CF(-731.5, FLOOR, -127.8) + SHIFT)
end

function Landmarks.Build(map)
	for _, piece in ipairs(map:GetChildren()) do
		if piece:IsA("BasePart") then
			for _, pattern in ipairs(OLD) do
				if string.find(piece.Name, pattern) then
					piece:Destroy()
					break
				end
			end
		end
	end
	for _, build in ipairs({ buildSpawn, buildGallery, buildHall, buildSigns }) do
		local ok, problem = xpcall(build, debug.traceback, map)
		if not ok then
			warn("[Landmarks]", problem)
		end
	end
end

return Landmarks
