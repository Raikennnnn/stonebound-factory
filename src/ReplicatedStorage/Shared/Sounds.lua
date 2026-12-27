-- Every world sound in one place. All of them are free Pro Sound Effects
-- recordings from Roblox's own audio library, so any place may use them.
-- Client only: each player hears sounds from where they stand.

local Debris = game:GetService("Debris")

local Sounds = {}

-- { id, volume, playback speed, distance it can be heard, start time }
Sounds.List = {
	LeverPull = { 9125626478, 0.9, 1.15, 70 },
	LeverReturn = { 9116711303, 0.35, 0.75, 50 },
	Shuffle = { 9125875480, 0.24, 1.08, 55, 0.4 },
	Tick = { 9116785204, 0.8, 1.5, 45, 0.07 },
	StoneLand = { 9125869797, 0.55, 0.85, 70 },
	StoneSlam = { 9125392433, 0.5, 1.1, 110, 0.35 },
	Chime = { 9125644775, 0.8, 1, 90 },
	Whoosh = { 9120749311, 0.12, 1.5, 60, 0.4 },
	Clank = { 9116711303, 0.3, 0.55, 60 },
	SteamBurst = { 9116495722, 0.5, 1, 80 },
	Chuff = { 9119622151, 0.16, 0.9, 55 },
	CrateLift = { 9113967113, 0.7, 1, 45 },
	Coins = { 9113849583, 0.25, 1.05, 60 },
	Sale = { 9113728049, 0.6, 1, 70 },
	Rock = { 9125869797, 0.5, 1, 70 },
	-- Loops
	Drill = { 9112840256, 0.2, 0.92, 60 },
	Gears = { 9116946720, 0.05, 0.8, 50 },
	Boiler = { 9112839293, 0.16, 1.02, 60 },
	LotBelt = { 9113910518, 0.05, 0.9, 40 },
	TransitBelt = { 9112890083, 0.12, 0.8, 60 },
	Waterfall = { 9120550276, 0.5, 0.85, 260 },
	Bubbles = { 9112752570, 0.18, 0.9, 40 },
	Energy = { 9125674114, 0.14, 0.7, 110 },
}

local function build(name, parent)
	local data = Sounds.List[name]
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = "rbxassetid://" .. data[1]
	sound.Volume = data[2]
	sound.PlaybackSpeed = data[3]
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 8
	sound.RollOffMaxDistance = data[4]
	sound.TimePosition = data[5] or 0
	sound.Parent = parent
	return sound
end

local function pointAt(position)
	local holder = Instance.new("Attachment")
	holder.Name = "SoundPoint"
	holder.Parent = workspace.Terrain
	holder.WorldPosition = position
	return holder
end

-- One sound at a place. `volume` and `speed` multiply the values above.
function Sounds.At(position, name, volume, speed)
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - position).Magnitude > Sounds.List[name][4] + 40 then
		return
	end
	local holder = pointAt(position)
	local sound = build(name, holder)
	sound.Volume *= volume or 1
	-- A little variety, so repeats do not sound copied.
	sound.PlaybackSpeed *= (speed or 1) * (0.97 + math.random() * 0.06)
	sound:Play()
	Debris:AddItem(holder, 8)
end

-- An endless sound at a place, started at a random point of the recording.
function Sounds.Loop(position, name)
	local sound = build(name, pointAt(position))
	sound.Looped = true
	task.spawn(function()
		if not sound.IsLoaded then
			sound.Loaded:Wait()
		end
		sound:Play()
		sound.TimePosition = math.random() * sound.TimeLength
	end)
	return sound
end

return Sounds
