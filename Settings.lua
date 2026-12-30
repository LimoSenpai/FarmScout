-- The settings as plain data. The options window and LimoUI list them from here.
--   choices      the values to pick from; without it, the setting is on or off
--   apply        runs after a change
--   needsReload  the change only shows after a reload
--   isHidden     whether to leave the setting out
local _, ns = ...

local function Hidden()
	return true
end

ns.settings = {
	{
		key = "countMoney",
		default = true,
		label = "Count looted gold",
		explanation = "Adds the money you loot to the value of a session.",
	},
	{
		key = "historySize",
		default = 200,
		choices = { 50, 100, 200, 500 },
		label = "Sessions to keep",
		explanation = "The oldest finished sessions are removed beyond this number.",
	},
	{
		key = "minimapButton",
		default = true,
		label = "Show a minimap button",
		explanation = "Click it to open FarmScout, right-click it for these options, and drag it to move it.",
		apply = function()
			ns.UpdateMinimapButton()
		end,
	},
	{
		key = "worldMap",
		default = true,
		label = "Route on the world map",
		explanation = "Shows your route on the game's own map. A button beside the map has a menu for what you see.",
	},
	-- These have their switches where the route is shown.
	{ key = "worldMapRoute", default = true, isHidden = Hidden },
	{ key = "routeEnemies", default = true, isHidden = Hidden },
	{ key = "worldMapSpots", default = false, isHidden = Hidden },
	{ key = "routeSpots", default = false, isHidden = Hidden },
	{
		key = "matchEllesmereUI",
		default = true,
		needsReload = true, -- EllesmereUI can't take its look off again
		label = "Match EllesmereUI",
		explanation = "Turn this off to give FarmScout the game's standard look. Needs a reload.",
		isHidden = function()
			return not (EllesmereUI and EllesmereUI.RegisterSkin)
		end,
	},
}

function ns.GetSetting(key)
	return ns.db.settings[key]
end

function ns.SetSetting(key, value)
	ns.db.settings[key] = value
	for _, setting in ipairs(ns.settings) do
		if setting.key == key and setting.apply then
			setting.apply()
		end
	end
	ns.Changed()
end

function ns.StartSettings()
	for _, setting in ipairs(ns.settings) do
		if ns.db.settings[setting.key] == nil then
			ns.db.settings[setting.key] = setting.default
		end
	end
end
