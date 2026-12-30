-- Words on the map: an invisible plate that carries text, and the text itself.
-- Plates face along their frame's LookVector.

local Finish = require(script.Parent.Finish)

local Fixtures = {}

function Fixtures.Canvas(parent, width, height, frame)
	local plate = Finish.Part(parent, "TextPlate", Vector3.new(width, height, 0.05), frame, "Screen")
	plate.CanCollide, plate.CanTouch, plate.CanQuery = false, false, false
	plate.Transparency = 1
	plate.CastShadow = false
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignText"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0.1
	gui.MaxDistance = 320
	gui.Parent = plate
	return gui
end

function Fixtures.Text(parent, words, color, x, y, width, height)
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(x, y)
	label.Size = UDim2.fromScale(width, height)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = words
	label.Parent = parent
	return label
end

return Fixtures
