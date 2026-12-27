-- What a Material Stone is made of. The ores in the Extractor go into every
-- stone it digs up, the ores in the Refinery are added when it is refined.
-- They decide its value, its name and its look, and stay with the stone
-- whatever happens to the machines later.
--
-- A stone is a code of seven characters: the letter of its material, three for
-- the Extractor's ores and three for the Refinery's ("." is an empty place).

local Config = require(script.Parent.Config)
local StoneThemes = require(script.Parent.StoneThemes)

local StoneRecipe = {}

StoneRecipe.Size = 7
local PLACES = Config.SlotsPerMachine
-- One character per ore, in the order of Config.Stones.
local SIGNS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+-*/"

-- What an element does to a stone: the word in its name, and its surface.
local ELEMENTS = {
	Stone = { "Hardened", Enum.Material.Granite },
	Water = { "Tidal", Enum.Material.Marble },
	Fire = { "Blazing", Enum.Material.CrackedLava },
	Gear = { "Geared", Enum.Material.CorrodedMetal },
	Crystal = { "Prismatic", Enum.Material.Glass },
	Nature = { "Verdant", Enum.Material.LeafyGrass },
	Ice = { "Frozen", Enum.Material.Glacier },
	Storm = { "Charged", Enum.Material.DiamondPlate },
	Rune = { "Runic", Enum.Material.Cobblestone },
	Star = { "Astral", Enum.Material.Foil },
	Void = { "Void", Enum.Material.Basalt },
	Holy = { "Hallowed", Enum.Material.Marble },
}

local signOf, oreOf = {}, {}
for index, ore in ipairs(Config.Stones) do
	local sign = string.sub(SIGNS, index, index)
	signOf[ore.Id], oreOf[sign] = sign, ore
end

local function encode(ids)
	local signs = {}
	for place = 1, PLACES do
		signs[place] = signOf[ids[place]] or "."
	end
	return table.concat(signs)
end

local function decode(signs)
	local ids = {}
	for sign in string.gmatch(signs, ".") do
		if oreOf[sign] then
			table.insert(ids, oreOf[sign].Id)
		end
	end
	return ids
end

function StoneRecipe.New(materialId, extractorOres)
	return Config.GetMaterialStone(materialId).Letter .. encode(extractorOres) .. string.rep(".", PLACES)
end

function StoneRecipe.Refine(stone, refineryOres)
	return string.sub(stone, 1, 1 + PLACES) .. encode(refineryOres)
end

-- A row of codes -> a list of codes
function StoneRecipe.Split(text)
	local stones = {}
	for from = 1, #text - StoneRecipe.Size + 1, StoneRecipe.Size do
		table.insert(stones, string.sub(text, from, from + StoneRecipe.Size - 1))
	end
	return stones
end

-- What a set of ores turns a stone into: { Name, Color, Accent, Surface, Tier,
-- Power }, or nil without any ore.
function StoneRecipe.GetKind(ids)
	local power, combo = Config.GetOrePower(ids)
	local ores = {}
	for _, id in ipairs(ids) do
		table.insert(ores, Config.GetStone(id))
	end
	if #ores == 0 then
		return nil
	end
	table.sort(ores, function(a, b)
		return a.Power > b.Power
	end)
	-- The strongest ore leads; the others bend its color and set the accent.
	local lead = StoneThemes.Get(ores[1].Id)
	local color = lead.Color
	for index = 2, #ores do
		color = color:Lerp(StoneThemes.Get(ores[index].Id).Color, 0.28)
	end
	local second = ores[2] and ores[2].Id ~= ores[1].Id and StoneThemes.Get(ores[2].Id) or lead
	return {
		Name = combo and combo.Name or ELEMENTS[lead.Element][1],
		Combo = combo,
		Color = color,
		Accent = second.Accent,
		Surface = ELEMENTS[lead.Element][2],
		Tier = Config.GetRarity(ores[1].Rarity).Tier,
		Power = power,
	}
end

local known, knownCount = {}, 0

-- Everything about a stone: Material, Value (before sale bonuses), Name, Kind
-- (nil without ores), Color, Accent, Surface.
function StoneRecipe.Read(stone)
	local recipe = known[stone]
	if recipe then
		return recipe
	end
	local material = Config.MaterialByLetter[string.sub(stone, 1, 1)] or Config.MaterialStones.Basic
	local dug = StoneRecipe.GetKind(decode(string.sub(stone, 2, 1 + PLACES)))
	local refined = StoneRecipe.GetKind(decode(string.sub(stone, 2 + PLACES)))
	local kind = refined or dug
	local words = {}
	if material.Id ~= "Basic" then
		table.insert(words, material.Id)
	end
	if refined then
		table.insert(words, refined.Name)
	end
	if dug and not (refined and refined.Name == dug.Name) then
		table.insert(words, dug.Name)
	end
	table.insert(words, #words == 0 and "Basic Stone" or "Stone")

	recipe = {
		Material = material,
		Value = material.Value * (dug and dug.Power or 1) * (refined and refined.Power or 1),
		Name = table.concat(words, " "),
		Kind = kind,
		Tier = math.max(dug and dug.Tier or 0, refined and refined.Tier or 0),
	}
	if kind then
		recipe.Color = dug and refined and dug.Color:Lerp(refined.Color, 0.6) or kind.Color
		recipe.Accent = refined and dug and dug.Accent or kind.Accent
		recipe.Surface = kind.Surface
		if material.Id ~= "Basic" then
			-- Still clearly gold, crystal or star.
			recipe.Color = material.Color:Lerp(recipe.Color, 0.4)
			recipe.Surface = material.Material
		end
	end
	if knownCount > 2000 then
		known, knownCount = {}, 0
	end
	known[stone] = recipe
	knownCount += 1
	return recipe
end

return StoneRecipe
