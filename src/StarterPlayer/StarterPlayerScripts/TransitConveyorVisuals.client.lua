local RunService = game:GetService("RunService")

local map = workspace:WaitForChild("StoneboundMap", 30)
if not map then
	warn("[MapVisualController] StoneboundMap was not found")
	return
end

-- The model can arrive before its streamed children. Wait for representative
-- map pieces so the one-time collector does not start with an empty model.
map:WaitForChild("transit_arrow", 30)
map:WaitForChild("event_crystal", 30)
map:WaitForChild("transit_drum_body", 30)

local UPDATE_INTERVAL = 1 / 24
local ARROW_SPEED = 16
local arrows = {}
local simpleAnimations = {}
local gearGroups = {}
local drumGroups = {}
local scaleGroup = nil
local pulsingLights = {}

local function getPart(name)
	local object = map:FindFirstChild(name, true)
	return object and object:IsA("BasePart") and object or nil
end

local function movementForPosition(position)
	-- Outer and inner lanes intentionally travel in opposite directions.
	if position.Z > 82 then
		return Vector3.new(1, 0, 0), 36
	elseif position.Z > 50 then
		return Vector3.new(-1, 0, 0), 36
	elseif position.Z < -141 then
		return Vector3.new(-1, 0, 0), 36
	elseif position.Z < -100 then
		return Vector3.new(1, 0, 0), 36
	elseif position.X > 243 then
		return Vector3.new(0, 0, -1), 33.75
	elseif position.X > 200 then
		return Vector3.new(0, 0, 1), 33.75
	elseif position.X < -279 then
		return Vector3.new(0, 0, 1), 33.75
	elseif position.X < -200 then
		return Vector3.new(0, 0, -1), 33.75
	end
	return nil, nil
end

-- Arrow rotation is authored permanently on the map. Runtime animation only
-- translates each arrow, so opposite lane directions cannot visually reset.

local function addSimple(name, kind, speed, phase)
	local object = getPart(name)
	if object then
		table.insert(simpleAnimations, {
			Part = object,
			Base = object.CFrame,
			Kind = kind,
			Speed = speed,
			Phase = phase or 0,
		})
	end
end

local function collectArrows()
	for _, object in ipairs(map:GetChildren()) do
		if object:IsA("BasePart") and object.Name:match("^transit_arrow%d*$") then
			local direction, spacing = movementForPosition(object.Position)
			local savedDirection = object:GetAttribute("ConveyorDirection")
			if typeof(savedDirection) == "Vector3" then
				direction = savedDirection
			end
			if direction and spacing then
				table.insert(arrows, {
					Part = object,
					Base = object.CFrame,
					Direction = direction,
					Spacing = spacing,
				})
			end
		end
	end
end

local function collectGearGroups()
	local centers = {
		getPart("eggshop_gear_disc"),
		getPart("eggshop_gear_disc2"),
	}
	for index, centerPart in ipairs(centers) do
		if centerPart then
			gearGroups[index] = {
				Pivot = centerPart.Position,
				Direction = index == 1 and 1 or -1,
				Parts = {},
			}
		end
	end
	for _, object in ipairs(map:GetChildren()) do
		if object:IsA("BasePart") and object.Name:match("^eggshop_gear_") then
			local bestIndex
			local bestDistance = math.huge
			for index, group in pairs(gearGroups) do
				local distance = (object.Position - group.Pivot).Magnitude
				if distance < bestDistance then
					bestDistance = distance
					bestIndex = index
				end
			end
			if bestIndex then
				table.insert(gearGroups[bestIndex].Parts, {
					Part = object,
					Base = object.CFrame,
				})
			end
		end
	end
end

local function collectDrumGroups()
	local bodies = {}
	for _, object in ipairs(map:GetChildren()) do
		if object:IsA("BasePart") and object.Name:match("^transit_drum_body%d*$") then
			table.insert(bodies, object)
		end
	end
	for index, body in ipairs(bodies) do
		drumGroups[index] = {
			Pivot = body.Position,
			Axis = body.Size.Z > body.Size.X and "Z" or "X",
			Parts = {},
		}
	end
	for _, object in ipairs(map:GetChildren()) do
		if object:IsA("BasePart")
			and (
				object.Name:match("^transit_drum_body%d*$")
				or object.Name:match("^transit_drum_band%d*$")
				or object.Name:match("^transit_drum_cap%d*$")
			)
		then
			local bestIndex
			local bestDistance = math.huge
			for index, group in ipairs(drumGroups) do
				local distance = (object.Position - group.Pivot).Magnitude
				if distance < bestDistance then
					bestDistance = distance
					bestIndex = index
				end
			end
			if bestIndex then
				table.insert(drumGroups[bestIndex].Parts, {
					Part = object,
					Base = object.CFrame,
				})
			end
		end
	end
end

local function collectPulsingLights()
	for _, object in ipairs(map:GetDescendants()) do
		if object:IsA("PointLight")
			and (object.Name == "MapLifeGlow" or object.Name == "MapAmbientGlow")
		then
			local parent = object.Parent
			local phase = 0
			if parent and parent:IsA("BasePart") then
				phase = (parent.Position.X + parent.Position.Z) * 0.013
			end
			table.insert(pulsingLights, {
				Light = object,
				Brightness = object.Brightness,
				Phase = phase,
			})
		end
	end
end

