-- The factories behind the lots: four modeled buildings in two rows of seven.
-- Every copy has its own brick color and its own dark windows, so the rows do
-- not repeat.

local MapPlace = require(script.Parent.MapPlace)
local PlazaModels = require(script.Parent.PlazaModels)

local Skyline = {}

local GROUND = 21.45 -- a little below the land around the lots
local ROW = 449 -- from the middle of the plaza to the middle of a building
local GAP = 98
local SMOKE = { 2.2, 3, 7 }

local BRICKS = {
	Color3.fromRGB(126, 70, 54), Color3.fromRGB(104, 66, 60), Color3.fromRGB(134, 90, 64),
	Color3.fromRGB(96, 76, 74), Color3.fromRGB(118, 82, 70),
}

local ROWS = {
	{ Side = 1, Sets = { "Gasworks", "Clockworks", "Mill", "Foundry", "Gasworks", "Mill", "Clockworks" } },
	{ Side = -1, Sets = { "Mill", "Foundry", "Gasworks", "Clockworks", "Mill", "Foundry", "Gasworks" } },
}

-- Trees that stand where a factory goes make room.
local function clearTrees(greenery, position, width, depth)
	for _, piece in ipairs(greenery) do
		local offset = piece.Position - position
		if piece.Parent and math.abs(offset.X) < width / 2 + 8 and math.abs(offset.Z) < depth / 2 + 10 then
			piece:Destroy()
		end
	end
end

function Skyline.Build(map)
	local parent = Instance.new("Model")
	parent.Name = "Skyline"
	local random = Random.new(1887)
	local greenery = {}
	for _, piece in ipairs(map:GetDescendants()) do
		if piece:IsA("BasePart") and (string.find(piece.Name, "^tree_") or piece.Name == "Bush") then
			table.insert(greenery, piece)
		end
	end
	local count = 0
	for _, row in ipairs(ROWS) do
		for index, set in ipairs(row.Sets) do
			count += 1
			local position = MapPlace.Middle + Vector3.new((index - 4) * GAP + random:NextNumber(-7, 7), GROUND, row.Side * ROW)
			clearTrees(greenery, position, 62, 30)
			PlazaModels.Place(parent, set, CFrame.lookAlong(position, Vector3.new(0, 0, -row.Side)), {
				Color = BRICKS[count % #BRICKS + 1], DarkPane = random:NextInteger(1, 3), Smoke = SMOKE,
			})
		end
	end
	parent.Parent = map
end

return Skyline
