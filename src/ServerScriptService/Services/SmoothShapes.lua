-- Round and rounded shapes that plain parts cannot make: rings, arches, domes,
-- mouldings, gear wheels, rounded plates. They are cut from parts once, in
-- Studio, and kept in ServerStorage.SmoothShapes (studio-tools/bake-shapes).
-- A shape that is missing there is cut when the server starts, which takes a
-- moment and leaves its edges less smooth.
--
-- Unless noted, a flat shape (plate, arch, gear) faces along its frame's
-- LookVector, and an upright shape (disc, ring, dome) stands along UpVector.

local GeometryService = game:GetService("GeometryService")
local ServerStorage = game:GetService("ServerStorage")

local Finish = require(script.Parent.Finish)

local SmoothShapes = {}

local V = Vector3.new
local CF = CFrame.new
local FAR = 400
local FLAT = CFrame.Angles(math.pi / 2, 0, 0) -- lays an upright disc against the view

local cache = {}

local function solid(shape, size, frame)
	local part = Instance.new("Part")
	part.Shape = shape
	part.Size = size
	part.CFrame = frame or CFrame.identity
	part.Anchored = true
	return part
end

local function block(size, frame)
	return solid(Enum.PartType.Block, size, frame)
end

local function cylinder(radius, height, frame)
	return solid(Enum.PartType.Cylinder, V(height, radius * 2, radius * 2), (frame or CFrame.identity) * CFrame.Angles(0, 0, math.pi / 2))
end

local function options(fidelity)
	return { CollisionFidelity = fidelity or Enum.CollisionFidelity.Hull, RenderFidelity = Enum.RenderFidelity.Automatic }
end

local function carve(method, base, others, fidelity)
	local function run(list)
		local result = GeometryService[method](GeometryService, base, list, options(fidelity))
		return type(result) == "table" and result[1] or result
	end
	if method ~= "IntersectAsync" then
		return run(others)
	end
	-- Several others count as one joined shape, so they go one at a time.
	for _, other in ipairs(others) do
		base = run({ other })
	end
	return base
end

local function join(parts, fidelity)
	local first = table.remove(parts, 1)
	return #parts > 0 and carve("UnionAsync", first, parts, fidelity) or first
end

-- A cylinder has 24 sides, which shows on big circles. Four of them turned
-- against each other and cut down to what they share have 96.
local function disc(radius, height, frame)
	if radius < 2.5 then
		return cylinder(radius, height, frame)
	end
	frame = frame or CFrame.identity
	local others = {}
	for index = 1, 3 do
		table.insert(others, cylinder(radius, height, frame * CFrame.Angles(0, math.rad(index * 3.75), 0)))
	end
	return carve("IntersectAsync", cylinder(radius, height, frame), others)
end

-- Returns { Part, Frame }. Cutting can fail when a server is busy, so it gets
-- three tries; then `spare` (a plain part) takes its place.
local function shape(key, build, spare)
	if cache[key] then
		return cache[key]
	end
	local stored = ServerStorage:FindFirstChild("SmoothShapes")
	stored = stored and stored:FindFirstChild(key)
	if stored then
		cache[key] = { Part = stored, Frame = stored.CFrame }
		return cache[key]
	end
	local part
	for _ = 1, 3 do
		local ok, result = pcall(build)
		if ok and result then
			part = result
			break
		end
		warn("[SmoothShapes]", key, result)
		task.wait(0.2)
	end
	part = part or spare()
	part.Anchored = true
	part.CanTouch = false
	if part:IsA("PartOperation") then
		part.UsePartColor = true
		pcall(function()
			part.SmoothingAngle = part:GetAttribute("Smooth") or 40 -- only Studio may set this
		end)
	end
	cache[key] = { Part = part, Frame = part.CFrame }
	return cache[key]
end

-- Copies a shape into the world. scale: a Vector3 along the axes of `frame`.
local function place(parent, name, template, frame, look, scale)
	local part = template.Part:Clone()
	part.Name = name
	local offset = template.Frame
	if scale then
		local along = offset:VectorToObjectSpace(scale)
		part.Size *= V(math.abs(along.X), math.abs(along.Y), math.abs(along.Z))
		offset = CF(offset.Position * scale) * offset.Rotation
	end
	part.CFrame = frame * offset
	Finish.Set(part, look)
	part.Parent = parent
	return part
