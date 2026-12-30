-- Daily tasks and special orders.
--
-- Three tasks a day, the same for a player all day (days change at midnight
-- UTC). One order at a time: a customer wants a certain kind of refined stone,
-- and every one sold at the market counts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local QuestService = {}
local PlayerDataService

local DAY = 24 * 60 * 60
local TASKS_A_DAY = 3
local TASK_MINUTES = 12 -- a task pays this many minutes of income
local TASK_SHARDS = 3
local ORDER_PAUSE = 120
local ORDER_BONUS = 2.5 -- times what the stones sell for

-- Goals are { least, most }. Buying is only asked of players who can afford it.
local TASKS = {
	{ Kind = "Roll", Text = "Pull the lever %d times", Goal = { 10, 20 } },
	{ Kind = "Sell", Text = "Sell at the market %d times", Goal = { 5, 10 } },
	{ Kind = "Refine", Text = "Refine %d stones", Goal = { 40, 100 } },
	{ Kind = "DigGold", Text = "Dig up %d gold stones or better", Goal = { 6, 15 } },
	{ Kind = "Buy", Text = "Buy %d stones from the platforms", Goal = { 2, 4 }, MinIncome = 400 },
	{ Kind = "BuyRare", Text = "Buy %d Rare stones or better", Goal = { 2, 10 }, MinIncome = 900 },
	{ Kind = "Upgrade", Text = "Upgrade your factory %d times", Goal = { 2, 4 } },
}

local CUSTOMERS = {
	{ Name = "Tilda the Baker", Line = "My new oven needs a proper stone floor." },
	{ Name = "Captain Oro", Line = "Ballast for the ship. The pretty kind." },
	{ Name = "Old Bram", Line = "Sixty years a mason, and I still run out." },
	{ Name = "Finch the Clockmaker", Line = "Tiny gears need very good stone." },
	{ Name = "Miss Quill", Line = "The library steps have worn right through." },
	{ Name = "Nurse Ivy", Line = "Warm stones, for the cold wing." },
	{ Name = "The Twins", Line = "We're building a tower. Don't tell Mum." },
}

local function today()
	return math.floor(os.time() / DAY)
end

local function rounded(value)
	local step = 10 ^ math.max(1, math.floor(math.log10(math.max(10, value))) - 1)
	return math.floor(value / step + 0.5) * step
end

