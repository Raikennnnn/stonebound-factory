-- Other players' factories: their prompts and signs are only for them, so they
-- are switched off here.

local Players = game:GetService("Players")

local LABELS = { InspectLabel = true, CollectionLabel = true, SellLabel = true, TutorialMarker = true, LockLabel = true }

local function quiet(object)
	if object:IsA("ProximityPrompt") then
		object.Enabled = false
		object:GetPropertyChangedSignal("Enabled"):Connect(function()
			object.Enabled = false
		end)
	elseif object:IsA("BillboardGui") and LABELS[object.Name] then
		object.Enabled = false
		object:GetPropertyChangedSignal("Enabled"):Connect(function()
			object.Enabled = false
		end)
	end
end

local function watch(lot)
	if lot:GetAttribute("OwnerUserId") == Players.LocalPlayer.UserId then
		return
	end
	lot.DescendantAdded:Connect(quiet)
	for _, object in ipairs(lot:GetDescendants()) do
		quiet(object)
	end
end

local lots = workspace:WaitForChild("StoneboundLots")
lots.ChildAdded:Connect(watch)
for _, lot in ipairs(lots:GetChildren()) do
	watch(lot)
end
