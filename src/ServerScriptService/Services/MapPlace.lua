-- Where the map stands. The places in the building scripts were measured with
-- the middle of the plaza at MEASURED_AT. Adding Shift gives the same place on
-- the map where it stands now, so the whole map can be moved in Studio.

local MEASURED_AT = Vector3.new(-555.05, 0, -98.55)

local deck = workspace:WaitForChild("StoneboundMap"):WaitForChild("plaza_deck")

local MapPlace = {}

MapPlace.Middle = deck.Position * Vector3.new(1, 0, 1)
MapPlace.Shift = MapPlace.Middle - MEASURED_AT

return MapPlace
