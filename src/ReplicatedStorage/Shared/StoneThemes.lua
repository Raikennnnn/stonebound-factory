-- How each stone changes the machine it is placed in.
--
-- Every stone has an element, two colors, a growth (the shape that grows on the
-- machine) and an aura (what floats around it). No two stones share both the
-- growth and the aura. Two different elements in one machine can combine into
-- an extra effect. MachineLooks.client.lua draws all of it.

local StoneThemes = {}

-- Id = { element, main color, accent color, growth, aura }
local STONES = {
	CobbleStone = { "Stone", "#8A8D94", "#B9BDC6", "Boulders", "Dust" },
	RiverPebble = { "Water", "#6F9DB5", "#CFE6EE", "Pearls", "Drops" },
	CoalChunk = { "Fire", "#2B2A2E", "#C8541E", "Boulders", "Smoke" },
	CopperNodule = { "Gear", "#B8683A", "#5F9C84", "Gears", "Dust" },
	SlateShard = { "Stone", "#56657A", "#8FA3BD", "Slabs", "Dust" },
	Ironstone = { "Stone", "#7A5444", "#B98A6A", "Horns", "Dust" },

	BlueQuartz = { "Crystal", "#4C98DC", "#B8E0FF", "Crystals", "Sparkle" },
	MossAgate = { "Nature", "#5F7F56", "#A8C47C", "Roots", "Leaves" },
	AmberGearstone = { "Gear", "#D08A24", "#FFD27A", "Gears", "Motes" },
	SilverGeode = { "Crystal", "#A9B4C4", "#F0F6FF", "Crystals", "Mist" },
	SteamOpal = { "Water", "#D9C9CC", "#A8E0E6", "Pearls", "Mist" },
	CobaltCrystal = { "Crystal", "#2846C8", "#8AA4FF", "Prisms", "Sparkle" },

	EmberGeode = { "Fire", "#5A2A20", "#FF7A26", "Lava", "Embers" },
	FrostCrystal = { "Ice", "#9CCBEA", "#F2FAFF", "Icicles", "Frost" },
	Stormglass = { "Storm", "#3A3F6A", "#8FA6FF", "Coils", "Sparks" },
	RunedGranite = { "Rune", "#6B645C", "#58CFE8", "Runes", "Dust" },
	ManaOre = { "Rune", "#6A3FA0", "#C98CFF", "Crystals", "Glyphs" },
	BrassheartQuartz = { "Gear", "#C49A4E", "#7FE6D8", "Gears", "Halo" },

	Sunstone = { "Fire", "#D8871E", "#FFD866", "Crown", "Embers" },
	Moonstone = { "Star", "#B9C2DE", "#F4F6FF", "Planets", "Mist" },
	DragonforgeOre = { "Fire", "#6E1C14", "#FF4A1E", "Horns", "Embers" },
	PhoenixGeode = { "Fire", "#B4481A", "#FFC23C", "Wings", "Embers" },
	Titanstone = { "Storm", "#7E8A9A", "#E2F0FF", "Slabs", "Sparks" },
	RoyalAetherite = { "Crystal", "#7440D0", "#E2BE5A", "Crown", "Sparkle" },

	LeviathanPearlstone = { "Water", "#3FA39C", "#E4FFFA", "Horns", "Drops" },
	WorldrootEmerald = { "Nature", "#2E8A50", "#A8F08A", "Roots", "Motes" },
	OracleOpal = { "Rune", "#A98CCB", "#F0DCFF", "Runes", "Halo" },
	AstralAdamant = { "Star", "#3A3E80", "#A9C4FF", "Shards", "Sparkle" },
	ChimeraCore = { "Nature", "#8A3444", "#FFCB5A", "Horns", "Orbit" },
	CelestialLodestone = { "Star", "#34437E", "#FFE9A8", "Planets", "Orbit" },

	WhisperingVoidstone = { "Void", "#241638", "#8C5AE0", "Shards", "Smoke" },
	HiddenGearheart = { "Gear", "#4A3A36", "#E0485A", "Gears", "Smoke" },
	PhantomPrism = { "Void", "#8E84B8", "#EDE6FF", "Prisms", "Mist" },
	EclipseFragment = { "Void", "#17141E", "#F0A83C", "Planets", "Halo" },
	ForbiddenLodestone = { "Void", "#4A1220", "#E02C50", "Horns", "Smoke" },
	SilentSingularity = { "Void", "#08080C", "#C4E4FF", "Shards", "Halo" },

	SeraphicSunCore = { "Holy", "#F0C85A", "#FFF6D2", "Wings", "Halo" },
	DivineGearstone = { "Gear", "#E9DDBE", "#F0B83C", "Gears", "Sparkle" },
	HeavenforgedCrystal = { "Holy", "#EFE2B4", "#FFFFFF", "Crystals", "Halo" },
	CreatorKeystone = { "Holy", "#D8C8A0", "#FFB02E", "Slabs", "Glyphs" },
	OmniscientOpal = { "Holy", "#DAD2F0", "#58C8F4", "Wings", "Glyphs" },
	ThroneheartAetherite = { "Crystal", "#D04A84", "#FFD0E4", "Crown", "Motes" },

	ChronomancerQuartz = { "Gear", "#5AB8D0", "#F0D088", "Clock", "Motes" },
	SpellboundCogstone = { "Rune", "#4A3A84", "#7AE0D0", "Gears", "Glyphs" },
	MysticAetherite = { "Crystal", "#34B89C", "#A8FFE8", "Prisms", "Orbit" },
	AlchemistStarstone = { "Star", "#7CB84A", "#F0E08A", "Planets", "Drops" },
	EnchantedBrassCore = { "Rune", "#B07C2E", "#6AE8D0", "Clock", "Glyphs" },
	SorcererSteamglass = { "Rune", "#6A48C0", "#DCC4FF", "Runes", "Mist" },

	SovereignCogstone = { "Gear", "#A06E28", "#FFD66A", "Crown", "Dust" },
	BrassTimecore = { "Gear", "#B8863A", "#FFF0C0", "Clock", "Sparkle" },
	PendulumPrism = { "Crystal", "#D89A3C", "#FFE4AC", "Pendulum", "Sparkle" },
	SteamheartOre = { "Water", "#7A5A46", "#FFB070", "Pendulum", "Mist" },
	AutomatonSoulstone = { "Storm", "#808894", "#5AE0F0", "Coils", "Orbit" },
	GrandmasterGeargem = { "Gear", "#C03A50", "#F0C46A", "Gears", "Orbit" },

	EmberRuneCore = { "Fire", "#4A1C14", "#FF9A3C", "Runes", "Embers" },
	FrostRuneCrystal = { "Ice", "#A6D4EE", "#4A8CF0", "Icicles", "Glyphs" },
	StormScribedStone = { "Storm", "#3A4060", "#FFE668", "Runes", "Sparks" },
	BloodironGlyphstone = { "Rune", "#6A1820", "#F04450", "Runes", "Smoke" },
	ElderRuneheart = { "Nature", "#3E5E40", "#8CF098", "Roots", "Glyphs" },
	RuneforgeNexus = { "Fire", "#5A3A2C", "#FFB45A", "Lava", "Halo" },

	AetherCrownstone = { "Holy", "#A8DCEC", "#FFE08A", "Crown", "Halo" },
	InfiniteSkycore = { "Star", "#4A9ADC", "#FFFFFF", "Wings", "Mist" },
	CelestialEngineHeart = { "Star", "#C8D2EC", "#6AE4F4", "Coils", "Halo" },
	StarfurnaceCrystal = { "Star", "#E0A83C", "#FF8A3C", "Lava", "Orbit" },
	EternityGearstone = { "Gear", "#CCDCEC", "#6AE4F4", "Clock", "Orbit" },
	StoneboundPrime = { "Holy", "#E8F0FA", "#6AE4F4", "Wings", "Sparkle" },
}

