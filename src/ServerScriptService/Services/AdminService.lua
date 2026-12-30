-- Chat commands for testing. Only the owner of the game may use them; in
-- Studio everyone who can open the place may. Type /admin in the chat for the
-- list.
--
-- Before the first command the progress is kept in the save, so /undo brings
-- it back, even in a later session.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.Shared.Config)

local AdminService = {}

local services -- PlayerDataService, RollingService, MaterialService, ProgressionService, QuestService, LotService
local options -- Broadcast, Export, Tell
local backups = {} -- [player] = progress before the first command

local SUFFIXES = { k = 1e3, m = 1e6, b = 1e9, t = 1e12, qa = 1e15 }
local MAX_CREDITS = 9e18
local PLACES = { -- measured like the places in the building scripts, see MapPlace
	spawn = Vector3.new(-535, 30, -98), gallery = Vector3.new(-436, 29, -122), hall = Vector3.new(-612, 29, -98),
	potion = Vector3.new(-903, 29, -40), exchange = Vector3.new(-903, 29, -157), eggs = Vector3.new(-192, 29, -98),
	forge = Vector3.new(-696, 29, -122),
}

function AdminService.IsAdmin(player)
	return RunService:IsStudio() or (game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId)
end

---------------------------------------------------------------------------
-- Reading what was typed
---------------------------------------------------------------------------

local function plain(text)
	return (string.gsub(string.lower(text), "[^%w]", ""))
end

local function trim(text)
	return string.match(text, "^%s*(.-)%s*$")
end

-- "250", "1,500", "2.5m" -> number, or nil
local function readNumber(text)
	local digits, suffix = string.match(string.lower(string.gsub(text or "", "[,%s]", "")), "^(%d*%.?%d+)(%a*)$")
	local number = tonumber(digits)
	if not number or (suffix ~= "" and not SUFFIXES[suffix]) then
		return nil
	end
	return number * (SUFFIXES[suffix] or 1)
end

local function readWhole(text, least, most)
	local number = readNumber(text)
	return number and math.clamp(math.floor(number), least, most)
end

