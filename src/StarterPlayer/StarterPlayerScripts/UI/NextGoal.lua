-- Works out which purchase helps the player most right now. The foreman's
-- chalkboard shows it, and the windows use the same texts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local StateStore = require(script.Parent:WaitForChild("StateStore"))
local RemoteBridge = require(script.Parent:WaitForChild("RemoteBridge"))

local NextGoal = {}

-- Bins do not raise income by themselves; this is what more room is worth.
local BIN_WORTH = 0.06
local LUCK_MINUTES = 8 -- suggest Luck once it costs less than this much income
local PLATFORM_MINUTES = 12

local function incomeWith(parts)
	return Config.GetIncome(parts, StateStore.GetMachineTotals("Extractor"), StateStore.GetMachineTotals("Refinery"), StateStore.Snapshot.Refits)
end

function NextGoal.Income()
	return incomeWith(StateStore.Snapshot.Parts or {})
end

-- What a part does now and one level later, as two short texts.
function NextGoal.PartEffect(id, parts)
	local level = parts[id] or 0
	local better = table.clone(parts)
	better[id] = level + 1
	local none = Config.NewTraitTotals()
	local function dig(which)
		return Config.GetExtractorStats(which, none)
	end
	if id == "Drill" then
		return string.format("%.1f s", dig(parts).Interval), string.format("%.1f s per dig", dig(better).Interval)
	elseif id == "Elevator" then
		return string.format("x%.1f", dig(parts).StonesPerCycle), string.format("x%.1f stones", dig(better).StonesPerCycle)
	elseif id == "Scanner" then
		local now, after = dig(parts), dig(better)
		if after.StarChance > 0 then
			return string.format("%.1f%%", now.StarChance), string.format("%.1f%% star, %.1f%% crystal", after.StarChance, after.CrystalChance)
		elseif after.CrystalChance > 0 then
			return string.format("%.1f%%", now.CrystalChance), string.format("%.1f%% crystal, %d%% gold", after.CrystalChance, after.GoldChance)
		end
		return string.format("%d%%", now.GoldChance), string.format("%d%% gold", after.GoldChance)
	elseif id == "Press" then
		local effect = Config.PartEffect.PressValue
		return string.format("+%d%%", level * effect * 100), string.format("+%d%% value", (level + 1) * effect * 100)
	elseif id == "Boiler" then
		local effect = Config.PartEffect.BoilerDouble
		return string.format("%d%%", level * effect), string.format("%d%% chance of two", (level + 1) * effect)
	end
	return tostring(Config.GetBinCapacity(parts)), string.format("%d stones, %.1f h night", Config.GetBinCapacity(better), Config.GetNightHours(better))
end

-- { Title, Detail, Cost, Use } or { Title, Detail } while there is nothing to buy.
function NextGoal.Get()
	local snapshot = StateStore.Snapshot
	if not snapshot.TutorialComplete then
		return { Title = "FIRST THINGS FIRST", Detail = "Follow the yellow arrow." }
	end
	local parts = snapshot.Parts or {}
	if Config.GetPartTotal(parts) >= Config.GetRefitNeed(snapshot.Refits or 0) then
		return { Title = "THE GREAT REFIT", Detail = "Ready! Open MENU to see it.", Done = true }
	end

	local income = math.max(1, NextGoal.Income())
	local best
	for _, part in ipairs(Config.MachineParts) do
		local level = parts[part.Id] or 0
		local cost = Config.GetPartCost(part.Id, level)
		if cost then
			local better = table.clone(parts)
			better[part.Id] = level + 1
			local gain = part.Id == "Bins" and income * BIN_WORTH or incomeWith(better) - income
			local worth = math.max(gain, income * 0.001) / cost
			if not best or worth > best.Worth then
				local now, after = NextGoal.PartEffect(part.Id, parts)
				best = {
					Worth = worth, Cost = cost,
					Title = string.format("%s %d", string.upper(part.Name), level + 1),
					Detail = now .. " → " .. after,
					Use = function()
						return RemoteBridge.RequestUpgradePart(part.Id)
					end,
				}
			end
		end
	end

	-- Luck and platforms change what the lever gives, so they count by price.
	local luckCost = Config.GetLuckUpgradeCost(snapshot.LuckLevel or 0)
	if luckCost and luckCost <= income * LUCK_MINUTES and (not best or luckCost <= best.Cost * 2) then
		best = {
			Cost = luckCost, Title = "MORE LUCK",
			Detail = string.format("%d%% → %d%%", snapshot.BaseLuck, snapshot.BaseLuck + Config.LuckUpgrade.LuckPerLevel),
			Use = RemoteBridge.RequestUpgradeLuck,
		}
	end
	for _, platform in ipairs(StateStore.Platforms or {}) do
		if platform.IsNext and platform.UnlockCost <= income * PLATFORM_MINUTES then
			best = {
				Cost = platform.UnlockCost, Title = "ROLL PLATFORM " .. platform.PlatformNumber,
				Detail = "One more stone for every pull.",
				Use = function()
					return RemoteBridge.RequestUnlockPlatform(platform.Id)
				end,
			}
		end
	end
	if not best then
		return { Title = "EVERYTHING IS BUILT", Detail = "Hunt for rarer stones.", Done = true }
	end
	best.Minutes = math.max(0, best.Cost - (snapshot.Credits or 0)) / income
	return best
end

return NextGoal