end

local function keyOf(...)
	local words = { ... }
	for index, word in ipairs(words) do
		words[index] = type(word) == "number" and string.format("%.2f", word) or tostring(word)
	end
	return table.concat(words, " ")
end

---------------------------------------------------------------------------
-- Upright shapes. `frame` is the middle of the foot.
---------------------------------------------------------------------------

function SmoothShapes.Disc(parent, name, radius, height, frame, look)
	-- One disc, stretched to size: a plain cylinder when it is small.
	local big = radius >= 2.5
	local template = shape(big and "disc" or "small disc", function()
		return big and disc(10, 1, CF(0, 0.5, 0)) or cylinder(10, 1, CF(0, 0.5, 0))
	end, function()
		return cylinder(10, 1, CF(0, 0.5, 0))
	end)
	return place(parent, name, template, frame, look, V(radius / 10, height, radius / 10))
end

-- halfAngle (degrees): keeps only that much to both sides of +Z.
function SmoothShapes.Ring(parent, name, outer, inner, height, frame, look, halfAngle)
	local template = shape(keyOf("ring", outer, inner, height, halfAngle or 180), function()
		local cuts = { disc(inner, height * 3) }
		if halfAngle then
			for _, side in ipairs({ -1, 1 }) do
				table.insert(cuts, block(V(FAR, FAR, FAR), CFrame.Angles(0, math.rad(side * halfAngle), 0) * CF(side * FAR / 2, 0, 0)))
			end
		end
		return carve("SubtractAsync", disc(outer, height, CF(0, height / 2, 0)), cuts, Enum.CollisionFidelity.PreciseConvexDecomposition)
	end, function()
		return cylinder(outer, 0.05)
	end)
	return place(parent, name, template, frame, look)
end

-- A round moulding lying flat: `radius` to the middle of its bar, `thick` across.
local RATIOS = { 0.012, 0.03, 0.08, 0.18, 0.34 }
function SmoothShapes.Torus(parent, name, radius, thick, frame, look)
	if radius < 0.8 then
		-- Too small to see the rounding: a plain collar is much lighter.
		local collar = SmoothShapes.Disc(parent, name, radius + thick * 0.45, thick * 0.8, frame * CF(0, -thick * 0.4, 0), look)
		collar.CanCollide, collar.CanQuery = false, false
		return collar
	end
	local ratio = RATIOS[1]
	for _, option in ipairs(RATIOS) do
		if math.abs(math.log(option * radius / thick)) < math.abs(math.log(ratio * radius / thick)) then
			ratio = option
		end
	end
	local base, bar = 10, 10 * ratio
	local template = shape(keyOf("torus", ratio * 100), function()
		-- Eight-sided rods around the circle; smooth shading makes them round.
		local steps, rods = ratio < 0.05 and 64 or 28, {}
		local length = 2 * (base + bar / 2) * math.tan(math.pi / steps)
		local rod = carve("IntersectAsync", block(V(length, bar, bar)), { block(V(length, bar, bar), CFrame.Angles(math.pi / 4, 0, 0)) })
		for index = 0, steps - 1 do
			local copy = rod:Clone()
			copy.CFrame = CFrame.Angles(0, index / steps * math.pi * 2, 0) * CF(0, 0, base)
			table.insert(rods, copy)
		end
		local round = join(rods)
		round:SetAttribute("Smooth", 60)
		return round
	end, function()
		return cylinder(base + bar / 2, bar)
	end)
	local wide = (radius + thick / 2) / (base + bar / 2)
	local part = place(parent, name, template, frame, look, V(wide, thick / bar, wide))
	part.CanCollide, part.CanQuery = false, false
	return part
end

-- Half a ball on its flat side.
function SmoothShapes.Dome(parent, name, radius, height, frame, look)
	local template = shape("dome", function()
		return carve("SubtractAsync", solid(Enum.PartType.Ball, V(4, 4, 4)), { block(V(9, 9, 9), CF(0, -4.5, 0)) })
	end, function()
		return cylinder(2, 2, CF(0, 1, 0))
	end)
	return place(parent, name, template, frame, look, V(radius / 2, height / 2, radius / 2))
