-- Builds a model for every stone that has no hand-made one yet, from a recipe
-- of colors and features. Bodies reuse the imported Common stone meshes.
--
-- To replace a generated stone, put a real Model named after it (for example
-- "Blue Quartz") anywhere under ServerStorage.Models.Stones. It is then used
-- everywhere and the recipe is ignored.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local StoneModelBuilder = {}

local TARGET_SIZE = 2.8 -- longest side in studs, same as the imported stones
local BRASS, GOLD, SILVER = "#C08A35", "#FFC93C", "#D5DEEA"
local FRONT = Vector3.new(0.45, 0.25, 1).Unit -- the side the UI camera sees

-- Body: Iron, Coal, Nodule, Pebble and Shard are imported meshes, Orb is a
-- ball, Prism is one large crystal, Cluster is crystals growing from a rock.
local RECIPES = {
	-- Rare (from the concept art)
	BlueQuartz = { Body = "Cluster", Color = "#5AAEF5", Rock = "#3A4252" },
	MossAgate = { Body = "Pebble", Scale = { 1, 1.7, 1 }, Color = "#9CAA8A", Veins = "#2F5230", PlainVeins = true },
	AmberGearstone = { Body = "Iron", Color = "#F0A020", Glass = 0.3, Gear = BRASS },
	SilverGeode = { Body = "Coal", Color = "#4A4C54", Geode = "#DDE8F5" },
	SteamOpal = { Body = "Pebble", Scale = { 1, 1.7, 1 }, Color = "#F3E9E0", Veins = "#A8E8F0", PlainVeins = true, Motes = "#F7C8E8" },
	CobaltCrystal = { Body = "Cluster", Color = "#1E3CF0", Rock = "#2C303C" },
	-- Epic (from the concept art)
	EmberGeode = { Body = "Coal", Color = "#2A2224", Veins = "#FF5A14", Geode = "#FF9A1E", GlowGeode = true },
	FrostCrystal = { Body = "Cluster", Color = "#CDEBFF", Rock = "#3C6CC0" },
	Stormglass = { Body = "Iron", Color = "#1E2036", Veins = "#6F8CFF" },
	RunedGranite = { Body = "Iron", Scale = { 0.95, 1.3, 0.9 }, Color = "#5B5550", Runes = "#35D6FF" },
	ManaOre = { Body = "Coal", Color = "#4A2F73", Veins = "#C04CFF", Spikes = { "#49D9FF" } },
	BrassheartQuartz = { Body = "Iron", Scale = { 0.9, 1.25, 0.9 }, Color = "#D8BC86", Gear = BRASS, Core = "#4FF5E0" },
	-- Legendary
	Sunstone = { Body = "Nodule", Color = "#F59B23", Veins = "#FFD84A", Spikes = { "#FFD24A" } },
	Moonstone = { Body = "Orb", Color = "#DDE3F5", Rings = { SILVER }, Motes = "#BFD4FF" },
	DragonforgeOre = { Body = "Coal", Color = "#3B1512", Veins = "#FF3A10", Spikes = { "#8A1F14" } },
	PhoenixGeode = { Body = "Coal", Color = "#6B2A12", Geode = "#FFB020", GlowGeode = true, Crown = "#FF5A1E" },
	Titanstone = { Body = "Iron", Color = "#8C97A5", Metal = true, Runes = "#E8F4FF", Rings = { "#5F6B7A" } },
	RoyalAetherite = { Body = "Cluster", Color = "#8A4CFF", Rock = "#D9AE45", Rings = { GOLD } },
	-- Mythical
	LeviathanPearlstone = { Body = "Orb", Color = "#CFF5F0", Metal = true, Spikes = { "#2FA8A0" } },
	WorldrootEmerald = { Body = "Cluster", Color = "#1FD068", Rock = "#5A3A20", Motes = "#9CFF7A" },
	OracleOpal = { Body = "Orb", Color = "#E9D8FF", Eye = "#A04CFF", Rings = { GOLD } },
	AstralAdamant = { Body = "Iron", Color = "#2A2A5C", Spikes = { "#8FB4FF" }, Motes = "#FFFFFF" },
	ChimeraCore = { Body = "Coal", Color = "#7A2E3A", Spikes = { "#3FE07A", "#FF8A2A", "#4AA8FF" }, Core = "#FFE04A" },
	CelestialLodestone = { Body = "Nodule", Color = "#24305E", Rings = { "#FFE9A8", "#8FB4FF" }, Core = "#FFF5CF" },
	-- Secret
	WhisperingVoidstone = { Body = "Orb", Color = "#08060F", Rings = { "#7A3CFF" }, GlowRings = true, Motes = "#B88CFF" },
	HiddenGearheart = { Body = "Coal", Color = "#2E2A2A", Gear = BRASS, Core = "#FF3A4A" },
	PhantomPrism = { Body = "Prism", Color = "#C8B8FF", Glass = 0.45, Motes = "#E9E0FF" },
	EclipseFragment = { Body = "Orb", Color = "#0A0A12", Corona = "#FFB53A" },
	ForbiddenLodestone = { Body = "Iron", Color = "#3A0E18", Veins = "#FF1E46", Rings = { "#1A1A1E" } },
	SilentSingularity = { Body = "Orb", Color = "#020204", Corona = "#FFFFFF", Rings = { "#7FD0FF", "#FFFFFF" }, GlowRings = true },
	-- Godly
	SeraphicSunCore = { Body = "Orb", Color = "#FFE27A", Glow = true, Spikes = { GOLD }, Rings = { "#FFF3C4" } },
	DivineGearstone = { Body = "Nodule", Color = "#F3EBD8", Gear = GOLD, Rings = { GOLD } },
	HeavenforgedCrystal = { Body = "Cluster", Color = "#FFF6D0", Rock = "#D9B65A", Rings = { "#FFFFFF" }, GlowRings = true },
	CreatorKeystone = { Body = "Iron", Scale = { 0.95, 1.3, 0.9 }, Color = "#E6D9B8", Runes = "#FFB01E", Crown = GOLD },
	OmniscientOpal = { Body = "Orb", Color = "#F5F0FF", Eye = "#35C8FF", Rings = { GOLD, "#C8B8FF" } },
	ThroneheartAetherite = { Body = "Cluster", Color = "#FF5AA0", Rock = "#E0B84A", Motes = "#FFD0E4" },
	-- Arcane
	ChronomancerQuartz = { Body = "Prism", Color = "#6FE3FF", Glass = 0.2, Gear = GOLD, Rings = { GOLD } },
	SpellboundCogstone = { Body = "Nodule", Color = "#3A2A6A", Gear = "#7AF5E0", Motes = "#B88CFF" },
	MysticAetherite = { Body = "Cluster", Color = "#3FF0C8", Rock = "#2A1F4A", Motes = "#3FF0C8" },
	AlchemistStarstone = { Body = "Orb", Color = "#9BFF5A", Glass = 0.2, Spikes = { GOLD } },
	EnchantedBrassCore = { Body = "Orb", Color = "#C58A32", Metal = true, Runes = "#50FFE0", Rings = { "#50FFE0" }, GlowRings = true },
	SorcererSteamglass = { Body = "Iron", Color = "#7A4CFF", Glass = 0.35, Core = "#E0B8FF", Motes = "#E0B8FF" },
	-- Clockwork
	SovereignCogstone = { Body = "Nodule", Color = "#A8752C", Metal = true, Gear = GOLD, Crown = GOLD },
	BrassTimecore = { Body = "Orb", Color = BRASS, Metal = true, Core = "#FFE7A0", Rings = { BRASS, SILVER } },
	PendulumPrism = { Body = "Prism", Color = "#FFB84A", Glass = 0.2, Rings = { BRASS } },
	SteamheartOre = { Body = "Coal", Color = "#6A5040", Veins = "#FF9A3C", Gear = "#B8683A" },
	AutomatonSoulstone = { Body = "Iron", Color = "#8A8F98", Metal = true, Gear = BRASS, Core = "#3CF0FF" },
	GrandmasterGeargem = { Body = "Cluster", Color = "#FF3F5A", Rock = BRASS, Gear = GOLD },
	-- Runeforged
	EmberRuneCore = { Body = "Orb", Color = "#3A1410", Runes = "#FF7A1E", Rings = { "#FF5A1E" }, GlowRings = true },
	FrostRuneCrystal = { Body = "Prism", Color = "#BFEFFF", Glass = 0.1, Runes = "#2F8CFF", Motes = "#FFFFFF" },
	StormScribedStone = { Body = "Iron", Scale = { 0.95, 1.3, 0.9 }, Color = "#2B2F45", Veins = "#5A7CFF", Runes = "#FFE84A" },
	BloodironGlyphstone = { Body = "Iron", Color = "#5A1218", Metal = true, Runes = "#FF2A3A" },
	ElderRuneheart = { Body = "Coal", Color = "#2F4A32", Runes = "#7CFF8A", Motes = "#7CFF8A", Crown = "#5A8A4A" },
	RuneforgeNexus = { Body = "Nodule", Color = "#3B2A24", Runes = "#FF7A1E", Rings = { "#FF5A1E", BRASS, "#FFB53A" } },
	-- Aetherbound
	AetherCrownstone = { Body = "Nodule", Color = "#BFF0FF", Core = "#5AF0FF", Crown = GOLD, Rings = { "#FFFFFF" } },
	InfiniteSkycore = { Body = "Orb", Color = "#5AB8FF", Glow = true, Rings = { "#FFFFFF", "#BFE6FF", GOLD } },
	CelestialEngineHeart = { Body = "Nodule", Color = "#E8EEFF", Metal = true, Gear = GOLD, Core = "#5AF0FF", Rings = { "#8FB4FF" } },
	StarfurnaceCrystal = { Body = "Cluster", Color = "#FFD05A", Glow = true, Rock = "#2A2036", Rings = { "#FF7A1E" }, GlowRings = true },
	EternityGearstone = { Body = "Orb", Color = "#E9F4FF", Metal = true, Gear = GOLD, Rings = { GOLD, "#5AF0FF" } },
	StoneboundPrime = { Body = "Iron", Color = "#F4F8FF", Veins = "#5AF0FF", Core = "#5AF0FF", Crown = GOLD, Rings = { GOLD, "#5AF0FF" }, Motes = "#FFFFFF" },
}

