-- The money counter counts to a new balance instead of jumping to it. Money
-- from a sale waits until its coins have reached the counter.
--
-- Only for show: the balance itself is StateStore.Snapshot.Credits.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Assets = require(script.Parent:WaitForChild("Assets"))
local Format = require(script.Parent:WaitForChild("Format"))

local MoneyCounter = {}

local FLIGHT_SECONDS = 0.55
local COIN_SIZE = 58 -- the picture has a wide empty edge
local SPEED = 9 -- how fast the number catches up
local WAIT_MAX = 5 -- coins that never arrive are counted after this long
local LIGHT = Color3.fromRGB(226, 255, 214)

local label, art, layer, bounce, color
local balance -- what the server says
local shown = 0 -- what the counter says
local waiting = 0 -- sold, but the coins are still on their way
local waitingUntil = 0
local counting, flash

local function still()
	return GuiService.ReducedMotionEnabled
end

local function write(value)
	shown = value
	local text = Format.Credits(value)
	if label.Text ~= text then
		label.Text = text
	end
end

-- Never more than the balance, and never down because of coins on their way.
local function goal()
	if waiting > 0 and os.clock() > waitingUntil then
		waiting = 0
	end
	return math.min(balance, math.max(shown, balance - waiting))
end

local function step(dt)
	local target = goal()
	local left = target - shown
	if math.abs(left) <= math.max(1, target * 0.0005) then
		write(target)
		if waiting <= 0 then
			counting:Disconnect()
			counting = nil
		end
		return
	end
	write(shown + left * (1 - math.exp(-SPEED * dt)))
end

local function count()
	if not balance then
		return
	elseif still() then
		waiting = 0
		write(balance)
	elseif not counting then
		counting = RunService.RenderStepped:Connect(step)
	end
end

local function pop(strength)
	if flash then
		flash:Cancel()
	end
	label.TextColor3 = LIGHT
	flash = TweenService:Create(label, TweenInfo.new(0.35), { TextColor3 = color })
	flash:Play()
	if not still() then
		bounce.Scale = 1 + strength
		TweenService:Create(bounce, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end

-- valueLabel: the number. gui: the ScreenGui the coins fly in.
function MoneyCounter.Init(valueLabel, gui)
	label, art = valueLabel, valueLabel.Parent
	color = label.TextColor3
	-- Held by its middle, so it grows evenly.
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position += UDim2.fromScale(label.Size.X.Scale / 2, label.Size.Y.Scale / 2)
	bounce = Instance.new("UIScale")
	bounce.Parent = label
	layer = Instance.new("Frame")
	layer.Name = "CoinLayer"
	layer.Size = UDim2.fromScale(1, 1)
	layer.BackgroundTransparency = 1
	layer.ZIndex = 5
	layer.Parent = gui
end

function MoneyCounter.Set(credits)
	if not label then
		return
	end
	local before = balance
	balance = credits
	if not before then
		write(credits) -- the first balance is not a gain
		return
	end
	if credits > before and waiting <= 0 then
		pop(0.08)
	end
	if credits ~= before then
		count()
	end
end

-- A sale: `amount` stays off the counter until its coins arrive.
function MoneyCounter.Expect(amount)
	if label and not still() then
		waiting += amount
		waitingUntil = os.clock() + WAIT_MAX
		count()
	end
end

local function arrive(amount)
	waiting = math.max(0, waiting - amount)
	if waiting < 1 then
		waiting = 0
	end
	pop(0.08)
	count()
end

-- One coin from a place in the world to the counter, worth `amount`.
function MoneyCounter.Coin(position, amount)
	if not label or still() then
		return
	end
	local camera = workspace.CurrentCamera
	local point, visible = camera:WorldToViewportPoint(position)
	local holder = art:FindFirstAncestor("CurrencyBar")
	while holder and holder:IsA("GuiObject") do
		visible = visible and holder.Visible
		holder = holder.Parent
	end
	if not visible then
		arrive(amount)
		return
	end
	local start = Vector2.new(point.X, point.Y)
	local coin = Instance.new("ImageLabel")
	coin.Name = "Coin"
	coin.AnchorPoint = Vector2.new(0.5, 0.5)
	coin.Size = UDim2.fromOffset(COIN_SIZE, COIN_SIZE)
	coin.BackgroundTransparency = 1
	coin.Image = Assets.Image("Coin")
	coin.ScaleType = Enum.ScaleType.Fit
	coin.Position = UDim2.fromOffset(start.X, start.Y)
	coin.Parent = layer
	local bend = Vector2.new(math.random(-90, 90), math.random(-150, -60))
	local spent = 0
	local flying
	flying = RunService.RenderStepped:Connect(function(dt)
		spent += dt
		local alpha = math.min(1, spent / FLIGHT_SECONDS)
		local eased = alpha * alpha * (3 - 2 * alpha)
		-- The counter can move while the coin flies: the window was resized.
		local finish = art.AbsolutePosition - layer.AbsolutePosition + art.AbsoluteSize * Vector2.new(0.33, 0.5)
		local at = start:Lerp(finish, eased) + bend * (4 * eased * (1 - eased))
		coin.Position = UDim2.fromOffset(at.X, at.Y)
		local size = COIN_SIZE * (1 - 0.35 * eased)
		coin.Size = UDim2.fromOffset(size, size)
		if alpha >= 1 then
			flying:Disconnect()
			coin:Destroy()
			arrive(amount)
		end
	end)
end

return MoneyCounter