-- Two elements in one machine. The first match in this order wins.
StoneThemes.Combos = {
	{ "Void", "Holy", Name = "Eclipse", Effect = "Eclipse" },
	{ "Void", "Storm", Name = "Event Horizon", Effect = "Eclipse" },
	{ "Fire", "Ice", Name = "Steamstorm", Effect = "Steam" },
	{ "Storm", "Water", Name = "Thunderhead", Effect = "Cloud" },
	{ "Storm", "Crystal", Name = "Arc Lattice", Effect = "Arcs" },
	{ "Storm", "Gear", Name = "Dynamo", Effect = "Arcs" },
	{ "Star", "Fire", Name = "Supernova", Effect = "Comets" },
	{ "Star", "Void", Name = "Dark Constellation", Effect = "Comets" },
	{ "Holy", "Star", Name = "Heavenfall", Effect = "Comets" },
	{ "Gear", "Rune", Name = "Arcane Clockwork", Effect = "Dial" },
	{ "Holy", "Gear", Name = "Divine Engine", Effect = "Dial" },
	{ "Fire", "Gear", Name = "Overdrive", Effect = "Steam" },
	{ "Fire", "Nature", Name = "Wildfire", Effect = "Leaves" },
	{ "Nature", "Water", Name = "Overgrowth", Effect = "Leaves" },
	{ "Nature", "Crystal", Name = "Crystal Garden", Effect = "Leaves" },
	{ "Ice", "Water", Name = "Deep Freeze", Effect = "Snow" },
	{ "Ice", "Crystal", Name = "Glacier Heart", Effect = "Snow" },
	{ "Rune", "Crystal", Name = "Spell Matrix", Effect = "Dial" },
	{ "Rune", "Void", Name = "Forbidden Rite", Effect = "Eclipse" },
}

local themes = {}
for id, data in pairs(STONES) do
	themes[id] = { Element = data[1], Color = Color3.fromHex(data[2]), Accent = Color3.fromHex(data[3]), Growth = data[4], Aura = data[5] }
end

function StoneThemes.Get(id)
	return themes[id] or themes.CobbleStone
end

-- elements: a list of element names in one machine. Returns a combo or nil.
-- Three stones of one element resonate instead.
function StoneThemes.FindCombo(elements)
	local has, count = {}, {}
	for _, element in ipairs(elements) do
		has[element] = true
		count[element] = (count[element] or 0) + 1
		if count[element] == 3 then
			return { element, element, Name = "Pure " .. element, Effect = "Resonance" }
		end
	end
	for _, combo in ipairs(StoneThemes.Combos) do
		if has[combo[1]] and has[combo[2]] then
			return combo
		end
	end
	return nil
end

return StoneThemes
