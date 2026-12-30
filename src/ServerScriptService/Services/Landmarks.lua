-- The three landmarks of the plaza, built from smooth shapes: the Stone Gallery
-- (a shell with three bell jars), the spawn circle with its arch, clock and
-- direction post, and the Hall of Fame with its podium. They take the place of
-- the imported blocky versions.
--
-- Each one is drawn in its own frame: the front looks along -Z, +X is on the
-- left of someone standing in front of it, and Y = 0 is the plaza floor.

local Finish = require(script.Parent.Finish)
local Fixtures = require(script.Parent.Fixtures)
local Shapes = require(script.Parent.SmoothShapes)
local Steampunk = require(script.Parent.Steampunk)

local Landmarks = {}

local V = Vector3.new
local CF = CFrame.new
local rgb = Color3.fromRGB
local FLOOR = 23.05
local SHIFT = require(script.Parent.MapPlace).Shift
local PATINA = rgb(62, 100, 96) -- old copper that turned green

local Colors = Fixtures.Colors
local GOLD, CYAN, PALE, PURPLE, NAVY = Colors.Gold, Colors.Cyan, Colors.Pale, Colors.Purple, Colors.Navy
local angles, model, loose, tint, ball, canvas, text = Fixtures.Angles, Fixtures.Model, Fixtures.Loose, Fixtures.Tint, Fixtures.Ball, Fixtures.Canvas, Fixtures.Text
local column, lantern, bollard, rope, turningGear, compass, marquee = Fixtures.Column, Fixtures.Lantern, Fixtures.Bollard, Fixtures.Rope, Fixtures.TurningGear, Fixtures.Compass, Fixtures.Marquee

---------------------------------------------------------------------------
-- Stone Gallery
---------------------------------------------------------------------------

local ON_DISPLAY = {
	{ Name = "COBALT CRYSTAL", Rarity = "RARE", Color = CYAN },
	{ Name = "MANA ORE", Rarity = "EPIC", Color = PURPLE },
	{ Name = "SUNSTONE", Rarity = "LEGENDARY", Color = GOLD },
}

local function displayJar(map, parent, foot, index)
	local offer = ON_DISPLAY[index]
	Shapes.Disc(parent, "JarFoot", 2.65, 0.35, foot, "Block")
	Shapes.Torus(parent, "JarRoll", 2.3, 0.45, foot * CF(0, 0.5, 0), "Brass")
	Shapes.Disc(parent, "JarDrum", 2.05, 2.3, foot * CF(0, 0.35, 0), "Iron")
	for flute = 0, 11 do
		loose(Finish.Column(parent, "JarFlute", 0.13, 1.6, (foot * angles(0, flute * 30, 0) * CF(0, 1.5, 2.05)).Position, "Copper"))
	end
	Shapes.Torus(parent, "JarRoll", 2.12, 0.34, foot * CF(0, 2.55, 0), "Brass")
	Shapes.Disc(parent, "JarTable", 2.5, 0.3, foot * CF(0, 2.65, 0), "Block")
	local ring = Shapes.Torus(parent, "JarColor", 2.16, 0.2, foot * CF(0, 2.98, 0), "Cyan")
	tint(ring, offer.Color:Lerp(Color3.new(), 0.25), Enum.Material.Neon)
	local cushion = Shapes.Disc(parent, "JarCushion", 1.45, 0.26, foot * CF(0, 2.95, 0), "Violet")
	tint(cushion, offer.Color:Lerp(rgb(24, 20, 36), 0.72), Enum.Material.Fabric)
	Shapes.Torus(parent, "JarCushionRoll", 1.45, 0.24, foot * CF(0, 3.08, 0), "Brass")

	local glass = Shapes.Jar(parent, "BellJar", 2.05, 2.5, foot * CF(0, 2.95, 0), "Cyan")
	tint(glass, rgb(196, 226, 236), Enum.Material.Glass)
	glass.Transparency, glass.Reflectance, glass.CastShadow = 0.86, 0.12, false
	Shapes.Disc(parent, "JarKnobFoot", 0.3, 0.14, foot * CF(0, 7.44, 0), "Brass")
	ball(parent, "JarKnob", 0.42, foot * CF(0, 7.74, 0), "Brass")

	-- A small light in the jar
	local light = Instance.new("PointLight")
	light.Color = offer.Color:Lerp(Color3.new(1, 1, 1), 0.55)
	light.Range, light.Brightness = 7, 2.2
	light.Parent = ring

	-- Name plate, leaning back so it can be read from close by
	local plate = foot * CF(0, 1.62, -2.42) * angles(16, 0, 0)
	Shapes.Plate(parent, "NameEdge", 4.3, 1.7, 0.26, 0.4, plate, "Brass")
	Shapes.Plate(parent, "NamePlate", 4.02, 1.42, 0.36, 0.3, plate, "Screen")
	for _, gui in ipairs(canvas(parent, 3.7, 1.24, plate * CF(0, 0, -0.21))) do
		text(gui, offer.Name, offer.Color, 0.5, 0.36, 0.98, 0.52)
		text(gui, offer.Rarity, PALE, 0.5, 0.8, 0.9, 0.26)
	end

	-- The turning stone itself is drawn by each client at this piece.
	local stone = map:FindFirstChild("featured_stone_preview" .. (index == 1 and "" or index))
	if stone then
		local factor = 0.34 / (stone:GetAttribute("Scale") or 1)
		stone.Size *= factor
		stone:SetAttribute("Scale", 0.34)
		stone.CFrame = CF((foot * CF(0, 4.05, 0)).Position)
		stone.CanCollide = false
	end
