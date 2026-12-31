-- The settings as plain data. The options window and LimoUI list them from here.
--   group        the box it is in: the key of one of ns.settingGroups
--   choices      the values to pick from; without it, the setting is on or off
--   names        what the choices are called, if they need a name
--   apply        runs after a change
--   needsReload  the change only shows after a reload
--   button       the text of a button, instead of a value; onClick runs with a click
--   isHidden     whether to leave the setting out
local _, ns = ...

local RING_RANGES = { 25, 50, 75, 100, 125, 150, 175, 200 }

local function Hidden()
	return true
end

-- In the order of the LimoUI page. Our own window has two columns of boxes.
ns.settingGroups = {
	{ key = "button", title = "FarmScout button", column = 1 },
	{ key = "sessions", title = "Sessions", column = 1 },
	{ key = "hud", title = "Map HUD", column = 2 },
	{ key = "rings", title = "Map HUD: distance rings", column = 2 },
	{ key = "warbank", title = "Warband bank", column = 1 },
	{ key = "windows", title = "Windows and world map", column = 1 },
}

ns.settings = {
	{
		key = "minimapButton",
		group = "button",
		default = true,
		label = "Show a minimap button",
		explanation = "Click it to open FarmScout, and drag it to move it.",
		apply = function()
			ns.UpdateMinimapButton()
		end,
	},
	{
		key = "rightClick",
		group = "button",
		default = "hud",
		choices = { "hud", "options" },
		names = { hud = "Map HUD", options = "Options" },
		label = "Right-click opens",
		explanation = "What a right-click on the minimap button, or on FarmScout in a data broker display, opens and closes.",
	},
	{
		key = "countMoney",
		group = "sessions",
		default = true,
		label = "Count looted gold",
		explanation = "Adds the money you loot to the value of a session.",
	},
	{
		key = "historySize",
		group = "sessions",
		default = 200,
		choices = { 50, 100, 200, 500 },
		label = "Sessions to keep",
		explanation = "The oldest finished sessions are removed beyond this number.",
	},
	{
		key = "pauseInInstance",
		group = "sessions",
		default = true,
		label = "Pause in instances",
		explanation = "Your session waits while you are in an instance, such as a dungeon or a delve, and goes on when you leave. The game can hide loot from addons there. Turn this off if you farm in instances.",
		apply = function()
			ns.UpdateInstancePause()
		end,
	},
	{
		key = "hudMapSize",
		group = "hud",
		default = 45,
		choices = { 35, 45, 55, 65, 75 },
		label = "Map size",
		explanation = "How much of the screen's height the map takes, in percent.",
	},
	{
		key = "hudMapOpacity",
		group = "hud",
		default = 35,
		choices = { 0, 20, 35, 50, 75, 100 },
		label = "Terrain opacity",
		explanation = "How clearly the land on the map shows, in percent. At 0 you only see the icons and lines. Herbs and ore always stay bright.",
	},
	{
		key = "hudIconSize",
		group = "hud",
		default = 100,
		choices = { 50, 75, 100, 125, 150, 200 },
		label = "Icon size",
		explanation = "The size of herbs, ore and your arrow, in percent of their size on your minimap.",
	},
	{
		key = "hudRotate",
		group = "hud",
		default = true,
		label = "Turn the map with you",
		explanation = "What is ahead of you is at the top. Otherwise north is.",
	},
	{
		key = "hudTrail",
		group = "hud",
		default = true,
		label = "Show your trail",
		explanation = "A line shows where you have been while the HUD was open.",
	},
	{
		key = "hudEnemies",
		group = "hud",
		default = true,
		label = "Show enemy areas",
		explanation = "Where you got into two fights or more, from yellow to red as on the Route tab.",
	},
	{
		key = "hudNodeRing",
		group = "rings",
		default = true,
		label = "Herb and ore ring",
		explanation = "A colored ring at the distance where herbs and ore show up.",
	},
	{
		key = "hudNodeRange",
		group = "rings",
		default = 165,
		choices = { 90, 115, 155, 160, 165, 170, 175, 180, 185, 190, 195, 200 },
		label = "Herb and ore ring: yards",
		explanation = "Estimates: 155 to 170 yards in newer zones, 115 on the Dragon Isles and 90 in older ones. Set it to where herbs and ore show up for you.",
	},
	{
		key = "hudRing1",
		group = "rings",
		default = true,
		label = "First ring",
		explanation = "A thin white ring around you.",
	},
	{
		key = "hudRing1Range",
		group = "rings",
		default = 50,
		choices = RING_RANGES,
		label = "First ring: yards",
		explanation = "How far the ring is from you. The map shows a little over 200 yards.",
	},
	{
		key = "hudRing2",
		group = "rings",
		default = true,
		label = "Second ring",
		explanation = "A thin white ring around you.",
	},
	{
		key = "hudRing2Range",
		group = "rings",
		default = 100,
		choices = RING_RANGES,
		label = "Second ring: yards",
		explanation = "How far the ring is from you. The map shows a little over 200 yards.",
	},
	{
		key = "warbankStore",
		group = "warbank",
		default = false,
		label = "Store gathered items",
		explanation = "Puts what you gathered into the warband bank when you open a bank. It stops when you close the bank.",
	},
	{
		key = "warbankKind",
		group = "warbank",
		default = "both",
		choices = { "both", "herb", "ore", "all", "reagents" },
		names = { both = "Herbs and ore", herb = "Herbs", ore = "Ore", all = "Materials", reagents = "All reagents" },
		label = "What to store",
		explanation = "Materials are herbs and ore, and also cloth, leather, meat, fish and elements. All reagents is everything that the game calls a crafting reagent, such as motes, also crafted ones.",
	},
	{
		key = "warbankSource",
		group = "warbank",
		default = "looted",
		choices = { "looted", "bags" },
		names = { looted = "Only looted", bags = "All in bags" },
		label = "How much of it",
		explanation = "Only looted: what this character looted since it was last stored, also without a session. What you bought or took out of the bank stays in your bags. All in bags: everything of that kind.",
	},
	{
		key = "warbankKeep",
		group = "warbank",
		default = 0,
		choices = { 0, 20, 50, 100, 200 },
		label = "Keep in your bags",
		explanation = "So many of each item always stay in your bags. Each quality counts as its own item.",
	},
	{
		key = "warbankList",
		group = "warbank",
		button = "Open lists",
		onClick = function()
			if FarmScoutOptions and FarmScoutOptions:IsShown() then
				ns.ToggleOptions() -- It would be in front
			end
			ns.Open("warbank")
		end,
		label = "Take items out",
		explanation = "Each profession has a list of items for its crafters. When a character with this profession at the current expansion's highest level opens a bank, FarmScout takes out what is missing in the bags. An empty list takes nothing out.",
	},
	{
		key = "warbankChat",
		group = "warbank",
		default = true,
		label = "Say it in chat",
		explanation = "A chat line lists what was stored or taken out.",
	},
	{
		key = "worldMap",
		group = "windows",
		default = true,
		label = "Route on the world map",
		explanation = "Shows your route on the game's own map. A button beside the map has a menu for what you see.",
	},
	{
		key = "knownPlaces",
		group = "windows",
		default = true,
		label = "Use places from GatherMate2",
		explanation = "The route also counts the herb and ore locations of the addon GatherMate2_Data. The longer you farm in an area, the more your own finds count there.",
		isHidden = function()
			return not ns.HasKnownPlaces()
		end,
	},
	{
		key = "matchEllesmereUI",
		group = "windows",
		default = true,
		needsReload = true, -- EllesmereUI can't take its look off again
		label = "Match EllesmereUI",
		explanation = "Turn this off to give FarmScout the game's standard look. Needs a reload.",
		isHidden = function()
			return not (EllesmereUI and EllesmereUI.RegisterSkin)
		end,
	},
	-- These have their controls where the route is shown.
	{
		key = "routeKind",
		default = "both",
		choices = { "both", "herb", "ore" },
		names = { both = "Herbs and ore", herb = "Herbs", ore = "Ore" },
		isHidden = Hidden,
	},
	{ key = "worldMapRoute", default = true, isHidden = Hidden },
	{ key = "routeEnemies", default = true, isHidden = Hidden },
	{ key = "worldMapSpots", default = false, isHidden = Hidden },
	{ key = "routeSpots", default = false, isHidden = Hidden },
}

function ns.FindSetting(key)
	for _, setting in ipairs(ns.settings) do
		if setting.key == key then
			return setting
		end
	end
end

function ns.GetSetting(key)
	return ns.db.settings[key]
end

function ns.SetSetting(key, value)
	ns.db.settings[key] = value
	local setting = ns.FindSetting(key)
	if setting and setting.apply then
		setting.apply()
	end
	ns.Changed()
end

-- Until 1.0.0 one switch was for all thin rings, and a range of 0 hid the colored one.
local function TakeOverRings(settings)
	if settings.hudRings == false then
		settings.hudRing1, settings.hudRing2 = false, false
	end
	settings.hudRings = nil
	settings.hudRing3, settings.hudRing3Range = nil, nil -- Until 1.0.1 there was a third one
	if settings.hudNodeRange == 0 then
		settings.hudNodeRing, settings.hudNodeRange = false, nil
	end
end

function ns.StartSettings()
	TakeOverRings(ns.db.settings)
	for _, setting in ipairs(ns.settings) do
		if ns.db.settings[setting.key] == nil then
			ns.db.settings[setting.key] = setting.default
		end
	end
end
