-- The release notes of FarmScout. LimoUINews.lua has the window, which the LimoUI addons
-- share. Nothing in it scrolls, so keep the titles to a few words.
local _, ns = ...

-- The notes are written for a release, from everything that changed, and are empty until
-- the first one. Without notes there is no window and no button for it.
--
-- The newest version first. In each, put what matters most at the top:
--   { version = "v1.0.0",
--     { group = "new", id = "route", icon = "Interface\\Icons\\INV_Misc_Map_01" }, ... }
--   group: "new", "improved", "fixed" or "more"
--   id:    "news.<id>" is the title and "news.<id>.text" the details, below
local RELEASES = {}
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