end

local function buildGallery(map)
	local parent = model(map, "StoneGallery")
	local home = CF(-436, FLOOR, -98.55) + SHIFT
	-- Three round steps, open on every side
	Shapes.Disc(parent, "GalleryStep", 19.6, 0.55, home, "Block")
	Shapes.Disc(parent, "GalleryStep", 18.5, 1.1, home, "Paver")
	Shapes.Disc(parent, "GalleryDeck", 17.4, 1.65, home, "Floor")
	Shapes.Torus(parent, "GalleryRim", 17.4, 0.3, home * CF(0, 1.55, 0), "Brass")
	local deck = home * CF(0, 1.65, 0)
	loose(Shapes.Ring(parent, "GalleryInlay", 13.3, 12.9, 0.06, deck, "Brass"))
	loose(Shapes.Disc(parent, "GalleryField", 6.6, 0.05, deck * CF(0, 0, -3), "Dark"))
	loose(Shapes.Ring(parent, "GalleryInlay", 6.9, 6.5, 0.08, deck * CF(0, 0, -3), "Copper"))
	compass(parent, deck * CF(0, 0.05, -3), 5.8, 3.4)

	-- The shell: a round wall under a quarter dome
	local heart = deck * CF(0, 0, 3)
	local wall = 6
	tint(Shapes.Ring(parent, "ShellWall", 12.9, 12.4, wall, heart, "Copper", 90), PATINA)
	tint(Shapes.Ring(parent, "ShellLining", 12.42, 12.2, wall, heart, "Screen", 90), NAVY)
	Shapes.Ring(parent, "ShellPlinth", 13.3, 11.9, 0.7, heart, "Block", 90)
	Shapes.Ring(parent, "ShellCornice", 13.25, 11.95, 0.42, heart * CF(0, wall - 0.2, 0), "Brass", 90)
	local top = heart * CF(0, wall, 0)
	tint(Shapes.Shell(parent, "ShellDome", 12.9, 12.4, top, "Copper"), PATINA)
	tint(Shapes.Shell(parent, "ShellLining", 12.42, 12.2, top, "Screen"), NAVY)
	-- Ribs outside, seen from the belts
	for index = -2, 2 do
		local turn = angles(0, index * 32 - 90, 0)
		Shapes.Arch(parent, "ShellRib", 13.25, 12.8, 0.4, 0, top * turn, "Brass", true)
		Finish.Part(parent, "ShellRib", V(0.45, wall, 0.4), heart * turn * CF(13.02, wall / 2, 0), "Brass")
	end
	-- Lights like stars inside
	local random = Random.new(23)
	for index = 1, 26 do
		local around, up = math.rad(-78 + 156 * (index * 0.618 % 1)), math.rad(random:NextNumber(8, 74))
		local out = V(math.sin(around) * math.cos(up), math.sin(up), math.cos(around) * math.cos(up))
		local star = loose(ball(parent, "ShellStar", random:NextNumber(0.14, 0.32), top * CF(out * 12.18), "Lamp"))
		star.Color = rgb(255, 214, 150)
		star.CastShadow = false
	end
	-- Round arch in front, on two columns
	Shapes.Arch(parent, "ShellArch", 13.6, 12.1, 0.9, 0, top, "Brass")
	Shapes.Arch(parent, "ShellArchLine", 13.05, 12.65, 1.1, 0, top, "Iron")
	for index = 0, 16 do
		local angle = math.rad(6 + index * 10.5)
		local bulb = loose(ball(parent, "ArchBulb", 0.34, top * CF(math.cos(angle) * 12.85, math.sin(angle) * 12.85, -0.62), "Lamp"))
		bulb.Color = rgb(240, 158, 74)
		bulb.CastShadow = false
	end
	for _, x in ipairs({ -1, 1 }) do
		column(parent, heart * CF(x * 12.85, 0, 0), wall + 0.05, 0.62, "Iron")
	end
	-- Sign in the opening, and gears riding on the arch
	marquee(parent, "STONE GALLERY", 12.4, 2.2, top * CF(0, 7.4, -0.2))
	for _, x in ipairs({ -4.6, 4.6 }) do
		Finish.Rod(parent, "SignRod", 0.12, (top * CF(x, 8.4, -0.2)).Position, (top * CF(x, 11.4, -0.2)).Position, "Copper")
	end
	turningGear(parent, "CrownGear", 2.1, 0.6, top * CF(0, 13.3, -0.75), "Copper", 0.35, 14, 5)
	turningGear(parent, "CrownGear", 1.25, 0.5, top * CF(3.25, 13.2, -0.7), "Brass", -0.35 * 14 / 9, 9, 4)
	turningGear(parent, "CrownGear", 1.25, 0.5, top * CF(-3.25, 13.2, -0.7), "Brass", -0.35 * 14 / 9, 9, 4)

	local glow = loose(ball(parent, "ShellLight", 0.4, top * CF(0, 5.4, 3), "Lamp"))
	glow.Transparency = 1
	Steampunk.Lamp(glow, 26, 1)

	for index, angle in ipairs({ 58, 0, -58 }) do
		local out = angles(0, angle, 0)
		local at = heart * CF((out * CF(0, 0, 7.4)).Position)
		-- The outer two turn a little towards the middle of the steps.
		displayJar(map, parent, at * angles(0, angle * 0.4, 0), index)
	end

	-- Lamps around the edge with ropes between them; the front stays open.
	local function edge(angle, height)
		return home * angles(0, 180 + angle, 0) * CF(0, height, 18.95)
	end
	for _, side in ipairs({ -1, 1 }) do
		for index, angle in ipairs({ 40, 68, 96 }) do
			bollard(parent, edge(side * angle, 0.55))
			if index < 3 then
				rope(parent, edge(side * angle, 2.35).Position, edge(side * (angle + 28), 2.35).Position, 0.8)
			end
		end
	end

	Fixtures.StandingSign(parent, "STONE GALLERY", CF(-473.5, FLOOR, -123.8) + SHIFT)
