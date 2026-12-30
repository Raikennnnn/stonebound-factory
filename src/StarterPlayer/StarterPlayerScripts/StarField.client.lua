-- Bright, twinkling stars in front of Roblox's own faint ones, a dense band of
-- them across the sky, and now and then a falling star. Fewer on low graphics
-- quality.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

-- The server writes the middle of the plaza belts on the map.
local map = workspace:WaitForChild("StoneboundMap")
while not map:GetAttribute("BeltCenter") do
	map:GetAttributeChangedSignal("BeltCenter"):Wait()
end
local CENTER = map:GetAttribute("BeltCenter") * Vector3.new(1, 0, 1)
local DISTANCE = 1700
local COUNTS = { 90, 220, 420 } -- by graphics quality
local TWINKLES_A_FRAME = 6
local COLORS = {
	Color3.fromRGB(255, 255, 255), Color3.fromRGB(214, 228, 255), Color3.fromRGB(190, 212, 255),
	Color3.fromRGB(255, 240, 214), Color3.fromRGB(255, 222, 184),
}

local random = Random.new(1899)
local folder = Instance.new("Folder")
folder.Name = "StarField"
folder.Parent = workspace

-- The band runs around this axis, like the Milky Way.
local bandAxis = Vector3.new(0.75, 0.45, -0.5).Unit

local function direction(index)
	if index % 5 < 2 then
		-- In the band
		local side = bandAxis:Cross(Vector3.yAxis).Unit
		local other = bandAxis:Cross(side)
		local angle = random:NextNumber(0, math.pi * 2)
		local spread = random:NextNumber(-1, 1)
		return (side * math.cos(angle) + other * math.sin(angle) + bandAxis * spread * math.abs(spread) * 0.34).Unit
	end
	local height = random:NextNumber(0.1, 1)
	local angle = random:NextNumber(0, math.pi * 2)
	local flat = math.sqrt(1 - height ^ 2)
	return Vector3.new(math.cos(angle) * flat, height, math.sin(angle) * flat)
end

local stars = {}
for index = 1, COUNTS[#COUNTS] do
	local toward = direction(index)
	if toward.Y < 0 then
		toward *= Vector3.new(1, -1, 1)
	end
	toward = Vector3.new(toward.X, math.max(toward.Y, 0.09), toward.Z).Unit
	-- Many small ones, a few large ones.
	local size = 2.4 + random:NextNumber() ^ 5 * 7
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * size
	part.Color = COLORS[random:NextInteger(1, #COLORS)]
	part.Material = Enum.Material.Neon
	part.Transparency = random:NextNumber(0, 0.45)
	part.Position = CENTER + toward * DISTANCE
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	stars[index] = { Part = part, Rest = part.Transparency, Speed = random:NextNumber(0.6, 2.4), Phase = random:NextNumber(0, 6.28) }
end

local player = Players.LocalPlayer
local shown = 0
local function show()
	shown = COUNTS[player:GetAttribute("Quality") or 3]
	for index, star in ipairs(stars) do
		star.Part.Parent = index <= shown and folder or nil
	end
end
player:GetAttributeChangedSignal("Quality"):Connect(show)
show()

-- A few stars change a little every frame, which is plenty for a twinkle.
local cursor = 0
RunService.PreRender:Connect(function()
	local now = os.clock()
	for _ = 1, TWINKLES_A_FRAME do
		cursor = cursor % shown + 1
		local star = stars[cursor]
		star.Part.Transparency = math.clamp(star.Rest + math.sin(now * star.Speed + star.Phase) * 0.28, 0, 0.8)
	end
end)

local function fallingStar()
	local from = direction(3)
	from = Vector3.new(from.X, math.clamp(from.Y, 0.35, 0.8), from.Z).Unit
	local along = from:Cross(Vector3.yAxis).Unit * (random:NextNumber() < 0.5 and 1 or -1) - Vector3.yAxis * 0.45
	local start = CENTER + from * (DISTANCE - 60)
	local part = Instance.new("Part")
	part.Size = Vector3.new(1.6, 1.6, 90)
	part.CFrame = CFrame.lookAlong(start, along)
	part.Color = Color3.fromRGB(226, 238, 255)
	part.Material = Enum.Material.Neon
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	part.Parent = folder
	TweenService:Create(part, TweenInfo.new(1.1, Enum.EasingStyle.Linear), { CFrame = part.CFrame + along * 620 }):Play()
	TweenService:Create(part, TweenInfo.new(0.25), { Transparency = 0.15 }):Play()
	task.wait(0.7)
	TweenService:Create(part, TweenInfo.new(0.4), { Transparency = 1 }):Play()
	task.wait(0.5)
	part:Destroy()
end

task.spawn(function()
	while true do
		task.wait(random:NextNumber(14, 34))
		if (player:GetAttribute("Quality") or 3) > 1 then
			fallingStar()
		end
	end
end)