local MESH_SOURCES = {
	Iron = "Ironstone",
	Coal = "Coal Chunk",
	Nodule = "Copper Nodule",
	Pebble = "River Pebble",
	Shard = "Slate Shard",
}

local function part(model, className, size, cframe, color, material, transparency)
	local object = Instance.new(className)
	object.Size = size
	object.CFrame = cframe
	object.Color = color
	object.Material = material
	object.Transparency = transparency or 0
	object.Anchored = true
	object.CanCollide = false
	object.CanTouch = false
	object.CanQuery = false
	object.TopSurface = Enum.SurfaceType.Smooth
	object.BottomSurface = Enum.SurfaceType.Smooth
	object.Parent = model
	return object
end

local function ball(model, diameter, position, color, material, transparency)
	local object = part(model, "Part", Vector3.one * diameter, CFrame.new(position), color, material, transparency)
	object.Shape = Enum.PartType.Ball
	return object
end

-- A disc facing along the CFrame's look direction.
local function disc(model, diameter, thickness, cframe, color, material)
	local object = part(model, "Part", Vector3.new(thickness, diameter, diameter), cframe * CFrame.Angles(0, math.rad(90), 0), color, material)
	object.Shape = Enum.PartType.Cylinder
	return object
end

local function facing(direction, distance)
	local position = direction * distance
	return CFrame.lookAt(position, position + direction)
