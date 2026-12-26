local map = workspace:WaitForChild("StoneboundMap", 30)

if not map then
	warn("[MapRuntime] StoneboundMap was not found")
	return
end

local CONVEYOR_SPEED = 16
local CONVEYOR_LANES = {
	-- Outer loop runs clockwise; inner loop runs counter-clockwise.
	{ "transit_lane_outer_north", Vector3.new(1, 0, 0) },
	{ "transit_lane_inner_north", Vector3.new(-1, 0, 0) },
	{ "transit_lane_outer_south", Vector3.new(-1, 0, 0) },
	{ "transit_lane_inner_south", Vector3.new(1, 0, 0) },
	{ "transit_lane_outer_west", Vector3.new(0, 0, -1) },
	{ "transit_lane_inner_west", Vector3.new(0, 0, 1) },
	{ "transit_lane_outer_east", Vector3.new(0, 0, 1) },
	{ "transit_lane_inner_east", Vector3.new(0, 0, -1) },
}

local function configureVisibleConveyorLanes()
	-- Drive the actual visible lane meshes. This removes the transparent
	-- collision overlays that could feel like invisible blocks at lane edges.
	local existing = map:FindFirstChild("WorkingConveyorSurfaces")
	if existing then
		existing:Destroy()
	end

	local count = 0
	for _, laneData in ipairs(CONVEYOR_LANES) do
		local lane = map:FindFirstChild(laneData[1], true)
		if lane and lane:IsA("BasePart") then
			lane.Anchored = true
			lane.CanCollide = true
			lane.CanTouch = false
			lane.CanQuery = true
			lane.AssemblyLinearVelocity = laneData[2] * CONVEYOR_SPEED
			lane:SetAttribute("ConveyorSpeed", CONVEYOR_SPEED)
			lane:SetAttribute("ConveyorDirection", laneData[2])
			lane:SetAttribute("IsWorkingConveyor", true)
			count += 1
		end
	end

	map:SetAttribute("WorkingConveyorSurfaceCount", 0)
	map:SetAttribute("WorkingVisibleConveyorLaneCount", count)
	map:SetAttribute("ConveyorUsesVisibleLanes", true)
	map:SetAttribute("ConveyorSpeed", CONVEYOR_SPEED)
	return count
end

local function startMapAmbience()
	local soundCount = 0
	local lightCount = 0
	local emitterCount = 0
	for _, object in ipairs(map:GetDescendants()) do
		if object:IsA("Sound") and object.Name:match("^MapLife") then
			object:Play()
			soundCount += 1
		elseif object:IsA("PointLight")
			and (object.Name == "MapLifeGlow" or object.Name == "MapAmbientGlow")
		then
			lightCount += 1
		elseif object:IsA("ParticleEmitter")
			and (object.Name:match("^MapLife") or object.Name == "MapAmbientSparks")
		then
			emitterCount += 1
		end
	end
	map:SetAttribute("MapLifeSoundCount", soundCount)
	map:SetAttribute("MapLifeLightCount", lightCount)
	map:SetAttribute("MapLifeEmitterCount", emitterCount)
	map:SetAttribute("MapLifeRevision", 2)
end

