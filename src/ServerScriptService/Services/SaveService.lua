-- Keeps every player's progress in Roblox's own data storage.
--
-- Safety rules:
--   * A failed load is never mistaken for a new player, so nothing is ever
--     overwritten with an empty factory.
--   * Each save carries the id of the server that owns it. A server that lost
--     ownership (the player already joined another one) may no longer write.
--   * Studio uses its own store, so testing cannot touch real progress.

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local SaveService = {}

local STORE_NAME = "StoneboundFactory_v1"
local STUDIO_STORE_NAME = "StoneboundFactory_Studio_v1"
local AUTOSAVE_SECONDS = 60
local LOAD_TRIES = 5
local SAVE_TRIES = 4
local LOCK_SECONDS = 180 -- an owner that has been silent this long is gone
local LOCK_WAIT_SECONDS = 30 -- how long a joining player waits for the old server
local LOCK_RETRY_SECONDS = 5

local store
local serverId = game.JobId ~= "" and game.JobId or "studio-" .. math.random(1, 1e9)
local export -- function(player) returning plain data, or nil
local sessions = {} -- [player] = { Key, Owned, Busy }
local open = 0 -- saves that are still running
local wait = task.wait

local function keyOf(userId)
	return "player_" .. userId
end

-- Runs `call` again after a pause when Roblox's storage has a hiccup.
local function retry(tries, call)
	local ok, result
	for attempt = 1, tries do
		ok, result = pcall(call)
		if ok then
			return true, result
		end
		if string.find(tostring(result), "403", 1, true) then
			break -- not allowed at all, so trying again cannot help
		end
		if attempt < tries then
			wait(math.min(8, 2 ^ (attempt - 1)))
		end
	end
	return false, result
end

-- options: Export = function(player); Store, ServerId and Wait only for tests.
function SaveService.Init(options)
	export = options.Export
	serverId = options.ServerId or serverId
	wait = options.Wait or wait
	store = options.Store
	if not store then
		local ok, result = pcall(function()
			return DataStoreService:GetDataStore(RunService:IsStudio() and STUDIO_STORE_NAME or STORE_NAME)
		end)
		store = ok and result or nil
	end
end

-- Returns "Loaded", data | "New" | "Failed", reason. Yields.
function SaveService.Load(player)
	if not store then
		return "Failed", "Data storage is not available."
	end
	local key = keyOf(player.UserId)
	local deadline = os.clock() + LOCK_WAIT_SECONDS
	local waited = 0
	while true do
		local blocked = false
		local ok, record = retry(LOAD_TRIES, function()
			blocked = false
			return store:UpdateAsync(key, function(old)
				old = old or {}
				local lock = old.Lock
				if lock and lock.Server ~= serverId and os.time() - lock.Time < LOCK_SECONDS and waited < LOCK_WAIT_SECONDS then
					blocked = true
					return nil -- leave it untouched
				end
				old.Lock = { Server = serverId, Time = os.time() }
				return old
			end)
		end)
		if not ok then
			return "Failed", tostring(record)
		end
		if not blocked then
			sessions[player] = { Key = key, Owned = true }
			if type(record) == "table" and record.Data then
				return "Loaded", record.Data
			end
			return "New"
		end
		if not player.Parent then
			return "Failed", "The player left."
		end
		wait(LOCK_RETRY_SECONDS)
		waited = math.max(waited + LOCK_RETRY_SECONDS, LOCK_WAIT_SECONDS - (deadline - os.clock()))
	end
end

-- Without data only the ownership changes.
local function write(session, data, release)
	local lost = false
	local ok, reason = retry(SAVE_TRIES, function()
		lost = false
		store:UpdateAsync(session.Key, function(old)
			old = old or {}
			if old.Lock and old.Lock.Server ~= serverId then
				lost = true
				return nil
			end
			if data then
				old.Data = data
				old.SavedAt = os.time()
			end
			old.Lock = not release and { Server = serverId, Time = os.time() } or nil
			return old
		end)
	end)
	if lost then
		session.Owned = false
		return false, "Another server owns this save."
	end
	return ok, reason
end

-- Saves now. With `release` the player may join another server afterwards.
function SaveService.Save(player, release)
	local session = sessions[player]
	if not session or not session.Owned then
		return false
	end
	-- Taken before anything yields, so it is one consistent moment.
	local data = export(player)
	if release then
		sessions[player] = nil
	end
	if not data and not release then
		return false
	end
	open += 1
	while session.Busy do
		wait(0.1)
	end
	session.Busy = true
	local ok, reason = write(session, data, release)
	session.Busy = false
	open -= 1
	if not ok then
		warn(string.format("Could not save %d: %s", player.UserId, tostring(reason)))
	end
	return ok
end

function SaveService.IsSaving(player)
	local session = sessions[player]
	return session ~= nil and session.Owned
end

function SaveService.Start()
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for player in pairs(table.clone(sessions)) do
				task.spawn(SaveService.Save, player)
				task.wait(0.2) -- spread the requests out
			end
		end
	end)
	-- Roblox gives a closing server 30 seconds.
	game:BindToClose(function()
		for player in pairs(table.clone(sessions)) do
			task.spawn(SaveService.Save, player, true)
		end
		local deadline = os.clock() + 25
		while open > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return SaveService