end

-- A crystal standing on `base`, pointing along its up direction.
local function crystal(model, base, width, height, color, material, transparency)
	local shaft, tip = height * 0.66, height * 0.34
	for turn = 0, 1 do
		-- Two square columns at 45 degrees read as one many-sided crystal.
		local w = width * (turn == 0 and 1 or 0.94)
		local frame = base * CFrame.Angles(0, turn * math.rad(45), 0)
		part(model, "Part", Vector3.new(w, shaft, w), frame * CFrame.new(0, shaft / 2, 0), color, material, transparency)
		for quarter = 0, 3 do
			local shade = color:Lerp(Color3.new(1, 1, 1), quarter * 0.09)
			part(model, "CornerWedgePart", Vector3.new(w / 2, tip, w / 2),
				frame * CFrame.new(0, shaft + tip / 2, 0) * CFrame.Angles(0, math.rad(quarter * 90), 0) * CFrame.new(-w / 4, 0, w / 4),
				shade, material, transparency)
		end
	end
end

-- Same shape with half the parts, for the small ones.
local function smallCrystal(model, base, width, height, color, material)
	local shaft, tip = height * 0.6, height * 0.4
	part(model, "Part", Vector3.new(width, shaft, width), base * CFrame.new(0, shaft / 2, 0), color, material)
	for quarter = 0, 3 do
		part(model, "CornerWedgePart", Vector3.new(width / 2, tip, width / 2),
			base * CFrame.new(0, shaft + tip / 2, 0) * CFrame.Angles(0, math.rad(quarter * 90), 0) * CFrame.new(-width / 4, 0, width / 4),
			color:Lerp(Color3.new(1, 1, 1), quarter * 0.1), material)
	end
