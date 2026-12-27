-- Number and trait formatting shared by every screen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Format = {}

local SUFFIXES = {
	{ 1e21, "Sx" },
	{ 1e18, "Qi" },
	{ 1e15, "Qa" },
	{ 1e12, "T" },
	{ 1e9, "B" },
	{ 1e6, "M" },
}

-- 1234567 -> "1,234,567"
function Format.Commas(value)
	local text = string.format("%.0f", value)
	local replaced
	repeat
		text, replaced = string.gsub(text, "^(%-?%d+)(%d%d%d)", "%1,%2")
	until replaced == 0
	return text
end

local function short(value, round)
	for _, entry in ipairs(SUFFIXES) do
		if value >= entry[1] then
			return string.format("%g%s", round(value / entry[1] * 100) / 100, entry[2])
		end
	end
	return Format.Commas(round(value))
end

-- A balance, rounded down so it never looks like more than the player has.
function Format.Credits(value)
	return short(value, math.floor)
end

-- A price, rounded up so it never looks cheaper than it is.
function Format.Price(value)
	return short(value, math.ceil)
end

-- "1 in 2,300", or nil for stones that were not a random roll.
function Format.Odds(odds)
	return odds and "1 in " .. Format.Commas(math.max(1, math.floor(odds + 0.5))) or nil
end

-- What an ore does to the stones of its machine: "x1.25 stone value"
function Format.Power(stone)
	local ore = Config.GetStone(stone.Id)
	return ore and Config.PowerText(ore.Power) .. " stone value" or ""
end

-- "Midas Touch (x3 Value), +12% Speed", or "No traits".
function Format.Traits(traits)
	local parts = {}
	for _, trait in ipairs(traits or {}) do
		local special = Config.GetSpecialTrait(trait.Name)
		table.insert(parts, special and string.format("%s (%s)", special.Name, special.Text) or string.match(trait.Text, "• (.+)$") or trait.Text)
	end
	return #parts > 0 and table.concat(parts, ", ") or "No traits"
end

function Format.SpecialTrait(traits)
	for _, trait in ipairs(traits or {}) do
		local special = Config.GetSpecialTrait(trait.Name)
		if special then
			return special
		end
	end
	return nil
end

return Format
