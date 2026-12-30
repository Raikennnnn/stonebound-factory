-- The three shops: Potion Lab, Stone Exchange and Egg Incubator. Each gets a
-- wide floor, a high arched roof with its name on it, and room to walk between
-- the counter, the machines and the shelves. The imported goods are reused.
--
-- A shop is drawn in its own frame: the front looks along -Z, Y = 0 is the
-- plaza floor.

local Finish = require(script.Parent.Finish)
local Fixtures = require(script.Parent.Fixtures)
local Shapes = require(script.Parent.SmoothShapes)
local Steampunk = require(script.Parent.Steampunk)

local Shops = {}

local V = Vector3.new
local CF = CFrame.new
local rgb = Color3.fromRGB
local FLOOR = 23.05
local SHIFT = require(script.Parent.MapPlace).Shift
local WIDTH, DEPTH = 40, 28
local DECK = 0.47 -- height of the floor
local OLD_DECK = 0.08 -- height the goods were placed on
local EAVE = 13.4 -- where the roof starts

local angles, tint, ball = Fixtures.Angles, Fixtures.Tint, Fixtures.Ball

-- How the goods spread out. Pattern, and then: Stretch = times the distance
-- from the middle, Out = studs away from the middle, Back = studs away from the
-- customer, Long = the piece itself gets longer.
local GOODS = {
	{ "_counter_[bt]", Back = -1.6, Long = 1.25 },
	{ "_counter_", Back = -1.6 },
	{ "_coming_soon", Back = -2.95, Stretch = 1.2 },
	{ "_back_shelf", Back = 3.8, Long = 1.3 },
	{ "^potion_", Back = 3.8, Stretch = 1.3 },
	{ "^icon_", Back = 3.8 },
	{ "^eggshop_gear_", Back = 3.8 },
	{ "^bubbling_", Back = 3, Out = 4.2 },
	{ "^mutation_", Back = 2 },
	{ "^bin_", Back = 2, Stretch = 1.35 },
	{ "^scale_", Back = 1, Out = 3.5 },
	{ "^register_", Back = 1, Out = 3.5 },
	{ "^golden_egg", Back = 1.6 },
	{ "^incubator_", Back = 1.6 },
	{ "^pedestal_", Back = 0.6, Out = 4 },
}

local SHOPS = {
	{
		Name = "POTION LAB", Color = rgb(58, 104, 92),
		Old = CF(-925.8, FLOOR, -52.8) * angles(0, -90, 0) + SHIFT, Home = CF(-927, FLOOR, -40) * angles(0, -90, 0) + SHIFT,
		Goods = { "^itemshop_", "^potion_", "^bubbling_", "^mutation_" }, Shell = "itemshop",
	},
	{
		Name = "STONE EXCHANGE", Color = rgb(150, 104, 48),
		Old = CF(-925.8, FLOOR, -143.8) * angles(0, -90, 0) + SHIFT, Home = CF(-927, FLOOR, -157.1) * angles(0, -90, 0) + SHIFT,
		Goods = { "^exchange_", "^scale_", "^register_", "^bin_", "^icon_" }, Shell = "exchange",
	},
	{
		Name = "EGG INCUBATOR", Color = rgb(112, 74, 104),
		Old = CF(-170.6, FLOOR, -98.55) * angles(0, 90, 0) + SHIFT, Home = CF(-168.6, FLOOR, -98.55) * angles(0, 90, 0) + SHIFT,
		Goods = { "^eggshop_[bcg]", "^golden_egg", "^incubator_", "^pedestal_" }, Skip = "_causeway_", Shell = "eggshop",
	},
}

-- These parts of the imported shops are built anew.
local function isShell(name, shop)
	for _, part in ipairs({ "deck", "post", "awning", "valance" }) do
		if string.find(name, "^" .. shop.Shell .. "_" .. part) then
			return true
		end
	end
	return false
end

local function moveGoods(map, shop)
	for _, piece in ipairs(map:GetChildren()) do
		if piece:IsA("BasePart") then
			local name, ours = piece.Name, false
			for _, pattern in ipairs(shop.Goods) do
				ours = ours or string.find(name, pattern) ~= nil
			end
			if isShell(name, shop) then
				piece:Destroy()
			elseif ours and not (shop.Skip and string.find(name, shop.Skip)) then
				local rule = {}
				for _, option in ipairs(GOODS) do
					if string.find(name, option[1]) then
						rule = option
						break
					end
				end
				local at = shop.Old:PointToObjectSpace(piece.Position)
				local x = at.X * (rule.Stretch or 1) + math.sign(at.X) * (rule.Out or 0)
				local goal = shop.Home:PointToWorldSpace(V(x, at.Y + DECK - OLD_DECK, at.Z + (rule.Back or 0)))
				piece.CFrame += goal - piece.Position
				if rule.Long then
					piece.Size *= V(1, 1, rule.Long) -- all counters and shelves run along Z
				end
			end
		end
	end
end