end

-- Up along `direction`, starting at `distance` from the middle.
local function outward(direction, distance)
	return facing(direction, distance) * CFrame.Angles(math.rad(-90), 0, 0)
end

local function luminance(color)
	return color.R * 0.3 + color.G * 0.59 + color.B * 0.11
end

-- Recolored copy of an imported stone. Keeps its light and dark facets.
local function meshBody(model, sources, kind, options)
	local source = sources[MESH_SOURCES[kind]]
	local copy = source:Clone()
	copy:PivotTo(CFrame.new())
	local parts, total, area = {}, 0, 0
	for _, descendant in ipairs(copy:GetDescendants()) do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
			total += luminance(descendant.Color) * descendant.Size.Magnitude
			area += descendant.Size.Magnitude
		end
	end
	local average = math.max(total / area, 0.02)
	local scale = options.Scale or Vector3.one
	for _, object in ipairs(parts) do
		local factor = options.Flat and 1 or math.clamp(luminance(object.Color) / average, 0.6, 1.5)
		local color = options.Color
		object.Color = factor < 1 and color:Lerp(Color3.new(), 1 - factor) or color:Lerp(Color3.new(1, 1, 1), (factor - 1) * 0.5)
		object.Material = options.Material or object.Material
		object.Transparency = options.Transparency or 0
		object.Reflectance = options.Material == Enum.Material.Metal and 0.15 or 0
		object.Anchored = true
		object.CanCollide = false
		object.CanTouch = false
		object.CanQuery = false
		-- The scale is along the model's axes; every imported part shares them.
		local offset = object.Position * scale
		object.Size *= scale
		object.CFrame = (options.Turn or CFrame.new()) * (CFrame.new(offset + (options.Offset or Vector3.zero)) * object.CFrame.Rotation)
		object.Parent = model
	end
	copy:Destroy()
end

local FEATURES = {}

function FEATURES.Veins(model, recipe, color, sources)
	-- A glowing copy turned inside the body shows through as cracks.
	meshBody(model, sources, recipe.Body, {
		Color = color,
		Flat = true,
		Material = recipe.PlainVeins and Enum.Material.SmoothPlastic or Enum.Material.Neon,
		Scale = recipe.BodyScale * (recipe.PlainVeins and 0.985 or 0.955),
		Turn = CFrame.Angles(math.rad(14), math.rad(38), math.rad(-9)),
	})
end

function FEATURES.Geode(model, recipe, color)
	local material = recipe.GlowGeode and Enum.Material.Neon or Enum.Material.Glass
	local cavity = ball(model, 1.75, FRONT * 0.62, Color3.fromRGB(20, 18, 26), Enum.Material.Slate)
	cavity.Name = "Cavity"
	for index = 0, 8 do
		local angle = index * 2.4
		local spread = math.sqrt(index) * 0.2
		local tilt = CFrame.lookAt(Vector3.zero, FRONT)
		local direction = (tilt * Vector3.new(math.cos(angle) * spread, math.sin(angle) * spread, -1)).Unit
		smallCrystal(model, outward(direction, 1.0), 0.3 - index * 0.012, 0.85 - index * 0.045, color, material)
	end
end