end

---------------------------------------------------------------------------
-- Spawn circle
---------------------------------------------------------------------------

local function buildClock(parent, middle)
	local radius = 4.1
	local flat = angles(90, 0, 0)
	Shapes.Disc(parent, "ClockDrum", radius, 2.6, middle * flat * CF(0, -1.3, 0), "Iron")
	local face = Shapes.Disc(parent, "ClockFace", radius * 0.9, 2.8, middle * flat * CF(0, -1.4, 0), "Ivory")
	Steampunk.Lamp(face, 24, 0.7)
	-- A hood that follows the drum, with a small dome and spire
	Shapes.Arch(parent, "ClockHood", radius + 0.95, radius + 0.1, 3.5, 0.6, middle, "Copper")
	Shapes.Arch(parent, "ClockHoodEdge", radius + 1.15, radius + 0.8, 3.8, 0.6, middle, "Brass")
	local crown = middle * CF(0, radius + 1.05, 0)
	Shapes.Disc(parent, "ClockCrown", 1.25, 0.5, crown, "Brass")
	Shapes.Dome(parent, "ClockDome", 1.1, 1.2, crown * CF(0, 0.5, 0), "Copper")
	Finish.Rod(parent, "ClockSpire", 0.1, (crown * CF(0, 1.5, 0)).Position, (crown * CF(0, 4, 0)).Position, "Brass")
	ball(parent, "ClockSpireBall", 0.6, crown * CF(0, 2.1, 0), "Brass")
	ball(parent, "ClockSpireBall", 0.32, crown * CF(0, 3, 0), "Brass")

	for _, turn in ipairs({ 0, 180 }) do
		local front = middle * angles(0, turn, 0) * CF(0, 0, -1.4)
		Shapes.Torus(parent, "ClockRim", radius * 0.95, 0.62, front * flat, "Brass")
		loose(Shapes.Ring(parent, "ClockTrack", radius * 0.62, radius * 0.59, 0.05, front * flat * CF(0, -0.02, 0), "Copper"))
		for hour = 0, 11 do
			local long = hour % 3 == 0
			loose(Shapes.Diamond(parent, "ClockMark", long and 0.42 or 0.24, long and 1 or 0.6, 0.08, front * angles(0, 0, hour * 30) * CF(0, radius * 0.75, -0.03) * flat, "Iron"))
		end
		-- One turn of the long hand a minute, so the clock is clearly alive.
		local axis = front.LookVector
		local minute = Shapes.Diamond(parent, "MinuteHand", 0.34, radius * 0.84, 0.09, front * CF(0, radius * 0.32, -0.14) * flat, "Iron")
		Steampunk.Turning(minute, front.Position, axis, math.pi * 2 / 60)
		local hourHand = Shapes.Diamond(parent, "HourHand", 0.5, radius * 0.58, 0.09, front * angles(0, 0, -65) * CF(0, radius * 0.2, -0.24) * flat, "Iron")
		Steampunk.Turning(hourHand, front.Position, axis, math.pi * 2 / 720)
		ball(parent, "ClockPin", 0.5, front * CF(0, 0, -0.2), "Brass")
	end