local function buildRoof(parent, home, color)
	local rise, span = 4.6, WIDTH + 1.4
	local big = (span * span / 4 + rise * rise) / (2 * rise)
	local heart = home * CF(0, EAVE + rise - big, 0)
	tint(Shapes.Arch(parent, "ShopRoof", big, big - 0.5, DEPTH + 2, big - rise, heart, "Copper"), color)
	for _, z in ipairs({ -1, 1 }) do
		Shapes.Arch(parent, "ShopRoofEdge", big + 0.3, big - 0.8, 0.6, big - rise, heart * CF(0, 0, z * (DEPTH / 2 + 1)), "Brass")
	end
	-- Ribs over the roof
	for _, z in ipairs({ -5, 5 }) do
		Shapes.Arch(parent, "ShopRoofRib", big + 0.16, big - 0.1, 0.5, big - rise, heart * CF(0, 0, z), "Brass")
	end
	return EAVE + rise
end

local function buildShell(parent, shop)
	local home = shop.Home
	local lying = angles(90, 0, 0)
	Shapes.Plate(parent, "ShopFloorEdge", WIDTH + 0.8, DEPTH + 0.8, 0.3, 3.2, home * CF(0, 0.13, 0) * lying, "Brass")
	Shapes.Plate(parent, "ShopFloor", WIDTH, DEPTH, DECK, 3, home * CF(0, DECK / 2, 0) * lying, "Paver")
	local halfX, halfZ = WIDTH / 2 - 1.7, DEPTH / 2 - 1.7
	for _, x in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -1, 1 }) do
			Fixtures.Column(parent, home * CF(x * halfX, DECK, z * halfZ), EAVE - DECK - 0.1, 0.5, "Iron")
		end
		Shapes.Plate(parent, "ShopBeam", DEPTH, 0.8, 0.7, 0.2, home * CF(x * halfX, EAVE + 0.1, 0) * angles(0, 90, 0), "Iron")
	end
	for _, z in ipairs({ -1, 1 }) do
		Shapes.Plate(parent, "ShopBeam", WIDTH + 1, 0.8, 0.7, 0.2, home * CF(0, EAVE + 0.1, z * halfZ), "Iron")
	end
	local top = buildRoof(parent, home, shop.Color)

	-- Rounded flaps along the front, in the shop's color and ivory
	local flaps, width = 13, 2.68
	for index = 1, flaps do
		local x = (index - (flaps + 1) / 2) * width
		local flap = Shapes.Arched(parent, "ShopFlap", width - 0.06, 2.7, 0.16, home * CF(x, EAVE + 0.45, -halfZ - 0.42) * angles(0, 0, 180), "Ivory")
		flap.Material = Enum.Material.Fabric
		flap.Color = index % 2 == 1 and shop.Color or rgb(206, 190, 156)
		flap.CanCollide = false
	end

	-- Name in the gable, with bars to both sides
	Fixtures.Marquee(parent, shop.Name, 16, 2.7, home * CF(0, EAVE + 1.9, -DEPTH / 2 - 0.95))
	for _, side in ipairs({ -1, 1 }) do
		for index, x in ipairs({ 10, 12.6, 15.2 }) do
			local height = 3.1 - index * 0.62
			Finish.Rod(parent, "ShopGableBar", 0.13, (home * CF(side * x, EAVE + 0.4, -DEPTH / 2 - 0.9)).Position, (home * CF(side * x, EAVE + 0.4 + height, -DEPTH / 2 - 0.9)).Position, "Copper")
		end
		-- Lanterns over the counter
		local hook = home * CF(side * 9.5, 9.6, -6.5)
		Fixtures.Lantern(parent, hook, 0.95, 20)
		Finish.Rod(parent, "ShopLampRod", 0.06, (hook * CF(0, 1.5, 0)).Position, (home * CF(side * 9.5, top - 1.4, -6.5)).Position, "Iron")
	end

	local glow = Fixtures.Loose(ball(parent, "ShopLight", 0.4, home * CF(0, 10.5, 2), "Lamp"))
	glow.Transparency = 1
	Steampunk.Lamp(glow, 28, 1.1)

	-- Gear work and a flue on the roof
	local crown = home * CF(0, top + 1.2, -DEPTH / 2 - 0.7)
	Fixtures.TurningGear(parent, "ShopGear", 2, 0.5, crown, "Copper", 0.35, 14, 5)
	Fixtures.TurningGear(parent, "ShopGear", 1.2, 0.45, crown * CF(3.1, -0.5, 0), "Brass", -0.35 * 14 / 9, 9, 4)
	local flue = (home * CF(-13, EAVE + 1.4, 7)).Position
	Finish.Column(parent, "ShopFlue", 0.55, 6, flue + V(0, 3, 0), "Iron")
	Finish.Column(parent, "ShopFlueBand", 0.7, 0.3, flue + V(0, 4, 0), "Brass")
	Steampunk.Smoke(Finish.Column(parent, "ShopFlueCap", 0.85, 0.5, flue + V(0, 6, 0), "Copper"), 2, 0.7, 1.4)

	-- Uprights that carry the back shelves
	for _, x in ipairs({ -15.6, -5.2, 5.2, 15.6 }) do
		Finish.Part(parent, "ShelfPost", V(0.3, 9.4, 0.3), home * CF(x, DECK + 4.7, 12), "Iron")
		ball(parent, "ShelfPostTip", 0.5, home * CF(x, DECK + 9.5, 12), "Brass")
	end
end

function Shops.Build(map)
	for _, shop in ipairs(SHOPS) do
		local ok, problem = xpcall(function()
			moveGoods(map, shop)
			buildShell(Fixtures.Model(map, "Shop"), shop)
		end, debug.traceback)
		if not ok then
			warn("[Shops]", problem)
		end
	end
end

return Shops
