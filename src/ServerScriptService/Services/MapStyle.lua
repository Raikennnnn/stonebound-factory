-- Turns the imported map into the look of the concept art: real materials,
-- slimmer lamps, rails and signs, rocky cliffs instead of boxes, fuller trees,
-- working signs, and warmer light.

local Lighting = game:GetService("Lighting")
local ServerStorage = game:GetService("ServerStorage")

local Finish = require(script.Parent.Finish)
local MapPieces = require(script.Parent.MapPieces)
local TrackBuilder = require(script.Parent.TrackBuilder)
local Steampunk = require(script.Parent.Steampunk)
local Landmarks = require(script.Parent.Landmarks)
local Shops = require(script.Parent.Shops)
local Skyline = require(script.Parent.Skyline)
local MapPlace = require(script.Parent.MapPlace)

local MapStyle = {}

local V = Vector3.new
local SHIFT = MapPlace.Shift
local LAND = 20.7 -- the grass around the lots

local function stemOf(name)
	return (string.gsub(name, "%d+$", ""))
end

local function pieces(map, pattern)
	local list = {}
	for _, piece in ipairs(map:GetChildren()) do
		if piece:IsA("BasePart") and string.find(piece.Name, pattern) then
			table.insert(list, piece)
		end
	end
	return list
end

-- Shrinks pieces around one point. factor: a number, or a Vector3 per axis.
local function scaleAround(list, pivot, factor)
	factor = type(factor) == "number" and Vector3.one * factor or factor
	for _, piece in ipairs(list) do
		piece.Size *= factor
		piece.CFrame = CFrame.new(pivot + (piece.Position - pivot) * factor) * piece.CFrame.Rotation
		-- Clients shrink the movements of a piece by the same amount.
		piece:SetAttribute("Scale", (piece:GetAttribute("Scale") or 1) * factor.Y)
		for _, light in ipairs(piece:GetChildren()) do
			if light:IsA("PointLight") then
				light.Range *= math.max(0.5, factor.Y)
				light.Brightness *= 0.55 + 0.45 * factor.Y
			end
		end
	end
end

---------------------------------------------------------------------------

-- Rails and their lamps were as thick as a player.
local function slimRails(map)
	local bases = {}
	local function key(piece)
		return string.format("%d,%d", math.floor(piece.Position.X + 0.5), math.floor(piece.Position.Z + 0.5))
	end
	for _, plinth in ipairs(pieces(map, "_lamp_plinth%d*$")) do
		bases[key(plinth)] = plinth.Position - V(0, plinth.Size.Y / 2, 0)
	end
	for _, piece in ipairs(pieces(map, "_lamp_[pco]%a+%d*$")) do
		local base = bases[key(piece)]
		if base then
			scaleAround({ piece }, base, 0.5)
		end
	end
	for _, piece in ipairs(map:GetChildren()) do
		if piece:IsA("BasePart") and string.find(piece.Name, "_rail_") and not string.find(piece.Name, "_lamp_") then
			local stem = stemOf(piece.Name)
			if string.find(stem, "_post$") then
				piece.Size *= V(0.6, 1, 0.6)
			elseif string.find(stem, "_top_rail$") or string.find(stem, "_mid_rail$") or string.find(stem, "_kick$") then
				local s = piece.Size
				piece.Size = s.X > s.Z and s * V(1, 0.65, 0.6) or s * V(0.6, 0.65, 1)
			end
		end
	end
	for _, pylon in ipairs(pieces(map, "^lot_corner_pylon")) do
		MapPieces.Place(map, "Pier", CFrame.new(pylon.Position - V(0, pylon.Size.Y / 2, 0)))
		pylon:Destroy()
	end
end