end

local function buildArch(parent, gate)
	local half, tall = 15.15, 16.6
	for _, x in ipairs({ -1, 1 }) do
		column(parent, gate * CF(x * half, 0, 0), tall, 1.05, "Iron")
		lantern(parent, gate * CF(x * (half + 0.2), tall + 1.4, 0), 1.25, 18)
		Shapes.Disc(parent, "ArchShoe", 1.35, 1.4, gate * CF(x * half, tall, 0), "Block")
	end
	-- A flat arch between them, part of a much bigger circle
	local big, rise = 27.75, 4.5
	local heart = gate * CF(0, tall + 0.7 + rise - big, 0)
	Shapes.Arch(parent, "ArchBeam", big + 0.65, big - 0.65, 1.8, big - rise, heart, "Iron")
	Shapes.Arch(parent, "ArchTop", big + 0.95, big + 0.55, 2.3, big - rise, heart, "Brass")
	Shapes.Arch(parent, "ArchUnder", big - 0.55, big - 0.85, 2.1, big - rise, heart, "Copper")
	local spread = math.asin(half / big)
	for index = -5, 5 do
		local angle = index / 5.8 * spread
		for _, z in ipairs({ -0.92, 0.92 }) do
			ball(parent, "ArchRivet", 0.34, heart * CF(math.sin(angle) * big, math.cos(angle) * big, z), "Brass")
		end
	end
	local top = tall + 0.7 + rise
	-- The name hangs from the arch.
	local board = gate * CF(0, top - 5.9, 0)
	marquee(parent, "STONEBOUND FACTORY", 23, 4, board, true)
	for _, x in ipairs({ -8, 8 }) do
		Finish.Rod(parent, "SignRod", 0.17, (board * CF(x, 1.9, 0)).Position, (board * CF(x, 4.2, 0)).Position, "Copper")
		ball(parent, "SignRodBall", 0.5, board * CF(x, 2.1, 0), "Brass")
	end
	local clock = gate * CF(0, top + 4.3, 0)
	Shapes.Disc(parent, "ClockSeat", 2.6, 1.2, gate * CF(0, top + 0.2, 0), "Block")
	buildClock(parent, clock)
	for _, x in ipairs({ -1, 1 }) do
		turningGear(parent, "ClockGear", 2.3, 0.6, gate * CF(x * 6.3, top + 2.1, 0), "Copper", x * 0.5, 14, 5)
		turningGear(parent, "ClockGear", 1.45, 0.5, gate * CF(x * 9.6, top + 0.7, 0), "Brass", x * -0.5 * 14 / 9, 9, 4)
	end
