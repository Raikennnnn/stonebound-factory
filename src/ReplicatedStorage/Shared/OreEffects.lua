-- What surrounds an ore: small pieces of its element (gears, flames, leaves,
-- snowflakes and so on) moving around it, and fine particles in its colors.
-- Used at the end of a cutscene and over the roll platforms. Client only.
--
-- The pieces are Blender models in the place: ReplicatedStorage.StageSets.Bits.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local OreEffects = {}

local PARTICLES = "rbxasset://textures/particles/"
local SPARKLE = PARTICLES .. "sparkles_main.dds"
local GLOW = PARTICLES .. "forcefield_glow_main.dds"
local SMOKE = PARTICLES .. "smoke_main.dds"
local FIRE = PARTICLES .. "fire_main.dds"

local function keys(...)
	local points = {}
	for _, point in ipairs({ ... }) do
		table.insert(points, NumberSequenceKeypoint.new(point[1], point[2]))
	end
	return NumberSequence.new(points)
end
local FADE = keys({ 0, 1 }, { 0.2, 0.25 }, { 0.7, 0.45 }, { 1, 1 })

-- Path: how the pieces travel. Orbit: around the ore. Rise, Fall: a spiral up
-- or down. Sink: a spiral into the ore. Jump: from place to place.
-- Flame: the pieces (of another element, Piece) are burning coals.
local ELEMENTS = {
	Stone = { Path = "Orbit", Speed = 0.7, Tumble = 0.9, Particle = { Texture = SMOKE, Size = 0.5, Rate = 4, Rise = 0.5, Light = 0 } },
	Water = { Path = "Orbit", Speed = 1.3, Bob = 0.7, Particle = { Texture = GLOW, Size = 0.35, Rate = 8, Rise = -1.4, Light = 0.4 } },
	Fire = { Path = "Rise", Speed = 1.5, Tumble = 2, Piece = "Stone", Flame = true, Particle = { Texture = SPARKLE, Size = 0.5, Rate = 14, Rise = 3, Light = 1 } },
	Gear = { Path = "Orbit", Speed = 0.8, Roll = 2.6, Particle = { Texture = SPARKLE, Size = 0.4, Rate = 6, Rise = 0.4, Light = 0.7 } },
	Crystal = { Path = "Orbit", Speed = 0.9, Spin = 1.6, Bob = 0.3, Particle = { Texture = SPARKLE, Size = 0.7, Rate = 9, Rise = 0.1, Light = 0.9 } },
	Nature = { Path = "Fall", Speed = 1, Tumble = 1.4, Particle = { Texture = GLOW, Size = 0.4, Rate = 7, Rise = 0.5, Light = 0.6 } },
	Ice = { Path = "Fall", Speed = 0.7, Spin = 1.2, Particle = { Texture = GLOW, Size = 0.3, Rate = 14, Rise = -1, Light = 0.5 } },
	Storm = { Path = "Jump", Speed = 1, Particle = { Texture = SPARKLE, Size = 0.6, Rate = 14, Rise = 0, Light = 1 } },
	Rune = { Path = "Orbit", Speed = 0.8, Bob = 0.25, Particle = { Texture = GLOW, Size = 0.45, Rate = 6, Rise = 1, Light = 0.8 } },
	Star = { Path = "Orbit", Speed = 1.1, Tilt = 0.55, Spin = 2, Particle = { Texture = SPARKLE, Size = 0.8, Rate = 9, Rise = 0, Light = 1 } },
	Void = { Path = "Sink", Speed = 1.5, Spin = 2, Particle = { Texture = SMOKE, Size = 1, Rate = 6, Rise = 0.6, Light = 0.2 } },
	Holy = { Path = "Rise", Speed = 0.7, Spin = 0.8, Particle = { Texture = SPARKLE, Size = 0.7, Rate = 9, Rise = 1, Light = 1 } },
}

function OreEffects.Emitter(parent, texture, color, props)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture
	emitter.Color = typeof(color) == "ColorSequence" and color or ColorSequence.new(color)
	for key, value in pairs(props) do
		emitter[key] = value
	end
	emitter.Parent = parent
	return emitter
end

-- A soft light around a point. It flickers a little, like a real lamp.
function OreEffects.Glow(parent, color, size, strength, behind)
	return OreEffects.Emitter(parent, GLOW, color, {
		Rate = 5, Speed = NumberRange.new(0), Lifetime = NumberRange.new(0.9, 1.3), LockedToPart = true, LightEmission = 1,
		Size = NumberSequence.new(size * 0.94, size), ZOffset = behind and -behind or 0,
		Transparency = keys({ 0, 1 }, { 0.3, 1 - (strength or 0.35) }, { 0.7, 1 - (strength or 0.35) }, { 1, 1 }),
	})
end