function FEATURES.Spikes(model, _, colors)
	local directions = {
		Vector3.new(0, 1, 0.1), Vector3.new(0.85, 0.6, 0.2), Vector3.new(-0.85, 0.55, 0.3),
		Vector3.new(1, -0.25, 0.3), Vector3.new(-1, -0.2, 0.1), Vector3.new(0.4, 0.5, -0.9), Vector3.new(-0.5, 0.2, -0.9),
	}
	for index, direction in ipairs(directions) do
		local color = Color3.fromHex(colors[(index - 1) % #colors + 1])
		smallCrystal(model, outward(direction.Unit, 0.85), 0.42, 1.15 - (index % 3) * 0.16, color, Enum.Material.Glass)
	end
end

function FEATURES.Gear(model, recipe, color)
	local frame = facing(FRONT, recipe.Body == "Cluster" and 0.95 or 1.12)
	local dark = color:Lerp(Color3.new(), 0.55)
	disc(model, 1.15, 0.34, frame, color, Enum.Material.Metal)
	disc(model, 0.78, 0.4, frame, dark, Enum.Material.Metal)
	disc(model, 0.34, 0.5, frame, color, Enum.Material.Metal)
	for tooth = 0, 7 do
		part(model, "Part", Vector3.new(0.24, 0.3, 0.32),
			frame * CFrame.Angles(0, 0, math.rad(tooth * 45)) * CFrame.new(0, 0.64, 0), color, Enum.Material.Metal)
	end
end

function FEATURES.Core(model, recipe, color)
	ball(model, recipe.Gear and 0.5 or 0.95, FRONT * (recipe.Gear and 1.3 or 0.95), color, Enum.Material.Neon)
end

function FEATURES.Eye(model, _, color)
	disc(model, 1.3, 0.3, facing(FRONT, 1.1), color, Enum.Material.Neon)
	disc(model, 0.62, 0.36, facing(FRONT, 1.13), Color3.fromRGB(12, 8, 24), Enum.Material.SmoothPlastic)
	ball(model, 0.2, facing(FRONT, 1.32) * Vector3.new(-0.16, 0.18, 0), Color3.new(1, 1, 1), Enum.Material.Neon)
end

function FEATURES.Runes(model, recipe, color)
	local distance = recipe.Body == "Prism" and 0.62 or 1.08
	local frame = facing(FRONT, distance)
	local function bar(x, y, length, angle)
		part(model, "Part", Vector3.new(0.09, length, 0.42), frame * CFrame.new(x, y, 0) * CFrame.Angles(0, 0, math.rad(angle)), color, Enum.Material.Neon)
	end
	disc(model, 0.62, 0.42, frame, color, Enum.Material.Neon)
	disc(model, 0.44, 0.44, frame, Color3.fromRGB(28, 26, 32), Enum.Material.Slate)
	disc(model, 0.2, 0.46, frame, color, Enum.Material.Neon)
	bar(0, 0.52, 0.4, 0)
	bar(-0.1, 0.8, 0.28, -45)
	bar(0.1, 0.8, 0.28, 45)
	bar(0, -0.52, 0.4, 0)
	bar(-0.1, -0.8, 0.28, 45)
	bar(0.1, -0.8, 0.28, -45)
	bar(0.6, 0.12, 0.42, 0)
	bar(0.68, -0.16, 0.24, 45)
	bar(-0.6, -0.12, 0.42, 0)
	bar(-0.68, 0.16, 0.24, 45)
end

function FEATURES.Rings(model, recipe, colors)
	local tilts = { CFrame.Angles(math.rad(18), 0, math.rad(20)), CFrame.Angles(math.rad(-22), 0, math.rad(-48)), CFrame.Angles(math.rad(70), 0, math.rad(12)) }
	for index, hex in ipairs(colors) do
		local radius, segments = 1.62 + index * 0.16, 18
		local length = 2 * math.pi * radius / segments * 1.06
		for segment = 1, segments do
			part(model, "Part", Vector3.new(length, 0.11, 0.2),
				tilts[index] * CFrame.Angles(0, segment * 2 * math.pi / segments, 0) * CFrame.new(0, 0, radius),
				Color3.fromHex(hex), recipe.GlowRings and Enum.Material.Neon or Enum.Material.Metal)
		end
	end
end

function FEATURES.Corona(model, _, color)
	-- A thin bright ring around the edge, seen from the front.
	local frame = facing(FRONT, 0)
	disc(model, 2.95, 0.12, frame, color, Enum.Material.Neon)
	for ray = 0, 11 do
		part(model, "Part", Vector3.new(0.07, ray % 2 == 0 and 0.62 or 0.36, 0.07),
			frame * CFrame.Angles(0, 0, math.rad(ray * 30)) * CFrame.new(0, 1.6, 0), color, Enum.Material.Neon)
	end
end

function FEATURES.Crown(model, _, color)
	for index = 0, 5 do
		local angle = CFrame.Angles(0, math.rad(index * 60), 0)
		part(model, "Part", Vector3.new(0.72, 0.26, 0.14), angle * CFrame.new(0, 1.12, 0.6), color, Enum.Material.Metal)
		smallCrystal(model, angle * CFrame.new(0, 1.2, 0.6) * CFrame.Angles(math.rad(12), 0, 0), 0.2, 0.62, color, Enum.Material.Metal)
	end
end

function FEATURES.Motes(model, _, color)
	for index = 1, 7 do
		local angle, height = index * 2.4, (index / 7 - 0.5) * 2.4
		ball(model, 0.13 + (index % 3) * 0.05, Vector3.new(math.cos(angle) * 1.75, height, math.sin(angle) * 1.75), color, Enum.Material.Neon)
	end
end

local FEATURE_ORDER = { "Veins", "Geode", "Spikes", "Corona", "Gear", "Core", "Eye", "Runes", "Rings", "Crown", "Motes" }

local function buildBody(model, recipe, sources)
	local color = Color3.fromHex(recipe.Color)
	local material = recipe.Glow and Enum.Material.Neon or recipe.Metal and Enum.Material.Metal
	if recipe.Body == "Orb" then
		ball(model, 2.6, Vector3.zero, color, material or recipe.Glass and Enum.Material.Glass or Enum.Material.SmoothPlastic, recipe.Glass)
	elseif recipe.Body == "Prism" then
		crystal(model, CFrame.new(0, -0.2, 0), 1.15, 1.9, color, Enum.Material.Glass, recipe.Glass)
		crystal(model, CFrame.new(0, 0.2, 0) * CFrame.Angles(math.pi, 0, 0), 1.15, 1.9, color, Enum.Material.Glass, recipe.Glass)
	elseif recipe.Body == "Cluster" then
		meshBody(model, sources, "Coal", {
			Color = Color3.fromHex(recipe.Rock),
			Scale = Vector3.new(0.85, 0.6, 0.85),
			Offset = Vector3.new(0, -0.95, 0),
		})
		local crystals = { { 0, 0, 0.82, 2.5 }, { 24, 55, 0.62, 1.95 }, { 24, 180, 0.6, 1.8 }, { 26, 290, 0.62, 1.85 }, { 34, 5, 0.46, 1.25 } }
		for _, data in ipairs(crystals) do
			local base = CFrame.new(0, -0.85, 0) * CFrame.Angles(0, math.rad(data[2]), 0) * CFrame.new(0, 0.1, data[1] / 60) * CFrame.Angles(math.rad(data[1]), 0, 0)
			crystal(model, base, data[3], data[4], color, material or Enum.Material.Glass, 0.06)
		end
	else
		meshBody(model, sources, recipe.Body, {
			Color = color,
			Scale = recipe.BodyScale,
			Material = material or recipe.Glass and Enum.Material.Glass,
			Transparency = recipe.Glass,
		})
	end
end

local function build(stone, sources)
	local recipe = table.clone(RECIPES[stone.Id])
	recipe.BodyScale = recipe.Scale and Vector3.new(table.unpack(recipe.Scale)) or Vector3.one
	local model = Instance.new("Model")
	model.Name = stone.Name
	buildBody(model, recipe, sources)
	for _, feature in ipairs(FEATURE_ORDER) do
		local value = recipe[feature]
		if value then
			FEATURES[feature](model, recipe, type(value) == "string" and Color3.fromHex(value) or value, sources)
		end
	end
	model.WorldPivot = CFrame.new()
	local size = model:GetExtentsSize()
	model:ScaleTo(TARGET_SIZE / math.max(size.X, size.Y, size.Z))
	model:SetAttribute("StoneId", stone.Id)
	model:SetAttribute("Generated", true)
	model:SetAttribute("PreserveStonePalette", true)
	return model
end

-- Adds a model to stonesFolder for each stone that has none.
function StoneModelBuilder.FillMissing(stonesFolder)
	local sources = {}
	for _, name in pairs(MESH_SOURCES) do
		sources[name] = stonesFolder:FindFirstChild(name, true)
		if not sources[name] then
			warn("StoneModelBuilder needs the model", name)
			return
		end
	end
	local generated = Instance.new("Folder")
	generated.Name = "Generated"
	for _, stone in ipairs(Config.Stones) do
		if RECIPES[stone.Id] and not stonesFolder:FindFirstChild(stone.Name, true) then
			build(stone, sources).Parent = generated
		end
	end
	generated.Parent = stonesFolder
end

return StoneModelBuilder