end

local function buildPost(parent, foot)
	column(parent, foot, 11.4, 0.42, "Iron")
	lantern(parent, foot * CF(0, 11.4, 0), 1.1, 17)
	-- Each arm points at what lies that way.
	for index, arm in ipairs({ { "LOTS 4-6", 90 }, { "LOTS 1-3", -90 }, { "SHOPS", 180 }, { "EGGS", 0 } }) do
		local frame = foot * CF(0, 10.9 - index * 1.62, 0) * angles(0, arm[2], 0) * CF(3.9, 0, 0)
		Shapes.Pointer(parent, "PointerEdge", 6.8, 1.34, 0.26, frame, "Brass")
		Shapes.Pointer(parent, "PointerBoard", 6.6, 1.1, 0.38, frame, "Screen")
		for _, turn in ipairs({ 0, 180 }) do
			for _, gui in ipairs(canvas(parent, 5.6, 0.82, frame * angles(0, turn, 0) * CF(0, 0, -0.22))) do
				text(gui, arm[1], PALE)
			end
		end
		Shapes.Torus(parent, "PointerRing", 0.5, 0.2, foot * CF(0, 10.9 - index * 1.62, 0), "Copper")
	end
end

local function buildSpawn(map)
	local parent = model(map, "SpawnCircle")
	local home = CF(-555.05, FLOOR, -98.55) + SHIFT
	Shapes.Disc(parent, "SpawnStep", 38.4, 0.65, home, "Block")
	-- The second step is one huge gear wheel.
	tint(Shapes.FloorGear(parent, "SpawnGear", 36.8, 30, 0.65, 32, home * CF(0, 0.65, 0), "Brass"), rgb(112, 82, 46))
	Shapes.Torus(parent, "SpawnRim", 30.1, 0.5, home * CF(0, 1.75, 0), "Copper")
	Shapes.Disc(parent, "SpawnDeck", 30.1, 1.95, home, "Floor")
	local deck = home * CF(0, 1.95, 0)
	loose(Shapes.Ring(parent, "SpawnInlay", 25, 24.4, 0.06, deck, "Brass"))
	loose(Shapes.Ring(parent, "SpawnInlay", 23.6, 23.35, 0.06, deck, "Copper"))
	loose(Shapes.Disc(parent, "SpawnField", 19.5, 0.05, deck, "Dark"))
	loose(Shapes.Ring(parent, "SpawnInlay", 19.8, 19.2, 0.09, deck, "Brass"))
	compass(parent, deck * CF(0, 0.06, 0), 18.6, 11.5)
	loose(Shapes.Ring(parent, "SpawnInlay", 9.4, 9.1, 0.12, deck, "Copper"))
	for index = 0, 23 do
		loose(ball(parent, "SpawnStud", 0.5, deck * angles(0, 7.5 + index * 15, 0) * CF(0, 0, 21.4), "Brass"))
	end

	-- The gem in its setting. It keeps the name, sound and light of the old one,
	-- so clients still lift and turn it.
	loose(Shapes.Disc(parent, "GemSocket", 5.6, 0.16, deck, "Block"))
	Shapes.Torus(parent, "GemRim", 5.4, 0.55, deck * CF(0, 0.18, 0), "Brass")
	loose(tint(Shapes.Disc(parent, "GemBed", 4.9, 0.2, deck, "Screen"), NAVY))
	for index = 0, 7 do
		local claw = deck * angles(0, 22.5 + index * 45, 0) * CF(0, 0.3, 4.95)
		loose(ball(parent, "GemClaw", 0.75, claw, "Copper"))
	end
	local old = map:FindFirstChild("spawn_emblem_diamond")
	local gem = loose(Shapes.Gem(map, "spawn_emblem_diamond", 4.5, 3, deck * CF(0, 0.75, 0), "Cyan"))
	tint(gem, rgb(64, 190, 206), Enum.Material.Glass)
	gem.Reflectance = 0.16
	gem.Transparency = 0.08
	gem:SetAttribute("Scale", 0.6)
	if old and old ~= gem then
		for _, child in ipairs(old:GetChildren()) do
			child.Parent = gem
		end
		old:Destroy()
	end

	for index = 0, 7 do
		bollard(parent, home * angles(0, 22.5 + index * 45, 0) * CF(0, 0.65, 37.6))
	end
	-- Brass arrows in the four paths, instead of loose teal tiles
	for index = 0, 3 do
		local path = home * angles(0, index * 90, 0) * CF(0, 0.3, 45.5)
		Shapes.Diamond(parent, "PathArrow", 1.7, 7, 0.06, path, "Brass")
		for _, x in ipairs({ -2, 2 }) do
			Shapes.Diamond(parent, "PathArrow", 0.9, 3.4, 0.06, path * CF(x, 0, 0), "Copper")
		end
	end

	buildArch(parent, home * CF(0, 0, 35.35 + 5))
	-- Beside the way in, so it never hides the name on the arch
	buildPost(parent, home * CF(20, 1.95, -18))
