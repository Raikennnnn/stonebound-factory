-- Central map of uploaded Roblox image assets.
-- IDs come from the Asset Manager. Entries left as "" fall back to a
-- colored placeholder with a text glyph.

local Assets = {}

Assets.Icons = {
	Menu = "122826001132949",
	Inventory = "89862022803607",
	Quests = "105061883385250",
	Settings = "137171913199483",

	Roll = "",            -- not uploaded yet
	Factory = "72152532448241",
	Index = "127638671477617",

	-- Full-width pill artwork (coin + bar + plus), not a round icon.
	MoneyCounter = "72172025548888",
	LuckIndicator = "113574224340311",
	Coin = "132382641763704",

	PillCredits = "",
	PillOre = "",
	PillShards = "",
	PillLevel = "",

	Logo = "101187017904865",
}

-- These artworks already contain their own text label and/or badge, so
-- the UI must NOT draw a second label or badge over them.
Assets.BakedLabel = {
	Menu = true,
	Inventory = true,
	Quests = true,
	Settings = true,
	Factory = true,
	Index = true,
}

Assets.BakedBadge = {
	Quests = true,
}

Assets.Fallback = {
	Menu = "MENU",
	Inventory = "BAG",
	Quests = "!",
	Settings = "SET",
	Roll = "ROLL",
	Factory = "FAC",
	Index = "IDX",
	PillCredits = "$",
	PillOre = "O",
	PillShards = "S",
	PillLevel = "Lv",
	Logo = "",
}

function Assets.Image(key)
	local id = Assets.Icons[key]
	if id and id ~= "" then
		if string.match(id, "^%d+$") then
			return "rbxassetid://" .. id
		end
		return id
	end
	return nil
end

function Assets.Glyph(key)
	return Assets.Fallback[key] or "?"
end

function Assets.HasBakedLabel(key)
	return Assets.BakedLabel[key] == true
end

function Assets.HasBakedBadge(key)
	return Assets.BakedBadge[key] == true
end
-- Inventory panel artwork. Tab images carry their own labels and have
-- separate active (yellow) and normal (blue) states.
Assets.Inventory = {
	Panel = "112424510819687",      -- includes the "INVENTORY" title
	ItemBox = "121433658356243",
	Close = "116946828462521",
	Tabs = {
		Stones  = { Active = "135814446331864", Normal = "76289602347018" },
		Pets    = { Active = "114123756939283", Normal = "120469881199563" },
		Potions = { Active = "104459740947419", Normal = "119040253320930" },
	},
}

function Assets.Inv(key)
	local id = Assets.Inventory[key]
	if type(id) == "string" and id ~= "" then
		return "rbxassetid://" .. id
	end
	return nil
end

function Assets.Tab(tabId, active)
	local entry = Assets.Inventory.Tabs[tabId]
	if not entry then
		return nil
	end
	local id = active and entry.Active or entry.Normal
	if id and id ~= "" then
		return "rbxassetid://" .. id
	end
	return nil
end

-- Machine inspection panels. The title, section names and X are baked in.
Assets.Machines = {
	Extractor = "136710353003247",
}

-- Buttons for the luck board. Their bottom box is empty for the live price.
Assets.Board = {
	Luck = "112031978181813",
	Platform = "109163459518457",
}

function Assets.BoardImage(key)
	return "rbxassetid://" .. Assets.Board[key]
end

function Assets.MachineImage(machine)
	local id = Assets.Machines[machine]
	return id and "rbxassetid://" .. id or nil
end

-- Stone Index artwork. Functional text, rarity states, progress fill, and
-- undiscovered fallbacks remain code-driven so the screen still works if an
-- individual image is removed or temporarily unavailable.
Assets.Index = {
	WindowFrame = "112885522800064",
	TitlePlaque = "100563936953478",
	StoneCard = "123693667482373",
	SearchField = "140424648769367",
	RarityButton = "126152456815339",
	ProgressTrack = "117124084110066",
	GridPanel = "109891347028815",
	FoundToggle = "106902220840641",
	DetailsPanel = "74986354969924",
	CloseButton = "93481874323792",
}

function Assets.IndexImage(key)
	local id = Assets.Index[key]
	if type(id) == "string" and id ~= "" then
		return "rbxassetid://" .. id
	end
	return nil
end

return Assets
