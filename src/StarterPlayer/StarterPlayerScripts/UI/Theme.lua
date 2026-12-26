-- Centralized theme/configuration for the Stonebound Factory GUI.
-- Visual language: bright, colorful, neon Roblox RNG/factory game.
-- Panels are deliberately translucent so the 3D lot stays visible behind
-- the HUD -- the physical lever and Pebble Platform are the focus.

local Theme = {}

Theme.Colors = {
	Panel = Color3.fromRGB(26, 32, 58),
	PanelAlt = Color3.fromRGB(38, 47, 82),
	PanelRaised = Color3.fromRGB(52, 63, 105),
	Stroke = Color3.fromRGB(96, 178, 255),
	StrokeLight = Color3.fromRGB(150, 215, 255),

	Accent = Color3.fromRGB(40, 220, 255),
	AccentAlt = Color3.fromRGB(255, 205, 60),
	Magenta = Color3.fromRGB(255, 90, 220),
	Success = Color3.fromRGB(85, 240, 145),
	Danger = Color3.fromRGB(255, 95, 110),
	Warning = Color3.fromRGB(255, 180, 60),

	Text = Color3.fromRGB(255, 255, 255),
	SubText = Color3.fromRGB(185, 205, 235),
	MutedText = Color3.fromRGB(130, 150, 180),
	Disabled = Color3.fromRGB(70, 80, 105),
	Overlay = Color3.fromRGB(8, 10, 24),
}

Theme.PanelTransparency = 0.18
Theme.PanelTransparencyStrong = 0.08

Theme.RarityColors = {
	Common = Color3.fromRGB(200, 210, 220),
	Uncommon = Color3.fromRGB(95, 235, 130),
	Rare = Color3.fromRGB(85, 175, 255),
	Epic = Color3.fromRGB(205, 110, 255),
	Legendary = Color3.fromRGB(255, 185, 55),
	Mythical = Color3.fromRGB(255, 80, 165),
	Secret = Color3.fromRGB(176, 104, 240),
	Godly = Color3.fromRGB(255, 242, 125),
	Arcane = Color3.fromRGB(80, 255, 220),
	Clockwork = Color3.fromRGB(210, 130, 45),
	Runeforged = Color3.fromRGB(255, 70, 45),
	Aetherbound = Color3.fromRGB(145, 225, 255),
}

Theme.RarityGlow = {
	Rare = true,
	Epic = true,
	Legendary = true,
	Secret = true,
}

Theme.Fonts = {
	-- Gotham is the shared Stonebound type family: bold hierarchy,
	-- regular body copy, and Code only for technical readouts.
	Heading = Enum.Font.GothamBold,
	SubHeading = Enum.Font.GothamBold,
	Body = Enum.Font.Gotham,
	Mono = Enum.Font.Code,
}

Theme.TextSizes = {
	Display = 16,
	Title = 13,
	Section = 11,
	Body = 10,
	Button = 10,
	Small = 8,
	Micro = 7,
	Hud = 10,
}

Theme.Corner = UDim.new(0, 14)
Theme.CornerSmall = UDim.new(0, 10)
Theme.CornerPill = UDim.new(1, 0)
Theme.Padding = 14
Theme.Gap = 8

Theme.Tween = {
	Fast = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Normal = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Slow = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Pop = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
}

Theme.MobileBreakpoint = 720

function Theme.RarityColor(name)
	return Theme.RarityColors[name] or Theme.RarityColors.Common
end

function Theme.HasGlow(name)
	return Theme.RarityGlow[name] == true
end

return Theme
