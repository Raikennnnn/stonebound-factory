-- Fits the effects to the player's device.
--
-- Uses the graphics level from the Roblox menu. With "Automatic" it watches the
-- frame rate instead and steps down when the game stutters. The result is the
-- attribute "Quality" on the local player: 1 low, 2 medium, 3 high. Other
-- scripts read it for how far away things still move.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local gameSettings = UserSettings():GetService("UserGameSettings")

local LEVELS = {
	{ Lights = 55, Smoke = 0, Post = false, Shadows = false, Clouds = false },
	{ Lights = 130, Smoke = 0.5, Post = false, Shadows = true, Clouds = true },
	{ Lights = 280, Smoke = 1, Post = true, Shadows = true, Clouds = true },
}
local LIGHT_NAMES = { MapLifeGlow = true, MapAmbientGlow = true, LotGlow = true }

local quality = 0
local automatic = 3

local lights = {} -- [light] = its part
local smokes = {} -- [emitter] = full rate

local function addLight(light)
	if light.Parent and light.Parent:IsA("BasePart") then
		lights[light] = light.Parent
	end
end

local function addDecor(object)
	if object:IsA("Light") then
		addLight(object)
	elseif object:IsA("ParticleEmitter") and not smokes[object] then
		smokes[object] = object.Rate
		object.Rate *= LEVELS[math.max(1, quality)].Smoke
	end
end
CollectionService:GetInstanceAddedSignal("Decor"):Connect(addDecor)
CollectionService:GetInstanceRemovedSignal("Decor"):Connect(function(object)
	lights[object] = nil
	smokes[object] = nil
end)
for _, object in ipairs(CollectionService:GetTagged("Decor")) do
	addDecor(object)
end
workspace.DescendantAdded:Connect(function(object)
	if object:IsA("PointLight") and LIGHT_NAMES[object.Name] then
		task.defer(addLight, object)
	end
end)
for _, object in ipairs(workspace:GetDescendants()) do
	if object:IsA("PointLight") and LIGHT_NAMES[object.Name] then
		addLight(object)
	end
end

local function wantedQuality()
	local saved = gameSettings.SavedQualityLevel.Value -- 0 is Automatic
	if saved == 0 then
		return automatic
	end
	return saved <= 3 and 1 or saved <= 7 and 2 or 3
end

local function apply()
	local wanted = wantedQuality()
	if wanted == quality then
		return
	end
	quality = wanted
	player:SetAttribute("Quality", quality)
	local level = LEVELS[quality]
	for emitter, rate in pairs(smokes) do
		emitter.Rate = rate * level.Smoke
	end
	for _, effect in ipairs(Lighting:GetChildren()) do
		if effect:IsA("DepthOfFieldEffect") or effect:IsA("SunRaysEffect") then
			effect.Enabled = level.Post
		elseif effect:IsA("BloomEffect") then
			effect.Enabled = quality > 1
		end
	end
	Lighting.GlobalShadows = level.Shadows
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		clouds.Enabled = level.Clouds
	end
end
apply()
gameSettings:GetPropertyChangedSignal("SavedQualityLevel"):Connect(apply)

-- Lamps far from the camera are switched off. Checked a few times a second.
task.spawn(function()
	while true do
		task.wait(0.4)
		local reach = LEVELS[quality].Lights
		local eye = workspace.CurrentCamera.CFrame.Position
		for light, part in pairs(lights) do
			if light.Parent then
				light.Enabled = (part.Position - eye).Magnitude < reach
			else
				lights[light] = nil
			end
		end
	end
end)

-- Automatic: five slow seconds lower the level, half a minute of smooth play
-- raises it again.
local frames, elapsed, slow, smooth = 0, 0, 0, 0
RunService.Heartbeat:Connect(function(dt)
	frames += 1
	elapsed += dt
	if elapsed < 1 then
		return
	end
	local rate = frames / elapsed
	frames, elapsed = 0, 0
	slow = rate < 38 and slow + 1 or 0
	smooth = rate > 55 and smooth + 1 or 0
	if slow >= 5 and automatic > 1 then
		automatic -= 1
		slow = 0
		apply()
	elseif smooth >= 30 and automatic < 3 then
		automatic += 1
		smooth = 0
		apply()
	end
end)
