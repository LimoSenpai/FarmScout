-- The release notes of FarmScout. LimoUINews.lua has the window, which the LimoUI addons
-- share. Nothing in it scrolls, so keep the titles to a few words.
local _, ns = ...

local ICONS = "Interface\\Icons\\"

-- The notes are written for a release, from everything that changed since the last one.
-- Without notes there is no window and no button for it.
--
-- The newest version first. In each, put what matters most at the top:
--   { version = "v1.0.0",
--     { group = "new", id = "route", icon = "Interface\\Icons\\INV_Misc_Map_01" }, ... }
--   group: "new", "improved", "fixed" or "more"
--   id:    "news.<id>" is the title and "news.<id>.text" the details, below
local RELEASES = {
	{
		version = "v1.0.0",
		{ group = "new", id = "tracker", icon = ICONS .. "INV_Misc_Coin_01" },
		{ group = "new", id = "spots", icon = ICONS .. "INV_Misc_Map_01" },
		{ group = "new", id = "route", icon = ns.MEDIA .. "minimap.tga" },
		{ group = "new", id = "hud", icon = ICONS .. "INV_Misc_Spyglass_03" },
		{ group = "new", id = "history", icon = ICONS .. "INV_Misc_Book_09" },
		{ group = "new", id = "minimap", icon = ICONS .. "INV_Misc_Gear_01" },
		{ group = "more", id = "prices", icon = ICONS .. "INV_Misc_Note_01" },
		{ group = "more", id = "looks", icon = ICONS .. "INV_Misc_Gear_02" },
	},
}
local CURRENT_VERSION = RELEASES[1] and RELEASES[1].version

local TEXTS = {
	["news.title"] = "What's new in FarmScout %s",
	["news.title.all"] = "What's new",
	["news.older"] = "Older notes",
	["news.newer"] = "Newer notes",
	["news.new"] = "New",
	["news.improved"] = "Improved",
	["news.fixed"] = "Fixed",
	["news.more"] = "Also",
	["news.tracker"] = "Farming sessions",
	["news.tracker.text"] = "Type /farmscout and start a session. It counts your loot, its value and your gold per hour. You can pause it, and it goes on after a relog.",
	["news.spots"] = "Best spots",
	["news.spots.text"] = "FarmScout remembers where you loot during a session and ranks those areas by gold per hour. Click one to see what you get there and to set a waypoint to it.",
	["news.route"] = "Your route",
	["news.route.text"] = "A round through the places where you gathered, once there are three in a zone. Areas where you fight go from yellow to red. It is on the Route tab and on the world map.",
	["news.hud"] = "Map HUD",
	["news.hud.text"] = "Puts your minimap around your character, see-through, so that you see herbs and ore while you fly. Turn it on with the Map HUD button or /farmscout hud.",
	["news.history"] = "History",
	["news.history.text"] = "Your finished sessions with zone, time and value. Click one for its loot.",
	["news.minimap"] = "Minimap and DataBars",
	["news.minimap.text"] = "Click the minimap button for the window, right-click it for the map HUD, and drag it to move it. You can also add FarmScout to EllesmereUI DataBars.",
	["news.prices"] = "Prices",
	["news.prices.text"] = "Items count at what a vendor pays. With a MarketKeeper version newer than 1.0.0, they count at the Auction House prices it has seen.",
	["news.looks"] = "With or without EllesmereUI",
	["news.looks.text"] = "The windows use your class color and look right with and without EllesmereUI.",
}

local function IsNewer(version, than)
	local a, b = version:gmatch("%d+"), than:gmatch("%d+")
	for _ = 1, 3 do
		local x, y = tonumber(a()) or 0, tonumber(b()) or 0
		if x ~= y then
			return x > y
		end
	end
	return false
end

local function MarkSeen()
	ns.db.seenVersion = CURRENT_VERSION
end

ns.hasNews = CURRENT_VERSION ~= nil

if ns.hasNews then
	LimoUINews:Register({
		name = "FarmScout",
		version = CURRENT_VERSION,
		releases = RELEASES,
		text = function(key)
			return TEXTS[key] or key
		end,
		markSeen = MarkSeen,
		skin = function(window)
			ns.SkinNews(window)
		end,
	})
end

-- Nothing is news to someone who is new to the addon
ns.SkipNews = MarkSeen

function ns.AnnounceNews()
	if ns.hasNews and (not ns.db.seenVersion or IsNewer(CURRENT_VERSION, ns.db.seenVersion)) then
		LimoUINews:Announce("FarmScout")
	end
end

function ns.ToggleNews()
	if LimoUINews:IsShowing("FarmScout") then
		LimoUINews:Hide()
	else
		LimoUINews:Show("FarmScout")
	end
end