-- The entry whose name fits best: the same, then the same start, then inside.
local function find(entries, text)
	local wanted = plain(text)
	if wanted == "" then
		return nil
	end
	local starts, inside
	for _, entry in ipairs(entries) do
		local name = plain(entry.Name)
		if name == wanted then
			return entry
		elseif string.sub(name, 1, #wanted) == wanted then
			starts = starts or entry
		elseif string.find(name, wanted, 1, true) then
			inside = inside or entry
		end
	end
	return starts or inside
end

local function exact(entries, text)
	for _, entry in ipairs(entries) do
		if plain(entry.Name) == plain(text) then
			return entry
		end
	end
	return nil
end

local NORMAL_TRAITS = {}
for _, id in ipairs(Config.TraitOrder) do
	table.insert(NORMAL_TRAITS, { Name = Config.Traits[id].Name, Id = id })
end

-- "gold frost crystal, epic with midas touch, profit" -> a list of ores ready
-- to be given. A rarity stands for its six ores, "all" for every ore.
local function readOres(text)
	local oresText, traitText = string.match(text, "^(.-)%s+with%s+(.+)$")
	oresText = oresText or text
	local traits = {}
	for _, part in ipairs(string.split(traitText or "", ",")) do
		if trim(part) ~= "" then
			local special, normal = find(Config.SpecialTraits, part), find(NORMAL_TRAITS, part)
			if special then
				table.insert(traits, special.Id)
			elseif normal then
				table.insert(traits, normal.Id)
			else
				return nil, "I do not know the trait \"" .. trim(part) .. "\"."
			end
		end
	end
	local list = {}
	local function add(ore, mutation)
		table.insert(list, services.RollingService.Build(ore.Id, mutation, traits))
	end
	for _, part in ipairs(string.split(oresText, ",")) do
		part = trim(part)
		local mutation, first, rest = "None", string.match(part, "^(%S+)%s+(.+)$")
		local rarity = exact(Config.Rarities, part)
		if part == "" then
			continue
		elseif rarity or plain(part) == "all" then
			for _, ore in ipairs(Config.Stones) do
				if not rarity or ore.Rarity == rarity.Name then
					add(ore, "None")
				end
			end
			continue
		end
		local found = first and exact(Config.Mutations, first)
		if found then
			mutation, part = found.Name, rest
		end
		local ore = find(Config.Stones, part)
		if not ore then
			return nil, "I do not know the ore \"" .. part .. "\"."
		end
		add(ore, mutation)
	end
	if #list == 0 then
		return nil, "Which ore? For example: frost crystal"
	end
	return list
end

local function namesOf(list)
	if #list > 4 then
		return #list .. " ores"
	end
	local names = {}
	for index, stone in ipairs(list) do
		names[index] = stone.DisplayName
	end
	return table.concat(names, ", ")
end

---------------------------------------------------------------------------
-- Commands: { name, what to type after it, what it does, run }
-- run(player, text, profile) returns ok, message.
---------------------------------------------------------------------------

local function useProgress(player, data)
	local settings = services.PlayerDataService.Get(player).Settings
	local lot = services.LotService.Get(player)
	services.PlayerDataService.Initialize(player)
	services.PlayerDataService.SetSettings(player, settings)
	if data then
		data.LastSeen = os.time() -- no night shift for the time in between
		services.PlayerDataService.Import(player, data)
	end
	services.PlayerDataService.SetLotIndex(player, lot.Index)
	services.RollingService.SkipAll(player)
	services.MaterialService.Load(player, data and data.Materials)
end

local function fillMachine(machine)
	return function(player, text)
		local list, problem = readOres(text)
		if not list then
			return false, problem
		end
		local first = Config.GetFirstSlot(machine)
		local profile = services.PlayerDataService.Get(player)
		for place = 1, Config.SlotsPerMachine do
			profile.Equipped[first + place - 1] = nil
			if list[place] then
				local stone = services.PlayerDataService.AddStone(player, list[place])
				services.PlayerDataService.EquipStone(player, stone.Uid, first + place - 1)
			end
		end
		services.MaterialService.OnEquipmentChanged(player)
		return true, machine .. ": " .. namesOf({ table.unpack(list, 1, Config.SlotsPerMachine) })
	end
end

local COMMANDS = {
	{ "credits", "5m", "sets your Credits", function(_, text, profile)
		local amount = readNumber(text)
		if not amount then
			return false, "How many? For example: /credits 5m"
		end
		profile.Credits = math.min(math.floor(amount), MAX_CREDITS)
		return true, "Credits set."
	end },
	{ "shards", "500", "sets your Shards", function(_, text, profile)
		local amount = readWhole(text, 0, 1e9)
		if not amount then
			return false, "How many? For example: /shards 500"
		end
		profile.Shards = amount
		return true, "Shards set to " .. amount .. "."
	end },
	{ "ore", "gold frost crystal, sunstone", "gives you ores. Also: a rarity, \"all\", or \"sunstone with midas touch\"", function(player, text)
		local list, problem = readOres(text)
		if not list then
			return false, problem
		end
		for _, stone in ipairs(list) do
			services.PlayerDataService.AddStone(player, stone)
		end
		return true, "You got " .. namesOf(list) .. "."
	end },
	{ "extractor", "frost crystal, ember geode", "gives you up to 3 ores and puts them in the Extractor", fillMachine("Extractor") },
	{ "refinery", "moonstone, voidstone", "the same for the Refinery", fillMachine("Refinery") },
	{ "next", "gold sunstone", "the next lever pull shows this ore (one for each platform)", function(player, text)
		local list, problem = readOres(text)
		if not list then
			return false, problem
		end
		services.RollingService.ForceNext(player, list)
		return true, "Next pull: " .. namesOf(list)
	end },
	{ "boost", "10", "machines run this many times faster (1 to 50, until you leave)", function(player, text)
		local times = readNumber(text)
		if not times then
			return false, "How much? For example: /boost 10"
		end
		times = math.clamp(times, 1, 50)
		services.MaterialService.SetBoost(player, times)
		return true, times == 1 and "Machines run at normal speed." or string.format("Machines run %g times faster.", times)
	end },
	{ "fill", "", "fills the Extractor's bin at once", function(player)
		return true, services.MaterialService.Fill(player) .. " stones dug up."
	end },
	{ "parts", "10", "sets the level of all machine parts, or of one: /parts drill 5", function(_, text, profile)
		local name, level = string.match(text, "^(.-)%s*([%d%.]+)$")
		level = readWhole(level, 0, Config.MaxPartLevel)
		local part = name and name ~= "" and (find(Config.MachineParts, name) or Config.GetPart(string.gsub(name, "^%l", string.upper)))
		if not level or (name ~= "" and not part) then
			return false, "For example: /parts 10 or /parts drill 5"
		end
		for id in pairs(profile.Parts) do
			if not part or part.Id == id then
				profile.Parts[id] = level
			end
		end
		return true, (part and part.Name or "All machine parts") .. ": level " .. level
	end },
	{ "luck", "10", "sets the Luck upgrades (0 to 10)", function(player, text, profile)
		local level = readWhole(text, 0, Config.LuckUpgrade.MaxLevel)
		if not level then
			return false, "For example: /luck 10"
		end
		profile.LuckLevel = level
		services.PlayerDataService.RefreshBaseLuck(player)
		return true, "Luck upgrades: " .. level
	end },
	{ "platforms", "6", "opens this many roll platforms", function(_, text, profile)
		local count = readWhole(text, 1, Config.MaxRollPlatforms)
		if not count then
			return false, "For example: /platforms 6"
		end
		profile.PlatformCount = count
		for index = 1, Config.MaxRollPlatforms do
			profile.UnlockedPlatforms["Platform" .. index] = index <= count
		end
		return true, count .. " roll platform" .. (count == 1 and "" or "s") .. " open."
	end },
	{ "refits", "2", "sets how many Great Refits you did", function(player, text, profile)
		local count = readWhole(text, 0, 100)
		if not count then
			return false, "For example: /refits 2"
		end
		profile.Refits = count
		services.PlayerDataService.RefreshBaseLuck(player)
		return true, "Great Refits: " .. count
	end },
	{ "skiptutorial", "", "finishes the tutorial and gives the first Cobble Stone", function(player, _, profile)
		if profile.TutorialComplete then
			return false, "The tutorial is already finished."
		end
		if not profile.StarterStonePurchased then
			local stone = services.RollingService.Build("CobbleStone", "None", { "MutationChance" })
			services.PlayerDataService.AddStone(player, stone)
			services.PlayerDataService.EquipStone(player, stone.Uid, 1)
		end
		profile.StarterStonePurchased, profile.StarterStoneEquipped, profile.TutorialGoldProduced = true, true, true
		services.PlayerDataService.SetTutorialStage(player, 10)
		return true, "Tutorial finished."
	end },
	{ "quests", "", "gives new daily tasks and a new order", function(player, _, profile)
		if not profile.TutorialComplete then
			return false, "Quests start after the tutorial: /skiptutorial"
		end
		profile.Quests = {}
		services.QuestService.Refresh(player)
		return true, "New tasks and a new order."
	end },
	{ "speed", "60", "how fast you walk (16 is normal)", function(player, text)
		local speed = readNumber(text)
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not speed or not humanoid then
			return false, "For example: /speed 60"
		end
		humanoid.WalkSpeed = math.clamp(speed, 4, 200)
		return true, "Walking speed: " .. humanoid.WalkSpeed
	end },
	{ "go", "gallery", "takes you to home, spawn, gallery, hall, potion, exchange, eggs or forge", function(player, text)
		local lot = services.LotService.Get(player)
		local home = lot and lot.Model:FindFirstChild("FactorySpawn")
		local place = plain(text) == "home" and home and home.Position + Vector3.new(0, 4, 0) or PLACES[plain(text)]
			and PLACES[plain(text)] + require(script.Parent.MapPlace).Shift
		if not place or not player.Character then
			return false, "Where to? home, spawn, gallery, hall, potion, exchange, eggs or forge"
		end
		player.Character:PivotTo(CFrame.new(place))
		return true, "Here you are."
	end },
	{ "reset", "", "starts from zero like a new player (/undo brings your progress back)", function(player)
		useProgress(player, nil)
		return true, "You are a new player now. /undo brings your progress back."
	end },
	{ "undo", "", "brings back your progress from before the first command", function(player)
		local backup = backups[player]
		if not backup then
			return false, "There is nothing to undo."
		end
		backups[player] = nil
		useProgress(player, backup)
		return true, "Your progress from before the first command is back."
	end },
}
-- These do not change the progress.
local HARMLESS = { speed = true, go = true, boost = true, undo = true, next = true }

local byName = {}
for _, command in ipairs(COMMANDS) do
	byName[command[1]] = command
end

local function listText()
	local lines = { "Admin commands:" }
	for _, command in ipairs(COMMANDS) do
		table.insert(lines, string.format("/%s%s : %s", command[1], command[2] ~= "" and " " .. command[2] or "", command[3]))
	end
	return table.concat(lines, "\n")
end

-- Runs "credits 5m". Returns { Ok, Message, List }.
function AdminService.Run(player, name, text)
	if not AdminService.IsAdmin(player) then
		return nil
	end
	if name == "admin" then
		return { Ok = true, Message = listText(), List = true }
	end
	local command = byName[name]
	local profile = services.PlayerDataService.Get(player)
	if not command or not profile then
		return { Ok = false, Message = command and "Your factory is still loading." or "There is no command /" .. name .. "." }
	end
	if not HARMLESS[name] and not backups[player] then
		backups[player] = options.Export(player)
	end
	local ran, ok, message = pcall(command[4], player, trim(text or ""), profile)
	if not ran then
		warn("[Admin]", name, ok)
		ok, message = false, "That did not work. The reason is in the Output window."
	end
	local lot = services.LotService.Get(player)
	profile = services.PlayerDataService.Get(player)
	if lot and profile then
		lot.Model:SetAttribute("PlatformCount", profile.PlatformCount)
	end
	services.MaterialService.PublishParts(player)
	options.Broadcast(player)
	return { Ok = ok, Message = message }
end

-- The kept progress travels with the save.
function AdminService.GetBackup(player)
	return backups[player]
end

function AdminService.SetBackup(player, data)
	backups[player] = type(data) == "table" and data or nil
end

function AdminService.Clear(player)
	backups[player] = nil
end

function AdminService.Init(serviceTable, optionTable)
	services, options = serviceTable, optionTable
end

function AdminService.Start()
	local names = { "admin" }
	for _, command in ipairs(COMMANDS) do
		table.insert(names, command[1])
	end
	for _, name in ipairs(names) do
		local chat = Instance.new("TextChatCommand")
		chat.Name = name
		chat.PrimaryAlias = "/" .. name
		chat.AutocompleteVisible = RunService:IsStudio() -- other players need not see them
		chat.Triggered:Connect(function(source, message)
			local player = Players:GetPlayerByUserId(source.UserId)
			local response = player and AdminService.Run(player, name, string.match(message, "^%S+%s*(.*)$"))
			if response then
				options.Tell(player, response)
			end
		end)
		chat.Parent = TextChatService
	end
end

return AdminService
