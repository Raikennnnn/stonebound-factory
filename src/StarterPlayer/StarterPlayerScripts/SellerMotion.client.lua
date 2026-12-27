-- Brings the seller behind each market stand to life. They wander between the
-- till, the scale and the shelf, greet customers and celebrate a sale.
-- The server (SellBooth) places the character; each client moves it.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local StoneRecipe = require(game:GetService("ReplicatedStorage").Shared.StoneRecipe)
local Format = require(script.Parent:WaitForChild("UI"):WaitForChild("Format"))

-- Roblox's own R15 animations, free for every game.
local ANIMATIONS = {
	Idle = "rbxassetid://507766388",
	Walk = "rbxassetid://507777826",
	Wave = "rbxassetid://507770239",
	Cheer = "rbxassetid://507770677",
}
local WALK_SPEED = 4.2
local WALK_ANIMATION_SPEED = 9 -- studs per second the walk was drawn for
local GREET_DISTANCE = 13
local GREET_AGAIN = 25 -- seconds
local VIEW_DISTANCE = 160
local GREETINGS = { "Welcome!", "Got stones to sell?", "Hey! What did you bring?", "Good to see you!" }
local THANKS = { "Sold!", "Nice haul!", "Pleasure doing business!", "Great stones!" }
local GOLD_THANKS = { "Ooh, shiny!", "Now that sparkles!" }

local random = Random.new()