end

-- A bell jar: straight sides with a round top.
function SmoothShapes.Jar(parent, name, radius, straight, frame, look)
	local template = shape(keyOf("jar", radius, straight), function()
		return join({
			cylinder(radius, straight, CF(0, straight / 2, 0)),
			solid(Enum.PartType.Ball, Vector3.one * radius * 2, CF(0, straight, 0)),
		})
	end, function()
		return cylinder(radius, straight + radius, CF(0, (straight + radius) / 2, 0))
	end)
	return place(parent, name, template, frame, look)
end

-- A quarter of a hollow ball, open towards -Z and closed at the top.
function SmoothShapes.Shell(parent, name, outer, inner, frame, look)
	local template = shape(keyOf("shell", outer, inner), function()
		return carve("SubtractAsync", solid(Enum.PartType.Ball, Vector3.one * outer * 2), {
			solid(Enum.PartType.Ball, Vector3.one * inner * 2),
			block(Vector3.one * FAR, CF(0, -FAR / 2, 0)),
			block(Vector3.one * FAR, CF(0, 0, -FAR / 2)),
		}, Enum.CollisionFidelity.PreciseConvexDecomposition)
	end, function()
		return block(V(outer * 2, 0.4, outer), CF(0, 0.2, outer / 2))
	end)
	return place(parent, name, template, frame, look)
end

-- A cut gem: eight sides, a flat table on top and a point below.
function SmoothShapes.Gem(parent, name, radius, height, frame, look)
	local template = shape("gem", function()
		-- The first part must stand straight: the result takes over its axes.
		local others = {}
		for index = 0, 3 do
			table.insert(others, block(V(20, 4, 4), CFrame.Angles(0, index * math.pi / 4, 0) * CFrame.Angles(math.pi / 4, 0, 0)))
		end
		local gem = carve("IntersectAsync", block(V(20, 4, 20), CF(0, -0.85, 0)), others)
		gem:SetAttribute("Smooth", 0)
		return gem
	end, function()
		return cylinder(2.8, 4)
	end)
	local reach = 2 * math.sqrt(2)
	local part = place(parent, name, template, frame, look, V(radius / reach, height / (reach + 1.15), radius / reach))
	return part
end

---------------------------------------------------------------------------
-- Flat shapes, seen from the front
---------------------------------------------------------------------------

local function plateParts(width, height, depth, radius)
	local parts = { block(V(width - radius * 2, height, depth)), block(V(width, height - radius * 2, depth)) }
	for _, x in ipairs({ -1, 1 }) do
		for _, y in ipairs({ -1, 1 }) do
			table.insert(parts, cylinder(radius, depth, CF(x * (width / 2 - radius), y * (height / 2 - radius), 0) * FLAT))
		end
	end
	return parts
end

-- A plate with round corners. `frame` is its middle.
function SmoothShapes.Plate(parent, name, width, height, depth, radius, frame, look)
	local template = shape(keyOf("plate", width, height, depth, radius), function()
		return join(plateParts(width, height, depth, radius))
	end, function()
		return block(V(width, height, depth))
	end)
	return place(parent, name, template, frame, look)
end

-- A rounded plate that ends in a point on its +X side, like a road sign.
function SmoothShapes.Pointer(parent, name, width, height, depth, frame, look)
	local template = shape(keyOf("pointer", width, height, depth), function()
		local parts = plateParts(width, height, depth, height * 0.22)
		local side = height * 0.86 / math.sqrt(2) + 0.05
		table.insert(parts, block(V(side, side, depth), CF(width / 2 - 0.05, 0, 0) * CFrame.Angles(0, 0, math.pi / 4)))
		return join(parts)
	end, function()
		return block(V(width, height, depth))
	end)
	return place(parent, name, template, frame, look)
end

-- A plate with a half round top. `frame` is the middle of its foot.
function SmoothShapes.Arched(parent, name, width, height, depth, frame, look)
	local template = shape(keyOf("arched", width, height, depth), function()
		local straight = height - width / 2
		return join({ block(V(width, straight, depth), CF(0, straight / 2, 0)), disc(width / 2, depth, CF(0, straight, 0) * FLAT) })
	end, function()
		return block(V(width, height, depth), CF(0, height / 2, 0))
	end)
	return place(parent, name, template, frame, look)