end

---------------------------------------------------------------------------
-- Hall of Fame
---------------------------------------------------------------------------

local MEDALS = { rgb(255, 200, 84), rgb(206, 214, 226), rgb(204, 128, 78) }

local function boardFace(parent, frame, width, height, title)
	local gui = canvas(parent, width, height, frame)[1]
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

local function trophy(parent, foot)
	local gold = { "Brass", rgb(236, 176, 64) }
	local function golden(part)
		part.Color = gold[2]
		part.Reflectance = 0.16
		return part
	end
	golden(Shapes.Disc(parent, "TrophyFoot", 0.62, 0.2, foot, gold[1]))
	golden(Shapes.Dome(parent, "TrophyFoot", 0.5, 0.34, foot * CF(0, 0.2, 0), gold[1]))
	golden(Shapes.Disc(parent, "TrophyStem", 0.13, 0.8, foot * CF(0, 0.4, 0), gold[1]))
	golden(ball(parent, "TrophyKnot", 0.4, foot * CF(0, 0.82, 0), gold[1]))
	golden(Shapes.Dome(parent, "TrophyCup", 0.82, 1.05, foot * CF(0, 2.2, 0) * angles(180, 0, 0), gold[1]))
	golden(Shapes.Torus(parent, "TrophyLip", 0.8, 0.16, foot * CF(0, 2.22, 0), gold[1]))
	for _, x in ipairs({ -1, 1 }) do
		golden(Shapes.Torus(parent, "TrophyHandle", 0.36, 0.12, foot * CF(x * 0.88, 1.82, 0) * angles(90, 0, 0), gold[1]))
	end
	local gem = Shapes.Gem(parent, "TrophyGem", 0.5, 0.62, foot * CF(0, 2.5, 0), "Cyan")
	tint(gem, rgb(64, 190, 206))