-- options: Radius, Count (pieces), Scale, Rate (multiplies the particles)
function OreEffects.Attach(parent, theme, options)
	local style = ELEMENTS[theme.Element] or ELEMENTS.Stone
	local effect = { Parts = {}, Pieces = {}, Style = style, Radius = options.Radius, Scale = options.Scale or 1 }

	local holder = Instance.new("Part")
	holder.Name = "OreEffects"
	holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery, holder.CastShadow = true, false, false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.new(1.7, 1.5, 1.7) * options.Radius
	holder.Parent = parent
	effect.Holder = holder

	local look = style.Particle
	if (options.Rate or 1) > 0 then
		OreEffects.Emitter(holder, look.Texture, ColorSequence.new(theme.Accent, theme.Color), {
			Shape = Enum.ParticleEmitterShape.Sphere, Rate = look.Rate * (options.Rate or 1), Lifetime = NumberRange.new(1.2, 2.4),
			Speed = NumberRange.new(0.1, 0.6), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, look.Rise, 0),
			LightEmission = look.Light, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-50, 50),
			Size = keys({ 0, 0 }, { 0.4, look.Size * effect.Scale }, { 1, 0 }), Transparency = look.Texture == SMOKE and FADE or keys({ 0, 0.2 }, { 1, 0.6 }),
		})
	end

	local sets = ReplicatedStorage:FindFirstChild("StageSets")
	local bits = sets and sets:FindFirstChild("Bits")
	for index = 1, bits and options.Count or 0 do
		local piece = { Phase = index / options.Count, Parts = {} }
		for _, template in ipairs(bits:GetChildren()) do
			if template:GetAttribute("Group") == (style.Piece or theme.Element) then
				local part = template:Clone()
				part.Color = template:GetAttribute("Look") == "Accent" and theme.Accent or theme.Color:Lerp(Color3.new(1, 1, 1), 0.12)
				part.Size = template.Size * effect.Scale
				if style.Flame then
					part.Color = Color3.fromRGB(104, 56, 38)
					OreEffects.Emitter(part, FIRE, ColorSequence.new(Color3.fromRGB(255, 200, 100), Color3.fromRGB(255, 80, 24)), {
						Rate = 16 * math.min(1, options.Rate or 1), Speed = NumberRange.new(0.3, 1), Acceleration = Vector3.new(0, 3, 0), Lifetime = NumberRange.new(0.4, 0.7),
						LightEmission = 1, SpreadAngle = Vector2.new(30, 30), Rotation = NumberRange.new(0, 360), Size = NumberSequence.new(1.1 * effect.Scale, 0), Transparency = NumberSequence.new(0.25, 1),
					})
				end
				part.Parent = holder
				table.insert(piece.Parts, { Part = part, Rest = template.CFrame, Size = template.Size })
				table.insert(effect.Parts, part)
			end
		end
		table.insert(effect.Pieces, piece)
	end

	-- center: where the ore floats. grow: 0 to 1 while the pieces come out.
	function effect.Update(center, clock, grow)
		holder.Position = center
		local frames = table.create(#effect.Parts)
		for index, piece in ipairs(effect.Pieces) do
			local radius, height, size = effect.Radius * grow, 0, grow
			local turn = clock * style.Speed + piece.Phase * math.pi * 2
			local path = style.Path
			if path == "Orbit" then
				height = math.sin(turn * 2 + index) * (style.Bob or 0.15) + math.sin(turn) * (style.Tilt or 0.12) * effect.Radius
			elseif path == "Jump" then
				-- A new place several times a second, with a flash of size.
				local beat = clock * 3.2 + piece.Phase
				local jump = math.floor(beat)
				turn = (jump * 2.4 + index * 2.1) % (math.pi * 2)
				height = math.sin(jump * 1.7 + index * 3) * effect.Radius * 0.6
				size *= 1 - (beat % 1) ^ 2
			else
				local life = (clock * 0.24 * style.Speed + piece.Phase) % 1
				size *= math.min(1, life * 5, (1 - life) * 3.5)
				if path == "Sink" then
					radius *= 1.7 - 1.5 * life
					height = (0.5 - life) * effect.Radius * (index % 2 == 0 and 0.9 or -0.9)
				else
					height = (path == "Rise" and life - 0.4 or 0.6 - life) * effect.Radius * 2
					radius *= path == "Rise" and 1.05 - life * 0.35 or 0.75 + life * 0.35
				end
			end
			local frame = CFrame.new(center) * CFrame.Angles(0, turn, 0) * CFrame.new(0, height, radius)
				* CFrame.Angles((style.Tumble or 0) * (clock + index), (style.Spin or 0) * clock, (style.Roll or 0) * clock)
			local shown = math.max(0.02, size)
			for _, item in ipairs(piece.Parts) do
				if piece.Shown ~= shown then
					item.Part.Size = item.Size * effect.Scale * shown
				end
				table.insert(frames, frame * CFrame.new(item.Rest.Position * effect.Scale * shown) * item.Rest.Rotation)
			end
			piece.Shown = shown
		end
		workspace:BulkMoveTo(effect.Parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	function effect.Destroy()
		holder:Destroy()
	end
	return effect
end

return OreEffects