local function collectScaleGroup()
	local beam = getPart("scale_beam")
	if not beam then
		return
	end
	scaleGroup = {
		Pivot = beam.Position,
		Parts = {},
	}
	for _, name in ipairs({
		"scale_beam",
		"scale_chain",
		"scale_chain2",
		"scale_pan",
		"scale_pan2",
		"scale_sample_stone",
		"scale_coin_stack",
	}) do
		local object = getPart(name)
		if object then
			table.insert(scaleGroup.Parts, {
				Part = object,
				Base = object.CFrame,
			})
		end
	end
end

collectArrows()
collectGearGroups()
collectDrumGroups()
collectScaleGroup()
collectPulsingLights()

addSimple("event_containment_ring", "SpinY", 0.75)
addSimple("event_gimbal_ring", "SpinX", -0.9)
addSimple("event_crystal", "SpinBob", 0.65)
addSimple("event_pedestal_shard", "SpinY", 0.8, 0)
addSimple("event_pedestal_shard2", "SpinY", 0.8, 2.1)
addSimple("event_pedestal_shard3", "SpinY", 0.8, 4.2)
addSimple("featured_stone_preview", "SpinBob", 0.55, 0)
addSimple("featured_stone_preview2", "SpinBob", 0.55, 2.1)
addSimple("featured_stone_preview3", "SpinBob", 0.55, 4.2)
addSimple("spawn_emblem_diamond", "SpinY", 0.7)
addSimple("golden_egg", "Bob", 0.8)
addSimple("golden_egg_band", "SpinBob", 0.8)
addSimple("golden_egg_band2", "SpinBobReverse", 0.8)
addSimple("mutation_containment_ring", "SpinY", 0.65)
addSimple("mutation_core_crystal", "SpinBob", 0.6)

local animatedPartCount = #arrows + #simpleAnimations
for _, group in pairs(gearGroups) do
	animatedPartCount += #group.Parts
end
for _, group in ipairs(drumGroups) do
	animatedPartCount += #group.Parts
end
if scaleGroup then
	animatedPartCount += #scaleGroup.Parts
end

map:SetAttribute("DirectionAwareArrowCount", #arrows)
map:SetAttribute("OptimizedAnimatedPartCount", animatedPartCount)
map:SetAttribute("OptimizedAnimationRate", 24)
map:SetAttribute("MapLifePulseLightCount", #pulsingLights)

local accumulated = 0
RunService.Heartbeat:Connect(function(deltaTime)
	accumulated += deltaTime
	if accumulated < UPDATE_INTERVAL then
		return
	end
	accumulated %= UPDATE_INTERVAL

	local now = workspace:GetServerTimeNow()
	for _, info in ipairs(pulsingLights) do
		if info.Light.Parent then
			info.Light.Brightness = info.Brightness
				* (0.9 + math.sin(now * 1.35 + info.Phase) * 0.1)
		end
	end

	local travel = now * ARROW_SPEED
	for _, arrow in ipairs(arrows) do
		if arrow.Part.Parent then
			local offset = travel % arrow.Spacing
			arrow.Part.CFrame = arrow.Base + arrow.Direction * offset
		end
	end

	for _, animation in ipairs(simpleAnimations) do
		if animation.Part.Parent then
			local angle = now * animation.Speed * math.pi * 2
			local bob = math.sin(now * 2.2 + animation.Phase) * 0.8
			if animation.Kind == "SpinY" then
				animation.Part.CFrame = animation.Base * CFrame.Angles(0, angle, 0)
			elseif animation.Kind == "SpinX" then
				animation.Part.CFrame = animation.Base * CFrame.Angles(angle, 0, 0)
			elseif animation.Kind == "Bob" then
				animation.Part.CFrame = animation.Base + Vector3.new(0, bob, 0)
			elseif animation.Kind == "SpinBob" then
				animation.Part.CFrame = animation.Base * CFrame.Angles(0, angle, 0) + Vector3.new(0, bob, 0)
			elseif animation.Kind == "SpinBobReverse" then
				animation.Part.CFrame = animation.Base * CFrame.Angles(0, -angle, 0) + Vector3.new(0, bob, 0)
			end
		end
	end

	for _, group in pairs(gearGroups) do
		local rotation = CFrame.new(group.Pivot)
			* CFrame.Angles(now * group.Direction * 1.4, 0, 0)
			* CFrame.new(-group.Pivot)
		for _, item in ipairs(group.Parts) do
			if item.Part.Parent then
				item.Part.CFrame = rotation * item.Base
			end
		end
	end

	for _, group in ipairs(drumGroups) do
		local angle = now * 2.3
		local localRotation = group.Axis == "Z"
			and CFrame.Angles(0, 0, angle)
			or CFrame.Angles(angle, 0, 0)
		local rotation = CFrame.new(group.Pivot) * localRotation * CFrame.new(-group.Pivot)
		for _, item in ipairs(group.Parts) do
			if item.Part.Parent then
				item.Part.CFrame = rotation * item.Base
			end
		end
	end

	if scaleGroup then
		local swing = math.sin(now * 1.2) * math.rad(9)
		local rotation = CFrame.new(scaleGroup.Pivot)
			* CFrame.Angles(swing, 0, 0)
			* CFrame.new(-scaleGroup.Pivot)
		for _, item in ipairs(scaleGroup.Parts) do
			if item.Part.Parent then
				item.Part.CFrame = rotation * item.Base
			end
		end
	end
end)