end

local function buildPodium(parent, home)
	Shapes.Disc(parent, "PodiumStep", 6.2, 0.4, home, "Block")
	Shapes.Torus(parent, "PodiumRim", 6.1, 0.24, home * CF(0, 0.38, 0), "Brass")
	for rank, spot in ipairs({ { 0, 0.5, 1.75, 3.5 }, { 3.55, -0.3, 1.55, 2.4 }, { -3.55, -0.3, 1.55, 1.6 } }) do
		local radius, height = spot[3], spot[4]
		local foot = home * CF(spot[1], 0.4, spot[2])
		local color = MEDALS[rank]
		Shapes.Disc(parent, "PodiumBlock", radius, height, foot, "Iron")
		tint(Shapes.Torus(parent, "PodiumRoll", radius, 0.32, foot * CF(0, 0.2, 0), "Brass"), color:Lerp(Color3.new(), 0.3))
		tint(Shapes.Disc(parent, "PodiumBand", radius + 0.07, 0.5, foot * CF(0, height - 0.62, 0), "Brass"), color:Lerp(Color3.new(), 0.25))
		tint(Shapes.Torus(parent, "PodiumRoll", radius + 0.05, 0.26, foot * CF(0, height, 0), "Brass"), color:Lerp(Color3.new(), 0.15))
		tint(Shapes.Disc(parent, "PodiumTop", radius, 0.12, foot * CF(0, height, 0), "Brass"), color:Lerp(Color3.new(), 0.4))
		-- Medal with the place on the front
		local size = 0.62
		local middle = foot * CF(0, (height - 0.75) / 2 + 0.12, -radius - 0.02)
		tint(Shapes.Disc(parent, "PodiumMedal", size, 0.24, middle * angles(90, 0, 0) * CF(0, -0.12, 0), "Brass"), color:Lerp(Color3.new(), 0.1))
		for _, gui in ipairs(canvas(parent, size * 1.3, size * 1.3, middle * CF(0, 0, -0.16))) do
			text(gui, tostring(rank), rgb(30, 24, 20))
		end
		local stand = foot * CF(0, height + 0.12, 0)
		if rank == 1 then
			trophy(parent, stand)
		else
			local wheel = Shapes.Gear(parent, "PodiumGear", 0.85, 0.3, stand * CF(0, 0.95, 0), "Brass", 9, 4)
			tint(wheel, color)
			Shapes.Disc(parent, "PodiumGearFoot", 0.5, 0.18, stand, "Iron")
		end
	end
end

