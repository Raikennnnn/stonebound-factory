-- Turns the imported map into the look of the concept art: real materials,
-- slimmer lamps, rails and signs, rocky cliffs instead of boxes, fuller trees,
-- working signs, and warmer light.

local Lighting = game:GetService("Lighting")
local ServerStorage = game:GetService("ServerStorage")

local Finish = require(script.Parent.Finish)
local TrackBuilder = require(script.Parent.TrackBuilder)
local Steampunk = require(script.Parent.Steampunk)
local Landmarks = require(script.Parent.Landmarks)
local Shops = require(script.Parent.Shops)
local MapPlace = require(script.Parent.MapPlace)

local MapStyle = {}

local V = Vector3.new
local SHIFT = MapPlace.Shift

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
		scaleAround({ pylon }, pylon.Position - V(0, pylon.Size.Y / 2, 0), V(0.5, 0.75, 0.5))
	end
end

-- The buildings, sized for players of about 5.5 studs. The imported ones had
-- counters twice as high as a player. Around is the point that stays in place
-- while a building shrinks; Move shifts it afterwards.
local GROUND = 22.6
local BUILDINGS = {
	-- Stone Gallery and Event Forge, closer to the spawn than before
	{ Patterns = { "^featured_stone" }, Around = V(-384, GROUND, -98.55) + SHIFT, Factor = 0.45, Move = V(-52, 0, 0) },
	{ Patterns = { "^spawn_path" }, Around = V(-555.05, GROUND, -98.55) + SHIFT, Factor = 0.6 },
	{ Patterns = { "^EventPlaza", "^event_" }, Around = V(-726, GROUND, -98.55) + SHIFT, Factor = 0.45, Move = V(30, 0, 0) },
	-- The rail on the way to the eggs was higher than a player.
	{ Patterns = { "^eggshop_causeway_rail" }, Around = V(-208, 23.3, -98.55) + SHIFT, Factor = V(1, 0.58, 1) },
	-- Shops: they keep their front edge, facing the plaza
	{ Patterns = { "^eggshop_platform_base" }, Around = V(-199, 23.4, -98.55) + SHIFT, Factor = V(0.52, 1, 0.52) },
	{ Patterns = { "^eggshop_[abdgpv]", "^eggshop_co", "^golden_egg", "^incubator_", "^pedestal_" }, Around = V(-192, GROUND, -98.55) + SHIFT, Factor = 0.42, Skip = "platform_base" },
	{ Patterns = { "^itemshop_", "^potion_", "^bubbling_", "^mutation_" }, Around = V(-914, GROUND, 9) + SHIFT, Factor = 0.42, Move = V(0, 0, -62) },
	{ Patterns = { "^exchange_", "^scale_", "^register_", "^bin_", "^icon_" }, Around = V(-914, GROUND, -180) + SHIFT, Factor = 0.42, Move = V(0, 0, 36) },
}
local function shrinkLandmarks(map)
	for _, building in ipairs(BUILDINGS) do
		local list = {}
		for _, pattern in ipairs(building.Patterns) do
			for _, piece in ipairs(pieces(map, pattern)) do
				if not (building.Skip and string.find(piece.Name, building.Skip)) and not table.find(list, piece) then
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
	for _, trunk in ipairs(pieces(map, "^tree_trunk")) do
		trunk.Size *= V(0.55, 1, 0.55)
	end
end

-- Runs last, when every lamp has its final size and place.
local function squareLamps(map)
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

local function placeRock(template, parent, size, frame, shade)
	local rock = template:Clone()
	rock.Name = "Crag"
	rock.Size = size
	rock.CFrame = frame
	rock.Color = Finish.Looks.Rock.Color:Lerp(Color3.new(0, 0, 0), shade)
	rock.Parent = parent
	return rock
end