end

-- The top of a ring standing upright: everything above `low`. `frame` is the
-- middle of the circle. right = true keeps only the +X half.
function SmoothShapes.Arch(parent, name, outer, inner, depth, low, frame, look, right)
	local template = shape(keyOf("arch", outer, inner, depth, low, right), function()
		local cuts = { disc(inner, depth * 3, FLAT), block(Vector3.one * FAR, CF(0, low - FAR / 2, 0)) }
		if right then
			table.insert(cuts, block(Vector3.one * FAR, CF(-FAR / 2, 0, 0)))
		end
		return carve("SubtractAsync", disc(outer, depth, FLAT), cuts, Enum.CollisionFidelity.PreciseConvexDecomposition)
	end, function()
		return block(V(outer * 2, outer - inner, depth), CF(0, outer, 0))
	end)
	return place(parent, name, template, frame, look)
end

-- A gear wheel with round windows between its spokes.
function SmoothShapes.Gear(parent, name, radius, thick, frame, look, teeth, windows)
	teeth, windows = teeth or 14, windows or 5
	local template = shape(keyOf("gear", teeth, windows), function()
		local size = 10
		local body = { disc(size * 0.86, 2, FLAT) }
		for index = 0, teeth - 1 do
			local turn = CFrame.Angles(0, 0, index / teeth * math.pi * 2)
			local wide = size * 0.86 * math.pi / teeth
			table.insert(body, block(V(wide * 1.05, size * 0.2, 2), turn * CF(0, size * 0.84, 0)))
			table.insert(body, block(V(wide * 0.72, size * 0.4, 2), turn * CF(0, size * 0.84, 0)))
		end
		local wheel = carve("IntersectAsync", join(body), { disc(size, 3, FLAT) })
		local holes = { cylinder(size * 0.09, 9, FLAT) }
		for index = 0, windows - 1 do
			table.insert(holes, cylinder(size * math.min(0.19, 0.9 / windows), 9, CFrame.Angles(0, 0, (index + 0.5) / windows * math.pi * 2) * CF(0, size * 0.52, 0) * FLAT))
		end
		return carve("SubtractAsync", wheel, holes)
	end, function()
		return cylinder(10, 2, FLAT)
	end)
	return place(parent, name, template, frame, look, V(radius / 10, radius / 10, thick / 2))
end

-- A wide gear wheel lying in the floor, open in the middle.
function SmoothShapes.FloorGear(parent, name, outer, inner, height, teeth, frame, look)
	local template = shape(keyOf("floorgear", outer, inner, height, teeth), function()
		local root = outer * 0.94
		local body = { disc(root, height, CF(0, height / 2, 0)) }
		local wide = root * math.pi / teeth
		for index = 0, teeth - 1 do
			local at = CFrame.Angles(0, index / teeth * math.pi * 2, 0) * CF(0, height / 2, root)
			table.insert(body, block(V(wide * 1.08, height, outer * 0.06), at))
			table.insert(body, block(V(wide * 0.8, height, outer * 0.16), at))
		end
		local wheel = carve("IntersectAsync", join(body), { disc(outer, height * 3) })
		return carve("SubtractAsync", wheel, { disc(inner, height * 3) })
	end, function()
		return cylinder(outer, height, CF(0, height / 2, 0))
	end)
	return place(parent, name, template, frame, look)
end

-- A long flat diamond for floor inlays, pointing along Z.
function SmoothShapes.Diamond(parent, name, width, length, height, frame, look)
	local template = shape("diamond", function()
		local side = 10 / math.sqrt(2)
		return carve("IntersectAsync", block(V(20, 1, 20)), { block(V(side, 1, side), CFrame.Angles(0, math.pi / 4, 0)) })
	end, function()
		return block(V(6, 1, 6))
	end)
	local part = place(parent, name, template, frame, look, V(width / 10, height, length / 10))
	part.CanCollide = false
	return part
end

-- Keeps every shape cut so far in `folder`. Run in Studio, not in the game.
function SmoothShapes.Store(folder)
	local count = 0
	for key, template in pairs(cache) do
		template.Part.Name = key
		template.Part.Parent = folder
		count += 1
	end
	return count
end

return SmoothShapes