local function buildHall(map)
	local parent = model(map, "HallOfFame")
	local home = CF(-637, FLOOR, -98.55) * angles(0, -90, 0) + SHIFT
	-- Everything stands on a circle around a point in front of the hall.
	local bend = 34
	local eye = home * CF(0, 0, -bend)
	Shapes.Ring(parent, "HallStep", bend + 3.1, bend - 4.2, 0.55, eye, "Block", 42)
	Shapes.Ring(parent, "HallDeck", bend + 2.4, bend - 3.1, 1.1, eye, "Paver", 41)
	loose(Shapes.Ring(parent, "HallInlay", bend - 2.45, bend - 2.7, 1.15, eye, "Brass", 40.4))
	for index, title in ipairs({ "RICHEST", "LUCKIEST", "COLLECTORS", "REFITTERS", "ROLLERS" }) do
		local place = index - 3
		local foot = eye * angles(0, -place * 15.5, 0) * CF(0, 1.1, bend)
		local height = 13.4 - math.abs(place) * 0.9
		Shapes.Plate(parent, "BoardFoot", 7.9, 1.5, 1.5, 0.3, foot * CF(0, 0.75, 0), "Block")
		Shapes.Plate(parent, "BoardFootTrim", 8.1, 0.34, 1.7, 0.16, foot * CF(0, 1.55, 0), "Brass")
		local base = foot * CF(0, 1.6, 0)
		Shapes.Arched(parent, "BoardBack", 7.9, height, 0.7, base, "Brass")
		Shapes.Arched(parent, "BoardStep", 7.45, height - 0.225, 0.86, base, "Iron")
		Shapes.Arched(parent, "BoardScreen", 6.95, height - 0.475, 1, base, "Screen")
		boardFace(parent, base * CF(0, (height - 0.5) / 2, -0.54), 6.9, height - 0.5, title)
		-- A gem in a brass setting on top
		local crest = base * CF(0, height + 0.35, 0)
		Shapes.Disc(parent, "BoardCrest", 0.95, 0.5, crest * angles(90, 0, 0) * CF(0, -0.25, 0), "Brass")
		if place ~= 0 then
			Shapes.Torus(parent, "BoardCrestRoll", 0.9, 0.26, crest * CF(0, 0, -0.25) * angles(90, 0, 0), "Copper")
			local gem = Shapes.Gem(parent, "BoardGem", 0.66, 0.5, crest * CF(0, 0, -0.32) * angles(-90, 0, 0), "Cyan")
			tint(gem, ({ rgb(226, 170, 60), rgb(74, 190, 120), CYAN, rgb(214, 112, 60), rgb(170, 104, 226) })[index])
		else
			-- The middle one carries the name of the hall.
			local crown = base * CF(0, height + 1.5, 0)
			turningGear(parent, "HallGear", 2.5, 0.5, crown * CF(0, 1.1, 0.35), "Copper", 0.3, 14, 5)
			for _, x in ipairs({ -1, 1 }) do
				turningGear(parent, "HallGear", 1.5, 0.45, crown * CF(x * 3.7, 0.55, 0.4), "Brass", -0.3 * 14 / 9, 9, 4)
			end
			marquee(parent, "HALL OF FAME", 13, 2.3, crown * CF(0, 0, -0.35), true)
		end
	end
	for index = 0, 5 do
		local foot = eye * angles(0, (index - 2.5) * 15.5, 0) * CF(0, 1.1, bend)
		column(parent, foot, 9.6, 0.46, "Iron")
		lantern(parent, foot * CF(0, 9.6, 0), 1, 16)
	end
	buildPodium(parent, home * CF(0, 0, -9.6))
end

---------------------------------------------------------------------------

local OLD = {
	"^FeaturedStoneShowcase", "^vault_", "^chamber_", "^offer_plate", "^refresh_timer", 
	"^spawn_ring", "^spawn_inner", "^spawn_plinth", "^spawn_deck", "^spawn_lamp", "^spawn_emblem_f", "^spawn_path_%a+_marker",
	"^gantry_", "^direction_", "^leaderboard_", "^podium_", "^board_", "^sign_",
}

-- The signs beside the lots and the Event Forge, two-sided.
local function buildSigns(map)
	local parent = model(map, "Signs")
	for index, x in ipairs({ -414.2, -630.2, -846.2 }) do
		Fixtures.StandingSign(parent, "FACTORY LOT " .. index, CF(x, FLOOR, 43.4) + SHIFT)
	end
	for index, x in ipairs({ -416.9, -632.9, -848.9 }) do
		Fixtures.StandingSign(parent, "FACTORY LOT " .. index + 3, CF(x, FLOOR, -240.5) * angles(0, 180, 0) + SHIFT)
	end
	Fixtures.StandingSign(parent, "EVENT FORGE", CF(-731.5, FLOOR, -127.8) + SHIFT)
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
