-- The player's choice of which rolls get the full screen animation.
-- The server keeps a copy, so it is the same next time.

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

local SAVED = { "Animations", "Mode", "MinRarity", "NewStones", "SpecialTraits", "MinOdds" }

-- Takes over the choices saved on the server.
function RollSettings.Load(saved)
	for _, name in ipairs(SAVED) do
		if saved and saved[name] ~= nil then
			RollSettings[name] = saved[name]
		end
	end
end

-- Sends the choices to the server, once the player stops clicking.
local version = 0
function RollSettings.Save()
	version += 1
	local current = version
	task.delay(0.8, function()
		if version == current then
			local choices = {}
			for _, name in ipairs(SAVED) do
				choices[name] = RollSettings[name]
			end
			ReplicatedStorage.StoneboundRemotes.SaveSettings:FireServer(choices)
		end
	end)
end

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