-- The buildings, sized for players of about 5.5 studs. The imported ones had
-- counters twice as high as a player. Around is the point that stays in place
-- while a building shrinks; Move shifts it afterwards.
local GROUND = 22.6
local BUILDINGS = {
	-- Stone Gallery, closer to the spawn than before
	{ Patterns = { "^featured_stone" }, Around = V(-384, GROUND, -98.55) + SHIFT, Factor = 0.45, Move = V(-52, 0, 0) },
	{ Patterns = { "^spawn_path" }, Around = V(-555.05, GROUND, -98.55) + SHIFT, Factor = 0.6 },
	-- The rail on the way to the eggs was higher than a player.
	{ Patterns = { "^eggshop_causeway_rail" }, Around = V(-208, 23.3, -98.55) + SHIFT, Factor = V(1, 0.58, 1) },
	{ Patterns = { "^eggshop_platform_base" }, Around = V(-199, 23.4, -98.55) + SHIFT, Factor = V(0.52, 1, 0.52) },
}
local function shrinkLandmarks(map)
	for _, building in ipairs(BUILDINGS) do
		local list = {}
		for _, pattern in ipairs(building.Patterns) do
			for _, piece in ipairs(pieces(map, pattern)) do
				if not table.find(list, piece) then
					table.insert(list, piece)
				end
			end
		end
		scaleAround(list, building.Around, building.Factor)
		if building.Move then
			for _, piece in ipairs(list) do
				piece.CFrame += building.Move
			end
		end
	end
	for index = 1, 4 do
		local suffix = index == 1 and "" or tostring(index)
		local stack = map:FindFirstChild("stack_body" .. suffix)
		if stack then
			local base = stack.Position - V(0, stack.Size.Y / 2, 0)
			local near = {}
			for _, piece in ipairs(pieces(map, "^stack_")) do
				if (piece.Position * V(1, 0, 1) - base * V(1, 0, 1)).Magnitude < 20 then
					table.insert(near, piece)
				end
			end
			scaleAround(near, base, V(0.3, 0.55, 0.3))
			-- They stood right in front of the signs of lots 3 and 6.
			if base.X - SHIFT.X < -800 then
				for _, piece in ipairs(near) do
					piece.CFrame += V(-32, 0, 0)
				end
			end
		end
	end
	-- Floor vents, each around its own frame
	local vents = pieces(map, "^vent_")
	for _, frame in ipairs(pieces(map, "^vent_frame")) do
		local middle, near = frame.Position, {}
		for _, piece in ipairs(vents) do
			if (piece.Position - middle).Magnitude < 20 then
				table.insert(near, piece)
			end
		end
		scaleAround(near, middle * V(1, 0, 1) + V(0, GROUND + 0.4, 0), V(0.5, 0.7, 0.5))
	end
end

-- Runs last, when every lamp has its final size and place.
local function squareLamps(map)
	MapPieces.RailLamps(map)
	for _, piece in ipairs(map:GetChildren()) do
		local stem = stemOf(piece.Name)
		if piece:IsA("BasePart") and (string.find(stem, "_lamp_orb$") or string.find(stem, "_lamp$")) then
			Finish.SquareLamp(piece)
		end
	end
end

-- Markings that lay inside other floors and flickered.
local function clearZones(map)
	for _, pattern in ipairs({ "^upgrade_zone_", "^starter_zone_", "^reserve_zone_", "^lot_service_lane", "^plaza_seam_" }) do
		for _, piece in ipairs(pieces(map, pattern)) do
			piece:Destroy()
		end
	end
end

-- Fine joints between the floor slabs, slightly above the floor.
local function layJoints(map)
	local deck = map:FindFirstChild("plaza_deck")
	if not deck then
		return
	end
	local folder = Instance.new("Model")
	folder.Name = "FloorJoints"
	local top = deck.Position.Y + deck.Size.Y / 2 + 0.01
	local function joint(size, x, z)
		local line = Finish.Part(folder, "Joint", size, CFrame.new(x, top, z), "Dark")
		line.CanCollide, line.CanQuery, line.CanTouch = false, false, false
		line.CastShadow = false
	end
	for x = -8, 8 do
		joint(V(0.22, 0.04, deck.Size.Z), deck.Position.X + x * 38, deck.Position.Z)
	end
	for z = -11, 11 do
		joint(V(deck.Size.X, 0.04, 0.22), deck.Position.X, deck.Position.Z + z * 36)
	end
	folder.Parent = map
end

---------------------------------------------------------------------------

local function rockTemplate()
	local models = ServerStorage:FindFirstChild("Models")
	local lot = models and models:FindFirstChild("PlayerLot")
	local boulder = lot and lot:FindFirstChild("boulder", true)
	if not boulder then
		return nil
	end
	local rock = boulder:Clone()
	rock:ClearAllChildren()
	rock.Anchored = true
	rock.CanTouch = false
	Finish.Set(rock, "Rock")
	return rock
end