-- Every cliff was one big box. Now it is a small group of crags.
local function carveCliffs(map)
	local template = rockTemplate()
	if not template then
		return
	end
	local random = Random.new(66)
	local folder = Instance.new("Model")
	folder.Name = "Cliffs"
	for _, box in ipairs(pieces(map, "^cliff_rock")) do
		local base = box.Position - V(0, box.Size.Y / 2, 0)
		local width = math.max(box.Size.X, box.Size.Z)
		local toward = (MapPlace.Middle - base) * V(1, 0, 1)
		local side = toward.Unit:Cross(Vector3.yAxis)
		for index, spot in ipairs({ { 0, 0, 1, 1.12 }, { -0.36, 0.1, 0.7, 0.8 }, { 0.38, 0.06, 0.62, 0.66 }, { 0.08, 0.3, 0.42, 0.34 } }) do
			local size = V(width * spot[3] * random:NextNumber(0.9, 1.1), box.Size.Y * spot[4] * random:NextNumber(0.92, 1.12), width * spot[3] * random:NextNumber(0.85, 1.05))
			local at = base + side * width * spot[1] + toward.Unit * width * spot[2] + V(0, size.Y * 0.42, 0)
			placeRock(template, folder, size, CFrame.new(at) * CFrame.Angles(0, random:NextNumber(0, 6.28), 0) * CFrame.Angles(random:NextNumber(-0.12, 0.12), 0, random:NextNumber(-0.12, 0.12)), random:NextNumber(0, 0.22) + index * 0.02)
		end
		box:Destroy()
	end
	for _, box in ipairs(pieces(map, "^waterfall_shoulder")) do
		local base = box.Position - V(0, box.Size.Y / 2, 0)
		for index, spot in ipairs({ { 1.25, 1.1 }, { 0.8, 0.72 } }) do
			local size = V(box.Size.X * spot[1], box.Size.Y * spot[2], box.Size.Z * spot[1])
			placeRock(template, folder, size, CFrame.new(base + V(0, size.Y * 0.42, (index - 1) * 14 * math.sign(MapPlace.Middle.Z - base.Z))) * CFrame.Angles(0, random:NextNumber(0, 6.28), 0), random:NextNumber(0.05, 0.2))
		end
		box:Destroy()
	end
	folder.Parent = map
end

-- Three tiers instead of one cone, and bushes around the feet.
local function growTrees(map)
	local template = rockTemplate()
	local random = Random.new(12)
	local folder = Instance.new("Model")
	folder.Name = "Greenery"
	for _, canopy in ipairs(pieces(map, "^tree_canopy")) do
		local size = canopy.Size
		local shade = random:NextNumber(0, 0.22)
		canopy.Size = size * V(0.8, 0.8, 0.8)
		canopy.Color = canopy.Color:Lerp(Color3.new(0, 0, 0), shade)
		for index, tier in ipairs({ { 0.62, 0.36 }, { 0.42, 0.68 } }) do
			local top = canopy:Clone()
			top:ClearAllChildren()
			top.Name = "tree_canopy_tier"
			top.Size = size * V(tier[1], 0.62, tier[1])
			top.CFrame = canopy.CFrame + V(0, size.Y * tier[2], 0)
			top.Color = canopy.Color:Lerp(Color3.fromRGB(140, 170, 90), index * 0.07)
			top.CanCollide = false
			top.Parent = folder
		end
		if template then
			for _ = 1, 2 do
				local angle, far = random:NextNumber(0, 6.28), random:NextNumber(5, 13)
				local foot = canopy.Position + V(math.cos(angle) * far, 0, math.sin(angle) * far)
				local hit = workspace:Raycast(foot + V(0, 40, 0), V(0, -140, 0))
				if hit and hit.Material == Enum.Material.Grass then
					local s = random:NextNumber(3, 6)
					local bush = placeRock(template, folder, V(s, s * 0.8, s), CFrame.new(hit.Position + V(0, s * 0.25, 0)) * CFrame.Angles(0, angle, 0), 0)
					bush.Name = "Bush"
					Finish.Set(bush, "Leaves")
					bush.Color = bush.Color:Lerp(Color3.fromRGB(150, 180, 80), random:NextNumber(0, 0.25))
				end
			end
		end
	end
	folder.Parent = map
end

---------------------------------------------------------------------------

-- Text on both faces of a thin plate.
local function write(plate, text, color, height)
	if not plate then
		return
	end
	local thinX = plate.Size.X < plate.Size.Z and plate.Size.X < plate.Size.Y
	local flat = plate.Size.Y < plate.Size.X and plate.Size.Y < plate.Size.Z and plate.Size.Y < 0.8
	local faces = flat and { Enum.NormalId.Top } or thinX and { Enum.NormalId.Left, Enum.NormalId.Right } or { Enum.NormalId.Front, Enum.NormalId.Back }
	for _, face in ipairs(faces) do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "SignText"
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 60
		gui.LightInfluence = 0.1
		gui.MaxDistance = 320
		gui.Parent = plate
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.Size = UDim2.fromScale(0.94, height or 0.7)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.TextColor3 = color
		label.Text = text
		label.Parent = gui
	end
end

local GOLD, CYAN, PALE = Color3.fromRGB(255, 208, 110), Color3.fromRGB(120, 228, 255), Color3.fromRGB(214, 224, 236)

local function letterSigns(map)
	local function on(name, text, color, height)
		write(map:FindFirstChild(name), text, color or GOLD, height)
	end
	on("event_board_title_text_plane", "EVENT FORGE", PALE)
	on("event_board_body_text_plane", "THE FORGE IS WARMING UP", CYAN, 0.4)
	on("eggshop_coming_soon_text_plane", "COMING SOON", CYAN, 0.5)
	on("register_readout_text_plane", "CLOSED", CYAN, 0.5)
end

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
	letterSigns(map)
	squareLamps(map)
	Steampunk.Build(map)
	Finish.DropSmallShadows(map)
	calmGlows(map)
	nightSky()
end

return MapStyle