local function newTasks(player, day)
	local income = PlayerDataService.GetIncome(player)
	local random = Random.new(day * 7919 + player.UserId % 1000003)
	local pool = {}
	for _, task in ipairs(TASKS) do
		if income >= (task.MinIncome or 0) then
			table.insert(pool, task)
		end
	end
	random:Shuffle(pool)
	local tasks = {}
	for index = 1, math.min(TASKS_A_DAY, #pool) do
		local task = pool[index]
		local goal = random:NextInteger(task.Goal[1], task.Goal[2])
		if task.Kind == "BuyRare" then
			-- About six minutes of income, at the price of a cheap Rare stone.
			goal = math.clamp(math.floor(income * 6 / 1800), task.Goal[1], task.Goal[2])
		end
		tasks[index] = {
			Kind = task.Kind,
			Text = string.format(task.Text, goal),
			Goal = goal,
			Count = 0,
			Credits = math.max(1000, rounded(income * TASK_MINUTES)),
			Shards = TASK_SHARDS,
			Claimed = false,
		}
	end
	return tasks
end

local function newOrder(player)
	local profile = PlayerDataService.Get(player)
	local dig = Config.GetExtractorStats(profile.Parts, PlayerDataService.GetMachineTraitTotals(player, "Extractor"))
	local prices = Config.GetRefineryStats(profile.Parts, PlayerDataService.GetMachineTraitTotals(player, "Refinery"), profile.Refits).Prices
	local choices = { { Id = "Basic", Goal = math.random(3, 6) * 5, Shards = 1 } }
	if dig.GoldChance > 0 then
		table.insert(choices, { Id = "Gold", Goal = math.random(4, 10), Shards = 2 })
	end
	if dig.CrystalChance > 0 then
		table.insert(choices, { Id = "Crystal", Goal = math.random(2, 4), Shards = 4 })
	end
	if dig.StarChance > 0 then
		table.insert(choices, { Id = "Star", Goal = 1, Shards = 8 })
	end
	local pick = choices[math.random(#choices)]
	local customer = CUSTOMERS[math.random(#CUSTOMERS)]
	return {
		Customer = customer.Name,
		Line = customer.Line,
		Material = pick.Id,
		Goal = pick.Goal,
		Count = 0,
		Credits = math.max(250, rounded(prices[pick.Id] * dig.OrePower * pick.Goal * ORDER_BONUS)),
		Shards = pick.Shards,
	}
end

-- Gives new tasks on a new day, and the next order when its pause is over.
-- Returns true when something changed.
function QuestService.Refresh(player)
	local profile = PlayerDataService.Get(player)
	if not profile or not profile.TutorialComplete then
		return false
	end
	local quests, changed = profile.Quests, false
	if quests.Day ~= today() then
		quests.Day = today()
		quests.Tasks = newTasks(player, quests.Day)
		changed = true
	end
	if not quests.Order and os.time() >= (quests.OrderAt or 0) then
		quests.Order = newOrder(player)
		quests.OrderAt = nil
		changed = true
	end
	quests.DayEnds = (quests.Day + 1) * DAY
	return changed
end

local function count(item, amount)
	if item.Count < item.Goal then
		item.Count = math.min(item.Goal, item.Count + amount)
	end
end

local function matches(task, kind, details)
	if task.Kind == "DigGold" then
		return kind == "Dig" and details ~= "Basic"
	elseif task.Kind == "BuyRare" then
		return kind == "Buy" and Config.GetRarity(details.Rarity).Tier >= 2
	end
	return task.Kind == kind
end

function QuestService.Record(player, kind, amount, details)
	local profile = PlayerDataService.Get(player)
	if not profile then
		return
	end
	QuestService.Refresh(player)
	local quests = profile.Quests
	for _, task in ipairs(quests.Tasks or {}) do
		if matches(task, kind, details) then
			count(task, amount)
		end
	end
	if kind == "Sell" and quests.Order then
		count(quests.Order, details[quests.Order.Material] or 0)
	end
end

function QuestService.Init(dataService)
	PlayerDataService = dataService
	PlayerDataService.OnEvent(QuestService.Record)
end

local function pay(player, item)
	PlayerDataService.AddCredits(player, item.Credits)
	PlayerDataService.Get(player).Shards += item.Shards
	return string.format("+%d Credits and %d Shard%s.", item.Credits, item.Shards, item.Shards == 1 and "" or "s")
end

-- what: a task number, or "Order".
function QuestService.Claim(player, what)
	local profile = PlayerDataService.Get(player)
	local quests = profile and profile.Quests or {}
	if what == "Order" then
		local order = quests.Order
		if not order or order.Count < order.Goal then
			return { Ok = false, Message = "That order is not finished yet." }
		end
		quests.Order = nil
		quests.OrderAt = os.time() + ORDER_PAUSE
		return { Ok = true, Message = order.Customer .. " is happy! " .. pay(player, order) }
	end
	local task = type(what) == "number" and (quests.Tasks or {})[what]
	if not task or task.Claimed or task.Count < task.Goal then
		return { Ok = false, Message = "That task is not finished yet." }
	end
	task.Claimed = true
	return { Ok = true, Message = "Task done! " .. pay(player, task) }
end

function QuestService.SkipOrder(player)
	local profile = PlayerDataService.Get(player)
	if not profile or not profile.Quests.Order then
		return { Ok = false, Message = "There is no order to pass on." }
	end
	profile.Quests.Order = nil
	profile.Quests.OrderAt = os.time() + ORDER_PAUSE
	return { Ok = true, Message = "Order passed on. The next customer comes in two minutes." }
end

return QuestService