-- The waterfalls stood sideways between two boxes, with their pools under the
-- grass. Now each one falls toward the plaza, between crags.
local FALLS_X, FALL = 512, V(37, 62, 6) -- from the middle of the plaza; the size of the water
local function setFalls(map, folder, random)
	for _, box in ipairs(pieces(map, "^waterfall_shoulder")) do
		box:Destroy()
	end
	for _, sheet in ipairs(pieces(map, "^waterfall_sheet")) do
		local number = string.match(sheet.Name, "%d*$")
		local side = math.sign(sheet.Position.X - MapPlace.Middle.X)
		local toPlaza = V(-side, 0, 0)
		local foot = V(MapPlace.Middle.X + side * FALLS_X, LAND, sheet.Position.Z)
		sheet.Size = FALL
		sheet.CFrame = CFrame.lookAlong(foot + V(0, FALL.Y / 2, 0), toPlaza)
		for name, height in pairs({ waterfall_pool = 0.4, waterfall_pool_rim = 0.1 }) do
			local pool = map:FindFirstChild(name .. number)
			if pool then
				local wide = name == "waterfall_pool" and 46 or 52
				pool.Size = V(wide, pool.Size.Y, wide)
				pool.CFrame = CFrame.new(foot + toPlaza * 24 + V(0, height, 0))
			end
		end
		for _, spot in ipairs({ { -37, 1, 0.92 }, { 37, 1, 0.84 }, { 0, -28, 1 } }) do
			local base = foot + V(0, 0, spot[1]) + toPlaza * spot[2]
			MapPieces.Place(folder, "Shoulder", CFrame.lookAlong(base, toPlaza) * CFrame.Angles(0, random:NextNumber(-0.12, 0.12), 0), V(0.9, spot[3], 0.9))
		end
	end
end

local function besideFalls(map, position)
	for _, sheet in ipairs(pieces(map, "^waterfall_sheet")) do
		local offset = position - sheet.Position
		if math.abs(offset.X) < 75 and math.abs(offset.Z) < 66 then
			return true
		end
	end
	return false
end

-- Every cliff was one big box. Now it is one of three groups of crags, looking
-- at the plaza, and as high as the box was.
local function carveCliffs(map)
	local random = Random.new(66)
	local folder = Instance.new("Model")
	folder.Name = "Cliffs"
	local sets = { "CragA", "CragB", "CragC" }
	for index, box in ipairs(pieces(map, "^cliff_rock")) do
		local offset = (MapPlace.Middle - box.Position) * V(1, 0, 1)
		-- Straight ahead along the sides of the map, diagonal in its corners.
		local facing = offset
		if math.abs(offset.X) > math.abs(offset.Z) * 1.3 then
			facing = V(offset.X, 0, 0)
		elseif math.abs(offset.Z) > math.abs(offset.X) * 1.3 then
			facing = V(0, 0, offset.Z)
		end
		local base = V(box.Position.X, LAND, box.Position.Z)
		local tall = math.max(box.Position.Y + box.Size.Y / 2 - LAND, 34) * random:NextNumber(1.1, 1.35)
		local wide = math.max(box.Size.X, box.Size.Z) * random:NextNumber(1.12, 1.28)
		local scale = V(wide / 108, tall / 99, math.clamp(wide / 108, 0.9, 1.2))
		local model = MapPieces.Place(folder, sets[(index + random:NextInteger(0, 1)) % 3 + 1], CFrame.lookAlong(base, facing) * CFrame.Angles(0, random:NextNumber(-0.14, 0.14), 0), scale)
		if model then
			local shade = random:NextNumber(0, 0.2)
			for _, piece in ipairs(model:GetChildren()) do
				if piece.Name == "Plaza_Cliff" then
					piece.Color = piece.Color:Lerp(Color3.new(0, 0, 0), shade)
				elseif piece.Name == "Plaza_Aether" then
					-- As calm as the other crystals on the land
					Finish.Set(piece, "Cyan")
				end
			end
			box:Destroy()
		end
	end
	setFalls(map, folder, random)
	folder.Parent = map
end