local function configureCornerConveyors()
	local existing = map:FindFirstChild("WorkingCornerConveyors")
	if existing then
		existing:Destroy()
	end

	-- Imported curved MeshPart hulls fill the hollow center of each bend.
	-- Disable those inaccurate hulls and replace only the road surface with
	-- thin tangent segments whose tops match the straight lanes.
	for _, object in ipairs(map:GetDescendants()) do
		local lowerName = string.lower(object.Name)
		if object:IsA("BasePart")
			and string.sub(lowerName, 1, 8) == "transit_"
			and string.find(lowerName, "_corner_", 1, true)
		then
			object.CanCollide = false
			object.CanTouch = false
			object.CanQuery = false
		end
	end

	local northOuter = map:FindFirstChild("transit_lane_outer_north", true)
	local northInner = map:FindFirstChild("transit_lane_inner_north", true)
	local rightOuter = map:FindFirstChild("transit_lane_outer_west", true)
	if not (northOuter and northInner and rightOuter) then
		return 0
	end

	local centerLeftX = northOuter.Position.X - northOuter.Size.X * 0.5
	local centerRightX = northOuter.Position.X + northOuter.Size.X * 0.5
	local centerTopZ = rightOuter.Position.Z + rightOuter.Size.Z * 0.5
	local centerBottomZ = rightOuter.Position.Z - rightOuter.Size.Z * 0.5
	local outerRadius = math.abs(northOuter.Position.Z - centerTopZ)
	local innerRadius = math.abs(northInner.Position.Z - centerTopZ)
	local surfaceTopY = northOuter.Position.Y + northOuter.Size.Y * 0.5 + 0.015

	local folder = Instance.new("Folder")
	folder.Name = "WorkingCornerConveyors"
	folder.Parent = map

	local corners = {
		{ Center = Vector2.new(centerRightX, centerTopZ), Start = 0, Finish = math.pi * 0.5, Name = "TopRight" },
		{ Center = Vector2.new(centerLeftX, centerTopZ), Start = math.pi * 0.5, Finish = math.pi, Name = "TopLeft" },
		{ Center = Vector2.new(centerLeftX, centerBottomZ), Start = math.pi, Finish = math.pi * 1.5, Name = "BottomLeft" },
		{ Center = Vector2.new(centerRightX, centerBottomZ), Start = math.pi * 1.5, Finish = math.pi * 2, Name = "BottomRight" },
	}
	local laneSpecs = {
		{ Radius = outerRadius, DirectionSign = -1, Name = "Outer" },
		{ Radius = innerRadius, DirectionSign = 1, Name = "Inner" },
	}
	local segmentCount = 12
	local angleStep = (math.pi * 0.5) / segmentCount
	local count = 0

	for _, corner in ipairs(corners) do
		for _, laneSpec in ipairs(laneSpecs) do
			for index = 1, segmentCount do
				local theta = corner.Start + (index - 0.5) * angleStep
				local sinTheta = math.sin(theta)
				local cosTheta = math.cos(theta)
				local tangentIncreasing = Vector3.new(-sinTheta, 0, cosTheta)
				local direction = tangentIncreasing * laneSpec.DirectionSign
				local position = Vector3.new(
					corner.Center.X + laneSpec.Radius * cosTheta,
					surfaceTopY - 0.05,
					corner.Center.Y + laneSpec.Radius * sinTheta
				)

				local segment = Instance.new("Part")
				segment.Name = string.format("%s_%s_%02d", corner.Name, laneSpec.Name, index)
				segment.Size = Vector3.new(laneSpec.Radius * angleStep + 1.4, 0.1, 14)
				segment.CFrame = CFrame.fromMatrix(position, tangentIncreasing, Vector3.yAxis)
				segment.Transparency = 1
				segment.Anchored = true
				segment.CanCollide = true
				segment.CanTouch = false
				segment.CanQuery = true
				segment.CastShadow = false
				segment.AssemblyLinearVelocity = direction * CONVEYOR_SPEED
				segment:SetAttribute("ConveyorDirection", direction)
				segment:SetAttribute("ConveyorSpeed", CONVEYOR_SPEED)
				segment:SetAttribute("IsWorkingConveyor", true)
				segment.Parent = folder
				count += 1
			end
		end
	end

	map:SetAttribute("WorkingCornerConveyorCount", count)
	map:SetAttribute("CornerConveyorSegmentCount", segmentCount)
	map:SetAttribute("CornerCollisionMode", "FlushTangentSegments")
	return count
end

task.defer(function()
	local conveyorCount = configureVisibleConveyorLanes()
	local cornerCount = configureCornerConveyors()
	startMapAmbience()
	local expectedCornerCount = 4 * 2 * 12
	map:SetAttribute("EmbeddedAnimationClipCount", 0)
	map:SetAttribute("EmbeddedAnimationsPlaying", false)
	map:SetAttribute("MapAnimationController", "OptimizedProceduralClient")
	map:SetAttribute("TransitArrowController", "OptimizedProceduralClient")
	map:SetAttribute(
		"ConveyorOperational",
		conveyorCount == #CONVEYOR_LANES and cornerCount == expectedCornerCount
	)

	if conveyorCount ~= #CONVEYOR_LANES then
		warn(string.format("[MapRuntime] Configured %d/%d visible conveyor lanes", conveyorCount, #CONVEYOR_LANES))
	end
	if cornerCount ~= expectedCornerCount then
		warn(string.format("[MapRuntime] Configured %d/%d corner conveyor segments", cornerCount, expectedCornerCount))
	end
end)
