-- Runs the addon against a small stand-in for the game. Not loaded by the game.
local now, frames, printed = 1000, {}, {}
local position, secret, fishing, lootGUID = { 0.4567, 0.1234 }, false, false, "GameObject-0-1-2-3-4-5"
local vendor = { [10] = 50, [20] = 700 }

format, strtrim = string.format, function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
SlashCmdList, Enum = {}, { ItemClass = { Weapon = 2, Armor = 4 } }
GetTime = function() return now end
GetServerTime = function() return 1700000000 + now end
UnitGUID = function() return "Player-1-A" end
UnitName = function() return "Tester" end
UnitClass = function() return "Priest", "PRIEST", 5 end
GetRealmName = function() return "Realm" end
issecretvalue = function() return secret end
IsFishingLoot = function() return fishing end
GetLootSourceInfo = function() return lootGUID, 1 end
C_Map = {
	GetBestMapForUnit = function() return 7 end,
	GetPlayerMapPosition = function()
		return position and { GetXY = function() return position[1], position[2] end }
	end,
}
C_CurrencyInfo = { GetCoinTextureString = function(c) return c .. "c" end }
C_Item = {
	GetItemInfoInstant = function(link)
		local id = tonumber(link:match("item:(%d+)"))
		if id then return id, "", "", "", 1, id == 20 and 4 or 7 end
	end,
	GetItemInfo = function(link)
		local id = tonumber(link:match("item:(%d+)"))
		if vendor[id] then return "n", link, 1, 1, 1, "", "", 1, "", 1, vendor[id] end
	end,
}
CreateFrame = function()
	local frame = { events = {} }
	function frame:RegisterEvent(e) self.events[e] = true end
	function frame:SetScript(_, f) self.f = f end
	frames[#frames + 1] = frame
	return frame
end
local realPrint = print
print = function(s) printed[#printed + 1] = s end

local function Fire(event, ...)
	for _, frame in ipairs(frames) do
		if frame.events[event] then frame.f(frame, event, ...) end
	end
end
local function Load(locale)
	frames = {}
	LOOT_ITEM_SELF = locale and "Ihr erhaltet Beute: %1$s." or "You receive loot: %s."
	LOOT_ITEM_SELF_MULTIPLE = locale and "Ihr erhaltet Beute: %1$sx%2$d." or "You receive loot: %sx%d."
	GOLD_AMOUNT, SILVER_AMOUNT, COPPER_AMOUNT = "%d Gold", "%d Silver", "%d Copper"
	local ns = {}
	for line in io.lines("FarmScout.toc") do
		if line:match("%.lua%s*$") then assert(loadfile(strtrim(line)))("FarmScout", ns) end
	end
	Fire("ADDON_LOADED", "FarmScout")
	Fire("PLAYER_LOGIN")
	return ns
end
local function Same(got, want, what)
	if got ~= want then error(what .. ": got " .. tostring(got) .. ", want " .. tostring(want), 2) end
end
local function Link(id, extra)
	return "|cnIQ2:|Hitem:" .. id .. ":" .. (extra or "") .. "|h[Thing x2.]|h|r"
end
local slash = function(s) printed = {}; SlashCmdList.FARMSCOUT(s) end

local ns = Load()
local changes = 0
ns.OnChange(function() changes = changes + 1 end)

-- Nothing counts without a session
Fire("CHAT_MSG_LOOT", "You receive loot: " .. Link(10) .. ".")
Same(ns.GetSession(), nil, "no session")
Same(next(ns.GetSpots(7)), nil, "no spots without a session")
slash("stop"); Same(printed[1]:match("No session") ~= nil, true, "stop without a session")

slash(" START "); Same(ns.IsRunning(), true, "started")
Same(ns.StartSession(), false, "no second start")
Fire("LOOT_READY"); Fire("LOOT_READY")
Fire("CHAT_MSG_LOOT", "You receive loot: " .. Link(10) .. "x3.")
Fire("LOOT_CLOSED")
Fire("CHAT_MSG_LOOT", "You receive loot: " .. Link(10) .. ".")
Fire("CHAT_MSG_LOOT", "Someone receives loot: " .. Link(10) .. "x9.")
Fire("CHAT_MSG_LOOT", "You receive item: " .. Link(10) .. "x9.")
Fire("CHAT_MSG_MONEY", "You loot 1,234 Gold, 5 Silver, 6 Copper")
local s = ns.GetSession()
Same(s.items[1].count, 4, "count"); Same(s.money, 12340506, "money"); Same(s.value, 12340706, "value")
Same(changes, 4, "change calls")
local spot = ns.GetSpots(7)["45:12"]
Same(spot.visits, 1, "one visit"); Same(spot.kinds.node, 1, "node"); Same(spot.items[10], 4, "spot items")

-- A second node on the same spot, then fishing without a position, then hidden chat
Fire("LOOT_READY"); Fire("CHAT_MSG_LOOT", "You receive loot: " .. Link(20, "a") .. "."); Fire("LOOT_CLOSED")
Fire("CHAT_MSG_LOOT", "You receive loot: " .. Link(20, "b") .. ".")
Same(spot.visits, 2, "second visit"); Same(#ns.GetSession().items, 3, "gear is kept apart")
position = nil
Fire("CHAT_MSG_LOOT", "You receive loot: " .. Link(10) .. "."); Same(spot.items[10], 4, "no position")
secret = true
Fire("CHAT_MSG_LOOT", "You receive loot: " .. Link(10) .. "."); secret = false
Same(ns.GetSession().items[3].count, 5, "hidden chat is skipped")
position, fishing = { 0.1, 0.1 }, true
now = now + 60
Fire("LOOT_READY"); Fire("CHAT_MSG_LOOT", "You receive loot: " .. Link(10) .. "."); Fire("LOOT_CLOSED"); fishing = false
Same(ns.GetSpots(7)["10:10"].kinds.fishing, 1, "fishing")

-- A relog keeps the session, and the time in between doesn't count
Fire("PLAYER_LOGOUT"); now = 5; ns = Load(true); now = now + 1740
s = ns.GetSession()
Same(s.seconds, 1800, "seconds over a relog"); Same(s.goldPerHour, s.value * 2, "gold per hour")
Fire("CHAT_MSG_LOOT", "Ihr erhaltet Beute: " .. Link(10) .. "x2.")
Same(ns.GetSession().items[3].count, 8, "other language")
slash("show"); Same(#printed, 5, "show lines")

-- Market prices win, broken ones don't hurt, and a finished session keeps its value
local vendorValue = ns.GetSession().value
MarketKeeper = { GetPrice = function() error("broken") end }
Same(ns.GetSession().value, vendorValue, "broken market")
MarketKeeper = { GetPrice = function(id) return id == 10 and 1000 or nil end }
local value = ns.GetSession().value
Same(value, vendorValue + 8 * 950, "market value")
slash("stop"); MarketKeeper = nil; vendor[10] = 1
Same(#ns.GetHistory(), 1, "saved"); Same(ns.Summarize(ns.GetHistory()[1]).value, value, "value stays")
ns.SetSetting("countMoney", false)
Same(ns.Summarize(ns.GetHistory()[1]).value, value - 12340506, "without gold")

Same(ns.ReadMoney("You loot 1,234,567 Gold"), 12345670000, "a lot of gold")

-- An empty session isn't kept, and the history has a limit
slash("start"); slash("stop"); Same(#ns.GetHistory(), 1, "empty session")
ns.SetSetting("historySize", 2)
for _ = 1, 3 do
	ns.StartSession(); Fire("CHAT_MSG_LOOT", "Ihr erhaltet Beute: |Hbattlepet:5:1|h[Pet]|h."); ns.StopSession()
end
Same(#ns.GetHistory(), 2, "history limit")
Same(ns.GetHistory()[2].items["battlepet:5:1"].count, 1, "battle pet")
realPrint("All tests passed")