-- Modeled pines where the first map had a cone on a post, and bushes around them.
local function growTrees(map)
	local template = rockTemplate()
	local random = Random.new(12)
	local folder = Instance.new("Model")
	folder.Name = "Greenery"
	local spots = {}
	for _, trunk in ipairs(pieces(map, "^tree_trunk")) do
		if not besideFalls(map, trunk.Position) then
			table.insert(spots, { Foot = trunk.Position - V(0, trunk.Size.Y / 2, 0), Tall = trunk.Size.Y })
		end
	end
	for _, piece in ipairs(pieces(map, "^tree_")) do
		piece:Destroy()
	end
	for _, spot in ipairs(spots) do
		MapPieces.Pine(map, spot.Foot, 30 + spot.Tall * random:NextNumber(0.75, 1), random)
		if template then
			for _ = 1, 2 do
				local angle, far = random:NextNumber(0, 6.28), random:NextNumber(5, 13)
				local foot = spot.Foot + V(math.cos(angle) * far, 0, math.sin(angle) * far)
				local hit = workspace:Raycast(foot + V(0, 60, 0), V(0, -120, 0))
				if hit and hit.Material == Enum.Material.Grass then
					local s = random:NextNumber(3, 6)
					local bush = template:Clone()
					bush.Name = "Bush"
					bush.Size = V(s, s * 0.8, s)
					bush.CFrame = CFrame.new(hit.Position + V(0, s * 0.25, 0)) * CFrame.Angles(0, angle, 0)
					Finish.Set(bush, "Leaves")
					bush.Color = bush.Color:Lerp(Color3.fromRGB(150, 180, 80), random:NextNumber(0, 0.25))
					bush.Parent = folder
				end
			end
		end
	end
	folder.Parent = map
end

---------------------------------------------------------------------------

-- The coloured floor lights become gas light, except at the Event Forge.
local function calmGlows(map)
	for _, light in ipairs(map:GetDescendants()) do
		if light:IsA("PointLight") and (light.Name == "MapLifeGlow" or light.Name == "MapAmbientGlow") then
			local hue, saturation = light.Color:ToHSV()
			if hue > 0.45 and hue < 0.6 then
				light.Color = Color3.fromRGB(255, 190, 116)
			else
				light.Color = Color3.fromHSV(hue, saturation * 0.7, 1)
			end
			light.Brightness *= 0.6
		end
	end
end

-- A clear, bright night: stars, a big moon, thin clouds, blue moonlight, and
-- warm lamps against it.
local function nightSky()
	local old = Lighting:FindFirstChildOfClass("Sky")
	if old then
		old:Destroy()
	end
	local sky = Instance.new("Sky")
	sky.Name = "StarrySky"
	sky.StarCount = 5000
	sky.MoonAngularSize = 16
	sky.SunAngularSize = 0
	sky.CelestialBodiesShown = true
	sky.Parent = Lighting

	Lighting.ClockTime = 2.4
	Lighting.GeographicLatitude = 38
	Lighting.Brightness = 2.6
	Lighting.Ambient = Color3.fromRGB(104, 104, 124)
	Lighting.OutdoorAmbient = Color3.fromRGB(146, 156, 196)
	Lighting.ColorShift_Top = Color3.fromRGB(24, 32, 56)
	Lighting.ExposureCompensation = 0.55
	Lighting.FogEnd = 100000
	local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if grade then
		grade.TintColor = Color3.fromRGB(255, 248, 238)
		grade.Saturation = 0.04
		grade.Contrast = 0.1
		grade.Brightness = 0.02
	end
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Intensity, bloom.Size, bloom.Threshold = 0.18, 16, 1.4
	end
	local focus = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if focus then
		focus.NearIntensity, focus.FarIntensity, focus.FocusDistance, focus.InFocusRadius = 0, 0.08, 60, 220
	end
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		air.Density, air.Haze, air.Glare, air.Offset = 0.24, 1.7, 0, 0.25
		air.Color = Color3.fromRGB(112, 138, 206)
		air.Decay = Color3.fromRGB(58, 74, 132)
	end
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.36
	clouds.Density = 0.14
	clouds.Color = Color3.fromRGB(120, 132, 168)
	clouds.Parent = workspace.Terrain
end

function MapStyle.Apply(map)
	if map:GetAttribute("Styled") then
		return
	end
	map:SetAttribute("Styled", true)
	Finish.Apply(map)
	clearZones(map)
	slimRails(map)
	shrinkLandmarks(map)
	Landmarks.Build(map)
	Shops.Build(map)
	TrackBuilder.Build(map)
	layJoints(map)
	carveCliffs(map)
	growTrees(map)
	squareLamps(map)
	Steampunk.Build(map)
	Skyline.Build(map)
	Finish.DropSmallShadows(map)
	calmGlows(map)
	nightSky()
end

return MapStyle
