-- The three shops, Potion Lab, Stone Exchange and Egg Incubator, and the Event
-- Forge. The shops share one building; the color, the name and the goods differ.

local PlazaModels = require(script.Parent.PlazaModels)
local SHIFT = require(script.Parent.MapPlace).Shift

local Shops = {}

local FLOOR = 23.05
local ISLAND = 23.4 -- the egg shop stands on its own rock

local function at(x, y, z, turn)
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(turn), 0) + SHIFT
end

local SHOPS = {
	{ Set = "Potion", Name = "POTION LAB", Color = Color3.fromRGB(47, 122, 106), Home = at(-927, FLOOR, -40, -90) },
	{ Set = "Exchange", Name = "STONE EXCHANGE", Color = Color3.fromRGB(170, 116, 48), Home = at(-927, FLOOR, -157.1, -90) },
	{ Set = "Egg", Name = "EGG INCUBATOR", Color = Color3.fromRGB(126, 76, 116), Home = at(-168.6, ISLAND, -98.55, 90) },
}
local FORGE = at(-696, FLOOR, -98.55, 0)

-- What the first map had in their places
local OLD = {
	"^itemshop_", "^potion_", "^bubbling_", "^mutation_", "^exchange_", "^scale_", "^register_", "^bin_", "^icon_",
	"^eggshop_", "^golden_egg", "^incubator_", "^pedestal_", "^EventPlaza", "^event_",
}
local KEEP = { "^eggshop_causeway", "^eggshop_platform" } -- the way to the egg shop and the rock below it

function Shops.Build(map)
	PlazaModels.Clear(map, OLD, KEEP)
	for _, shop in ipairs(SHOPS) do
		PlazaModels.Place(map, "Building", shop.Home, { Color = shop.Color, Words = { TextName = shop.Name } })
		PlazaModels.Place(map, shop.Set, shop.Home)
	end
	PlazaModels.Place(map, "Forge", FORGE)
end

return Shops
