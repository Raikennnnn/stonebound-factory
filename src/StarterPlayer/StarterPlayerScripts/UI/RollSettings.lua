-- The player's choice of which rolls get the full screen animation.
-- Kept on this client only, so it resets when they leave.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Format = require(script.Parent:WaitForChild("Format"))

local RollSettings = {
	Animations = true,
	Mode = "Rarity", -- "Rarity" or "Odds"
	MinRarity = "Epic",
	NewStones = true, -- Rarity mode only: also animate a stone's first roll
	SpecialTraits = true, -- Rarity mode only: also animate any stone with a special trait
	MinOdds = 500000,
}

RollSettings.OddsChoices = { 100, 1000, 10000, 100000, 500000, 1000000, 10000000 }

function RollSettings.ShouldAnimate(result)
	if not RollSettings.Animations then
		return false
	end
	if RollSettings.Mode == "Odds" then
		return (result.Odds or 0) >= RollSettings.MinOdds
	end
	return (RollSettings.NewStones and result.IsNew == true)
		or (RollSettings.SpecialTraits and Format.SpecialTrait(result.Traits) ~= nil)
		or Config.GetRarity(result.Rarity).Tier >= Config.GetRarity(RollSettings.MinRarity).Tier
end

return RollSettings