local function pick(list)
	return list[random:NextInteger(1, #list)]
end

-- A speech bubble over the seller's head. A new one replaces the old.
local function say(head, text)
	local old = head:FindFirstChild("SpeechBubble")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "SpeechBubble"
	gui.Size = UDim2.fromOffset(260, 46)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.1, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 60
	local bubble = Instance.new("TextLabel")
	bubble.AnchorPoint = Vector2.new(0.5, 1)
	bubble.Position = UDim2.fromScale(0.5, 1)
	bubble.Size = UDim2.fromOffset(0, 34)
	bubble.AutomaticSize = Enum.AutomaticSize.X
	bubble.BackgroundColor3 = Color3.fromRGB(252, 248, 236)
	bubble.TextColor3 = Color3.fromRGB(38, 42, 66)
	bubble.Font = Enum.Font.GothamBold
	bubble.TextSize = 17
	bubble.Text = text
	bubble.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = bubble
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 14), UDim.new(0, 14)
	padding.Parent = bubble
	local scale = Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = bubble
	gui.Parent = head
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(3, function()
		if gui.Parent then
			TweenService:Create(scale, TweenInfo.new(0.15), { Scale = 0 }):Play()
			task.wait(0.15)
			gui:Destroy()
		end
	end)
end

local function nameTag(model, head)
	local gui = Instance.new("BillboardGui")
	gui.Name = "SellerTag"
	gui.Size = UDim2.fromOffset(180, 34)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 1.2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 40
	gui.Adornee = head
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 15
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = model:GetAttribute("SellerName") or "Seller"
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(10, 14, 26)
	stroke.Thickness = 2
	stroke.Parent = label
	gui.Parent = model
end

-- Is there anything better than a Basic stone in this crate?
local function shiny(text)
	for _, stone in ipairs(StoneRecipe.Split(text)) do
		if StoneRecipe.Read(stone).Material.Id ~= "Basic" then
			return true
		end
	end
	return false
end

local function run(model)
	local booth = model.Parent
	local lot = booth.Parent
	local counter = booth:WaitForChild("booth_counter", 20)
	local humanoid = model:WaitForChild("Humanoid", 20)
	local root = model:WaitForChild("HumanoidRootPart", 20)
	local head = model:WaitForChild("Head", 20)
	local animator = humanoid and humanoid:WaitForChild("Animator", 20)
	if not (counter and root and head and animator) then
		return
	end
	nameTag(model, head)
	local lift = Vector3.new(0, model:GetAttribute("RootHeight") or 3, 0)

	local spots = {}
	for _, name in ipairs({ "Till", "Scale", "Shelf", "Front" }) do
		local hand = counter:WaitForChild(name .. "Hand", 20)
		if not hand then
			return
		end
		spots[name] = { Hand = hand, Rest = hand.Position, Stand = hand:GetAttribute("Stand") + lift }
	end

	local tracks = {}
	for name, id in pairs(ANIMATIONS) do
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		tracks[name] = animator:LoadAnimation(animation)
		tracks[name].Looped = name == "Idle" or name == "Walk"
		tracks[name].Priority = (name == "Idle" and Enum.AnimationPriority.Idle) or (name == "Walk" and Enum.AnimationPriority.Movement) or Enum.AnimationPriority.Action
	end
	tracks.Idle:Play()

	-- The right hand reaches for whatever they are working on.
	local reach
	if model:FindFirstChild("RightUpperArm") and model:FindFirstChild("RightHand") then
		reach = Instance.new("IKControl")
		reach.Type = Enum.IKControlType.Position
		reach.ChainRoot = model.RightUpperArm
		reach.EndEffector = model.RightHand
		reach.Target = spots.Till.Hand
		reach.SmoothTime = 0.08
		reach.Weight = 0
		reach.Parent = humanoid
	end

	local alive = true
	local position, look = spots.Front.Stand.Position, spots.Front.Stand.LookVector
	local goal, goalLook = position, look
	local speed = 0
	local working -- the spot being worked at
	local customer -- the character they are turned toward

	local connection = RunService.PreSimulation:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if not camera or (camera.CFrame.Position - position).Magnitude > VIEW_DISTANCE then
			return
		end
		-- Walk: speeds up, and slows down before the goal.
		local gap = goal - position
		local distance = gap.Magnitude
		local wanted = distance > 0.03 and math.min(WALK_SPEED, distance * 5 + 0.4) or 0
		speed += (wanted - speed) * math.min(1, dt * 9)
		if distance > 0.001 and wanted > 0 then
			position += gap.Unit * math.min(distance, speed * dt)
		end
		local walking = distance > 0.25
		if walking and not tracks.Walk.IsPlaying then
			tracks.Walk:Play(0.2)
		elseif not walking and tracks.Walk.IsPlaying then
			tracks.Walk:Stop(0.25)
		end
		if walking then
			tracks.Walk:AdjustSpeed(math.max(0.35, speed / WALK_ANIMATION_SPEED))
		end

		-- Turn toward the walk, then the customer or the job.
		local toward = walking and gap or goalLook
		if not walking and customer and customer.Parent then
			toward = customer.Position - position
		end
		toward *= Vector3.new(1, 0, 1)
		if toward.Magnitude > 0.05 then
			local current = math.atan2(-look.X, -look.Z)
			local target = math.atan2(-toward.X, -toward.Z)
			local turn = (target - current + math.pi) % (2 * math.pi) - math.pi
			current += turn * (1 - math.exp(-dt * 8))
			look = Vector3.new(-math.sin(current), 0, -math.cos(current))
		end
		root.CFrame = CFrame.lookAlong(position, look)

		if working then
			-- Small busy movements of the hand.
			local t = os.clock()
			working.Hand.Position = working.Rest + Vector3.new(math.sin(t * 2.3) * 0.35, math.abs(math.sin(t * 4.6)) * 0.28, math.cos(t * 1.7) * 0.12)
		end
	end)
	model.Destroying:Connect(function()
		alive = false
		connection:Disconnect()
	end)

	local job = 0 -- raised to interrupt whatever they are doing
	local function release()
		working = nil
		if reach then
			TweenService:Create(reach, TweenInfo.new(0.3), { Weight = 0 }):Play()
		end
	end
	local function walkTo(spot, id)
		goal, goalLook = spot.Stand.Position, spot.Stand.LookVector
		local giveUp = os.clock() + 6
		repeat
			task.wait(0.05)
		until job ~= id or (goal - position).Magnitude < 0.1 or os.clock() > giveUp
		return job == id
	end
	local function pause(seconds, id)
		local untilTime = os.clock() + seconds
		while job == id and os.clock() < untilTime do
			task.wait(0.1)
		end
		return job == id
	end

	local function wander()
		job += 1
		local id = job
		customer = nil
		local last
		while alive and job == id do
			local name
			repeat
				name = pick({ "Till", "Scale", "Shelf", "Shelf", "Front" })
			until name ~= last
			last = name
			local spot = spots[name]
			if not walkTo(spot, id) or not pause(0.35, id) then
				return
			end
			if name ~= "Front" and reach then
				working = spot
				reach.Target = spot.Hand
				TweenService:Create(reach, TweenInfo.new(0.35, Enum.EasingStyle.Sine), { Weight = 0.9 }):Play()
			end
			if not pause(random:NextNumber(2.2, 4.5), id) then
				return
			end
			release()
			if not pause(random:NextNumber(0.4, 1.4), id) then
				return
			end
		end
	end

	-- Drops everything, serves the customer, then goes back to work.
	local function serve(person, animation, text, seconds)
		job += 1
		local id = job
		release()
		customer = person
		task.spawn(function()
			local arrived = walkTo(spots.Front, id)
			if arrived and pause(seconds, id) then
				-- Stay with the customer while they are still at the stand.
				while job == id and person and person.Parent and (person.Position - counter.Position).Magnitude < GREET_DISTANCE do
					task.wait(0.4)
				end
				if job == id and alive then
					wander()
				end
			end
		end)
		tracks[animation]:Play(0.2)
		say(head, text)
	end

	-- The register shows the last sale for a few seconds.
	local shown = 0
	local function showSale(amount)
		local display = booth:FindFirstChild("TillDisplay")
		local label = display and display:FindFirstChild("Label", true)
		if not label or not amount then
			return
		end
		shown += 1
		local current = shown
		label.Text = "+" .. Format.Credits(amount)
		task.delay(5, function()
			if shown == current then
				label.Text = "OPEN"
			end
		end)
	end

	local owner
	local function watchOwner()
		owner = Players:GetPlayerByUserId(lot:GetAttribute("OwnerUserId") or 0)
		if not owner then
			return
		end
		local carried = owner:GetAttribute("CarriedRefined") or ""
		local sale = owner:GetAttributeChangedSignal("CarriedRefined"):Connect(function()
			local now = owner:GetAttribute("CarriedRefined") or ""
			local character = owner.Character
			if #now < #carried and character then
				serve(character:FindFirstChild("HumanoidRootPart"), "Cheer", pick(shiny(carried) and GOLD_THANKS or THANKS), 2.6)
				task.defer(function()
					showSale(owner:GetAttribute("LastSale"))
				end)
			end
			carried = now
		end)
		model.Destroying:Connect(function()
			sale:Disconnect()
		end)
	end
	watchOwner()

	task.spawn(wander)
	local greeted = {}
	while alive do
		task.wait(0.4)
		for _, player in ipairs(Players:GetPlayers()) do
			local person = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local near = person and (person.Position - counter.Position).Magnitude < GREET_DISTANCE
			if near and os.clock() - (greeted[player] or -100) > GREET_AGAIN then
				serve(person, "Wave", pick(GREETINGS), 1.6)
			end
			if near then
				greeted[player] = os.clock()
			end
		end
	end
end

local function watchLot(lot)
	local booth = lot:WaitForChild("SellBooth", 40)
	if not booth then
		return
	end
	booth.ChildAdded:Connect(function(child)
		if child.Name == "Seller" then
			run(child)
		end
	end)
	local seller = booth:FindFirstChild("Seller")
	if seller then
		run(seller)
	end
end

local lotFolder = workspace:WaitForChild("StoneboundLots")
lotFolder.ChildAdded:Connect(watchLot)
for _, lot in ipairs(lotFolder:GetChildren()) do
	task.spawn(watchLot, lot)
end
