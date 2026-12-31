-- Runs the addon against a small stand-in for the game. Not loaded by the game.
local now, frames, printed = 1000, {}, {}
local position, secret, fishing, lootGUID = { 0.4567, 0.1234 }, false, false, "GameObject-0-1-2-3-4-5"
local vendor = { [10] = 50, [20] = 700, [30] = 50 }

format, strmatch, strtrim = string.format, string.match, function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
SlashCmdList, Enum = {}, { UIMapType = { Continent = 2, Zone = 3, Dungeon = 4, Micro = 5 }, ItemClass = { Weapon = 2, Armor = 4, Tradegoods = 7 },
	BankType = { Character = 0, Guild = 1, Account = 2 }, PlayerInteractionType = { Merchant = 5, Banker = 8, AccountBanker = 68 },
	BagSlotFlags = { ClassEquipment = 2, ClassConsumables = 4, ClassProfessionGoods = 8, ClassJunk = 16, ClassQuestItems = 32, ClassReagents = 128 } }
GetTime = function() return now end
GetServerTime = function() return 1700000000 + now end
UnitGUID = function() return "Player-1-A" end
UnitName = function() return "Tester" end
GetProfessions = function() end
local tradeLines = { [2871] = { "Khaz Algar Alchemy", 171 }, [2906] = { "Midnight Alchemy", 171 }, [2485] = { "Alchemy", 171 } }
C_TradeSkillUI = {
	GetTradeSkillDisplayName = function(id) return tradeLines[id] and tradeLines[id][1] or "Craft " .. id end,
	GetAllProfessionTradeSkillLines = function() local ids = {}; for id in pairs(tradeLines) do ids[#ids + 1] = id end return ids end,
	GetProfessionInfoBySkillLineID = function(id)
		local line = tradeLines[id]
		return line and { professionID = id, professionName = line[1], parentProfessionID = line[2], skillLevel = line[3] or 0, maxSkillLevel = line[4] or 0 }
	end,
}
UnitClass = function() return "Priest", "PRIEST", 5 end
GetRealmName = function() return "Realm" end
issecretvalue = function() return secret end
IsFishingLoot = function() return fishing end
GetLootSourceInfo = function() return lootGUID, 1 end
local waypoint, tracked
-- Smaller maps in map 8: the bigger map, the type, and left, top, width and height there.
-- 9 is a town, 10 is a place in that town, 11 a dungeon, and 12 is in another world
local parents = { [1] = { 0, 2 }, [9] = { 8, 3, 0.2, 0.4, 0.2, 0.4 }, [10] = { 9, 5, 0.5, 0.5, 0.5, 0.5 }, [11] = { 8, 4, 0, 0, 1, 1 }, [12] = { 8, 3 } }
C_Map = {
	GetBestMapForUnit = function() return 7 end,
	GetPlayerMapPosition = function()
		return position and { GetXY = function() return position[1], position[2] end }
	end,
	GetMapInfo = function(id)
		local parent = parents[id]
		return { mapID = id, name = "Map " .. id, mapType = parent and parent[2] or 3, parentMapID = parent and parent[1] or 1 }
	end,
	GetMapChildrenInfo = function(id)
		local list = {}
		for child, parent in pairs(parents) do if parent[1] == id or parents[parent[1]] and parents[parent[1]][1] == id then list[#list + 1] = { mapID = child } end end
		return list
	end,
	GetUserWaypoint = function() return waypoint end,
	SetUserWaypoint = function(point) waypoint = point; return true end,
	ClearUserWaypoint = function() waypoint = nil end,
	CanSetUserWaypointOnMap = function(id) return id == 7 end,
	GetMapWorldSize = function(id) if id == 8 then return 3000, 2000 end return 1000, 800 end,
	GetMapArtLayers = function() return { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } } end,
	GetMapArtLayerTextures = function() return { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 } end,
}
UiMapPoint = { CreateFromCoordinates = function(id, x, y) return { uiMapID = id, position = { x = x, y = y } } end }
C_SuperTrack = { SetSuperTrackedUserWaypoint = function(on) tracked = on end }
C_MapExplorationInfo = { GetExploredMapTextures = function()
	return { { textureWidth = 300, textureHeight = 200, offsetX = 10, offsetY = 20, fileDataIDs = { 13, 14 } } }
end }
GetPlayerFacing = function() return 1 end
securecallfunction = function(f, ...) return f(...) end
C_Item = {
	GetItemInfoInstant = function(link)
		link = tostring(link):gsub("^%d+$", "item:%0")
		local id = tonumber(link:match("item:(%d+)"))
		-- 10 is a herb, 30 is ore, 40 is neither, such as from a chest
		if id then return id, "", "", "", 1, id == 20 and 4 or 7, id == 10 and 9 or id == 30 and 7 or 0 end
	end,
	GetItemIconByID = function() return 1 end,
	GetItemInfo = function(link)
		local id = tonumber(link) or tonumber(link:match("item:(%d+)"))
		if vendor[id] then return "n", "|Hitem:" .. id .. "|h[Thing " .. id .. "]|h", 1, 1, 1, "", "", 1, "", 1, vendor[id] end
	end,
}
-- A frame, texture or text. It keeps texts, scripts and whether it is shown, checks its
-- anchors, and ignores the rest. A method the game doesn't have goes unnoticed here.
local Region, lines, textures = {}, {}, {}
local function New(parent)
	return setmetatable({ events = {}, scripts = {}, isShown = true, parent = parent }, {
		__index = function(_, key)
			if Region[key] then return Region[key] end
			if type(key) == "string" and key:match("^%u") and not ({ ScrollBar = 1, NineSlice = 1, Bg = 1, PortraitContainer = 1, TitleContainer = 1, NewBox = 1, CloseButton = 1 })[key] then
				return function() end
			end
		end,
	})
end
function Region:RegisterEvent(e) self.events[e] = true end
function Region:SetScript(name, f) self.scripts[name] = f end
function Region:HookScript(name, f) self.scripts[name] = f end
function Region:GetScript(name) return self.scripts[name] end
function Region:SetText(text) self.text = tostring(text) end
function Region:Show()
	local wasShown = self.isShown
	self.isShown = true
	if not wasShown and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Region:SetEnabled(on) self.enabled = on end
function Region:GetText() return self.text end
function Region:HasFocus() return false end
function Region:Hide()
	local wasShown = self.isShown
	self.isShown = false
	if wasShown and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Region:SetShown(shown) if shown then self:Show() else self:Hide() end end
function Region:IsVisible() return self.isShown and (not self.parent or not self.parent.IsVisible or self.parent:IsVisible()) end
function Region:IsShown() return self.isShown end
function Region:GetParent() return self.parent end
function Region:SetParent(parent) self.parent = parent end
function Region:SetPoint(point, a, b, c, d)
	assert(type(point) == "string", "anchor")
	for _, value in pairs({ c, d }) do assert(type(value) == "number", "offset") end
	self.points = (self.points or 0) + 1
	self.anchors = self.anchors or {}
	self.anchors[#self.anchors + 1] = { point, a, b, c, d }
end
function Region:ClearAllPoints() self.anchors = {} end
function Region:GetNumPoints() return #(self.anchors or {}) end
function Region:GetPoint(index) return unpack(self.anchors[index], 1, 5) end
function Region:GetRegions() end
function Region:GetChildren()
	local children = {}
	for _, frame in ipairs(frames) do if frame.parent == self then children[#children + 1] = frame end end
	return unpack(children)
end
-- What is set can be read again
for name, default in pairs({ Scale = 1, Alpha = 1, Zoom = 0, FrameStrata = "LOW", EffectiveScale = 1 }) do
	Region["Get" .. name] = function(self) return rawget(self, name) or default end
	Region["Set" .. name] = function(self, value) self[name] = value end
end
function Region:EnableMouse(on) self.mouse = on end
function Region:IsMouseEnabled() return self.mouse ~= false end
function Region:EnableMouseWheel(on) self.wheel = on end
function Region:IsMouseWheelEnabled() return self.wheel ~= false end
function Region:IsForbidden() return false end
function Region:SetMaskTexture(mask) self.mask = mask end
function Region:SetWidth(width) assert(width > 0, "width") end
function Region:SetTextScale(scale) assert(scale > 0 and scale <= 1, "scale") end
function Region:GetUnboundedStringWidth() return 7 * #(self.text or "") end
function Region:GetWidth() return 200 end
function Region:GetHeight() return 200 end
function Region:GetStringHeight() return 14 end
function Region:GetFrameLevel() return 1 end
function Region:GetLeft() return 5 end
function Region:GetTop() return 6 end
function Region:GetBottom() return 100 end
function Region:GetCenter() return self.center or 50, 50 end
function Region:SetStartPoint(_, _, x, y) self.from = { x, y } end
function Region:SetEndPoint(_, _, x, y) self.to = { x, y } end
function Region:GetScale() return self.scale or 1 end
function Region:SetScale(scale) assert(scale > 0, "scale"); self.scale = scale end
function Region:SetTexture(file) self.file = file end
function Region:CreateLine() local line = New(self); lines[#lines + 1] = line; return line end
function Region:CreateTexture() local texture = New(self); textures[#textures + 1] = texture; return texture end
function Region:CreateFontString() return New(self) end
local named, tickers = {}, {}
CreateFrame = function(_, name, parent, template)
	local frame = New(parent)
	if template == "ButtonFrameTemplate" then frame.Inset, frame.CloseButton = New(frame), New(frame) end
	if template == "ScrollFrameTemplate" then frame.ScrollBar = New(frame) end
	if name then named[name] = frame end
	frames[#frames + 1] = frame
	return frame
end
UIParent, Minimap, GameTooltip, UISpecialFrames = New(), New(), New(), {}
ButtonFrameTemplate_HidePortrait, ButtonFrameTemplate_HideButtonBar = function() end, function() end
StaticPopupDialogs, SOUNDKIT, PlaySound = {}, {}, function() end
C_Timer = {
	NewTicker = function(_, f) tickers[#tickers + 1] = f end,
	After = function(_, f) f() end,
}
C_ClassColor = { GetClassColor = function(class, extra)
	assert(class == "PRIEST" and extra == nil, "class color")
	return { GetRGB = function() return 1, 1, 1 end, WrapTextInColorCode = function(_, text) return text end }
end }
GetLocale = function() return "enUS" end
C_TooltipInfo = { GetHyperlink = function(link)
	return { lines = { { leftText = "Thing" }, { leftText = link:find("item:30:") and "Use: Study to increase your Midnight Mining Knowledge by 3." or "" } } }
end }
Mixin = function(frame, mixin) for key, value in pairs(mixin) do frame[key] = value end end
NineSliceUtil, PixelUtil = New(), New()
HIGHLIGHT_FONT_COLOR = { GetRGB = function() return 1, 1, 1 end }
BreakUpLargeNumbers = function(n) return tostring(n) end
date = os.date
hooksecurefunc = function(object, name, hook)
	local original = object[name]
	object[name] = function(...) original(...); hook(...) end
end
local cvars, instance, fighting = { rotateMinimap = "0" }, false, false
C_CVar = { GetCVar = function(name) return cvars[name] end, SetCVar = function(name, value) cvars[name] = value end }
local hasData, dataLoads = false, 0
local farmHudOn, popup, disabled, reloads = false, nil, nil, 0
StaticPopup_Show = function(name) popup = name end
ReloadUI = function() reloads = reloads + 1 end
Item = { CreateFromItemLink = function() return { ContinueOnItemLoad = function(_, f) f() end } end }
C_AddOns = {
	IsAddOnLoaded = function(name) return name == "FarmHud" and farmHudOn end,
	DisableAddOn = function(name) disabled = name end,
	DoesAddOnExist = function() return hasData end,
	LoadAddOn = function(name) assert(name == "GatherMate2_Data"); dataLoads = dataLoads + 1; return true end,
}
IsInInstance, InCombatLockdown = function() return instance end, function() return fighting end
CreateVector2D = function(x, y) return { x = x, y = y } end
-- The world counts north and west, in yards
C_Map.GetWorldPosFromMapPos = function(id, at)
	local x, y = at.x, at.y
	while parents[id] and id ~= 1 do
		local _, _, left, top, width, height = unpack(parents[id])
		if not left then return 2, { GetXY = function() return x, y end } end
		x, y, id = left + x * width, top + y * height, parents[id][1]
	end
	return 1, { GetXY = function() return 5000 - y * 800, 3000 - x * 1000 end }
end
C_Map.GetMapPosFromWorldPos = function(world, position, id)
	if world ~= 1 then return nil end
	local north, west = position:GetXY()
	local left, top, width, height = 0, 0, 1, 1
	if parents[id] then _, _, left, top, width, height = unpack(parents[id]) end
	return id, { GetXY = function() return ((3000 - west) / 1000 - left) / width, ((5000 - north) / 800 - top) / height end }
end
C_Minimap = { GetViewRadius = function() return 233 end }
GetPlayerFacing = function() return 0 end
strjoin = function(separator, ...) return table.concat({ ... }, separator) end
tostringall = function(...)
	local all = { ... }
	for i = 1, select("#", ...) do all[i] = tostring(all[i]) end
	return unpack(all)
end
wipe = function(t) for key in pairs(t) do t[key] = nil end end
CopyTable = function(t) local copy = {}; for key, value in pairs(t) do copy[key] = value end return copy end
local realPrint = print
print = function(s) printed[#printed + 1] = s end

local function Fire(event, ...)
	for _, frame in ipairs(frames) do
		if frame.events[event] then frame.scripts.OnEvent(frame, event, ...) end
	end
end
local notes = "local RELEASES = {}" -- Put in place of the release notes; false keeps the real ones
local function Load(locale)
	frames, named, tickers, LibStub = {}, {}, {}, nil
	LOOT_ITEM_SELF = locale and "Ihr erhaltet Beute: %1$s." or "You receive loot: %s."
	LOOT_ITEM_SELF_MULTIPLE = locale and "Ihr erhaltet Beute: %1$sx%2$d." or "You receive loot: %sx%d."
	GOLD_AMOUNT, SILVER_AMOUNT, COPPER_AMOUNT = "%d Gold", "%d Silver", "%d Copper"
	local ns = {}
	LimoUINews = nil
	for line in io.lines("FarmScout.toc") do
		if line:match("%.lua%s*$") then 
			local file = assert(io.open((strtrim(line):gsub("\\", "/"))))
			local code = file:read("*a"):gsub("local RELEASES = %b{}", notes or "%0")
			file:close()
			assert(loadstring(code, "@" .. strtrim(line)))("FarmScout", ns)
		 end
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
local gathers = FarmScoutDB.gathers[7]
Same(#gathers, 1, "one gather"); Same(gathers[1].kind, "herb", "gathered kind"); Same(gathers[1].time, 1700001000, "gather time")
Same(gathers[1].x, 456, "gather x"); Same(gathers[1].shard, 3, "shard"); Same(gathers[1].node, 4, "sort of node")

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
Same(ns.GetSpots(7)["10:10"].kinds.fishing, 1, "fishing"); Same(#gathers, 1, "gear and fish are no gathers")

-- A relog keeps the session, and the time in between doesn't count
Fire("PLAYER_LOGOUT"); now = 5; ns = Load(true); now = now + 1740
s = ns.GetSession()
Same(s.seconds, 1800, "seconds over a relog"); Same(s.goldPerHour, s.value * 2, "gold per hour")
Fire("CHAT_MSG_LOOT", "Ihr erhaltet Beute: " .. Link(10) .. "x2.")
Same(ns.GetSession().items[3].count, 8, "other language")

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

-- Pausing: neither time nor loot counts, also over a relog
position = { 0.52, 0.38 }
slash("start"); now = now + 10
slash("pause"); now = now + 100
Same(ns.GetSession().paused, true, "paused"); Same(ns.GetSession().seconds, 10, "paused time")
Fire("CHAT_MSG_LOOT", "Ihr erhaltet Beute: " .. Link(10) .. "."); Same(#ns.GetSession().items, 0, "paused loot")
Same(ns.GetSpots(7)["52:38"], nil, "paused spot")
Fire("PLAYER_LOGOUT"); ns = Load(true); now = now + 50
Same(ns.GetSession().seconds, 10, "paused over a relog")
slash("pause"); now = now + 5; Same(ns.GetSession().seconds, 15, "goes on")

-- Instances: paused inside, unless the player lets it go on. What they paused stays paused
local function Travel(inside) instance = inside; Fire("PLAYER_ENTERING_WORLD") end
Travel(true); now = now + 50; Same(ns.GetSession().paused, "instance", "paused in an instance"); Same(ns.GetSession().seconds, 15, "no time inside")
Fire("PLAYER_LOGOUT"); ns = Load(true); Travel(true); Same(ns.GetSession().paused, "instance", "still paused after a reload")
Travel(false); now = now + 5; Same(ns.GetSession().paused, nil, "goes on outside"); Same(ns.GetSession().seconds, 20, "time outside")
Travel(true); slash("pause"); now = now + 5; Travel(true); Same(ns.GetSession().seconds, 25, "resumed inside"); Travel(false); Same(ns.IsCounting(), true, "and outside")
slash("pause"); Travel(true); Travel(false); Same(ns.GetSession().paused, true, "paused by hand"); slash("pause")
Travel(true); ns.SetSetting("pauseInInstance", false); Same(ns.IsCounting(), true, "option off"); Travel(false)
Travel(true); Same(ns.IsCounting(), true, "not paused with the option off"); Travel(false); ns.SetSetting("pauseInInstance", true)

-- Areas: time in them, a new visit after a while, and gold per hour once it says something
local function Farm(seconds) for _ = 1, seconds / 5 do now = now + 5; tickers[1]() end end
vendor[10] = 50
tickers[1]()
Fire("CHAT_MSG_LOOT", "Ihr erhaltet Beute: " .. Link(10) .. "x4."); Farm(100)
local function Area()
	for _, area in ipairs(ns.GetBestAreas()) do if area.x == 52 then return area end end
end
Same(Area().goldPerHour, nil, "too early"); Same(Area().seconds, 100, "time there")
position = { 0.95, 0.95 }; Farm(700); position = { 0.52, 0.38 }; Farm(200)
Same(Area().visits, 2, "visits"); Same(Area().seconds, 300, "time over two visits")
Same(Area().goldPerHour, 2400, "area rate"); Same(ns.GetBestAreas()[1].x, 52, "best first")
Same(ns.GetSession().mapID, 7, "zone")
-- Gear counts at what the looted version is worth, and older finds without that at the usual price
do
	local getInfo = C_Item.GetItemInfo
	C_Item.GetItemInfo = function(link)
		if tostring(link):find("item:20:rare", 1, true) then return "n", link, 1, 1, 1, "", "", 1, "", 1, 9000 end
		return getInfo(link)
	end
	local before = Area().value
	Fire("CHAT_MSG_LOOT", "Ihr erhaltet Beute: " .. Link(20, "rare") .. ".")
	Same(Area().value - before, 9000, "value of the looted version")
	ns.GetSpots(7)["52:38"].items[20] = 2; Same(Area().value - before, 9700, "an older find")
	MarketKeeper = { GetPrice = function(id) return id == 20 and 50 or nil end }; Same(Area().value - before, 100, "market price first"); MarketKeeper = nil
	ns.GetSpots(7)["52:38"].items[20], ns.GetSpots(7)["52:38"].gear = nil, nil
	C_Item.GetItemInfo = getInfo
end

-- Knowledge items, known by number or by their tooltip, and fights
position = nil
for _, id in ipairs({ 30, 237506, 237506 }) do Fire("CHAT_MSG_LOOT", "Ihr erhaltet Beute: " .. Link(id) .. ".") end
Same(ns.GetSession().knowledge, 3, "knowledge items")
local function Fight(seconds) Fire("PLAYER_REGEN_DISABLED"); now = now + seconds; Fire("PLAYER_REGEN_ENABLED") end
now = now + 60; position = { 0.6, 0.7 }; Fight(10); Fight(5)
Same(ns.GetFights(7)["60:70"].count, 2, "fights")
Same(ns.GetFights(7)["60:70"].seconds, 15, "time in combat")
slash("pause"); Fight(5); slash("pause"); Same(ns.GetFights(7)["60:70"].count, 2, "no fights while paused")
Fire("PLAYER_REGEN_ENABLED"); Same(ns.GetFights(7)["60:70"].count, 2, "the end of a fight from before a reload")
Fire("PLAYER_REGEN_DISABLED"); slash("pause"); Fire("PLAYER_REGEN_ENABLED"); slash("pause"); Same(ns.GetFights(7)["60:70"].count, 2, "paused during a fight")
-- Enemies that spawn from a node don't count, others do
local function Gather(guid) lootGUID = guid; Fire("LOOT_READY"); Fire("LOOT_CLOSED") end
Gather("GameObject-0-1"); now = now + 1; Fight(20); Same(ns.GetFights(7)["60:70"].count, 2, "spawned from a node")
now = now + 60; Fire("PLAYER_REGEN_DISABLED"); now = now + 0.5; Gather("GameObject-0-1"); Fire("PLAYER_REGEN_ENABLED")
Same(ns.GetFights(7)["60:70"].count, 2, "spawned before the loot came")
Gather("GameObject-0-1"); now = now + 3; Fight(5); Same(ns.GetFights(7)["60:70"].count, 3, "a little after gathering")
position = { 0.7, 0.7 }; now = now + 60; Fire("PLAYER_REGEN_DISABLED"); now = now + 5; Gather("GameObject-0-1"); Fire("PLAYER_REGEN_ENABLED")
Same(ns.GetFights(7)["70:70"].count, 1, "gathered during a fight")
now = now + 60; Gather("Creature-0-1"); Fight(5); Same(ns.GetFights(7)["70:70"].count, 2, "after looting an enemy")
position = { 0.6, 0.7 }; FarmScoutDB.combat[7]["70:70"] = nil
position = { 0.52, 0.38 }

-- The window: every tab and side panel, with loot, without, and after a click
now = now + 1; slash("")
local window = named.FarmScoutWindow
Same(window:IsShown(), true, "opens"); Same(window.stop:IsShown(), true, "stop button")
Same(window.time.text, ns.Duration(ns.GetSession().seconds), "time shown")
Same(window.pause.text, "Pause", "pause button"); window.pause.scripts.OnClick()
Same(window.pause.text, "Resume", "resume button"); window.pause.scripts.OnClick()
local function Rows()
	local rows = {}
	for _, frame in ipairs(frames) do if frame.cells and frame.isShown and frame.key then rows[#rows + 1] = frame end end
	return rows
end
ns.Open("spots"); local row = Rows()[1]
Same(row.cells[1].text:match("^Map 7") ~= nil, true, "spot name"); row.scripts.OnClick(row)
Same(window.panel:IsShown(), true, "side panel"); Same(window.panel.title.text, "Map 7 52, 38", "panel title")
local pointer = window.panel.waypoint
Same(pointer:IsShown(), true, "waypoint button"); pointer.scripts.OnClick()
Same(waypoint.uiMapID, 7, "waypoint map"); Same(waypoint.position.x, 0.52, "waypoint place"); Same(tracked, true, "tracked")
Same(pointer.text, "Remove waypoint", "can be removed"); pointer.scripts.OnClick()
Same(waypoint, nil, "removed"); Same(pointer.text, "Set waypoint", "can be set")
ns.ToggleWaypoint(8, 1, 1); Same(waypoint, nil, "not on every map"); Same(printed[#printed]:match("allow") ~= nil, true, "says so")
row.scripts.OnClick(row); Same(window.panel:IsShown(), false, "side panel closes")
window.new.scripts.OnClick(); Same(ns.IsRunning(), true, "new session"); Same(#ns.GetSession().items, 0, "starts empty")
slash("stop"); Same(window.stop:IsShown(), false, "no stop button"); Same(window.new.text, "Start session", "start button")
ns.Open("history"); local shown
for _, r in ipairs(Rows()) do if type(r.key) == "number" then shown = shown or r end end
shown.scripts.OnClick(shown); Same(window.panel.note.text, "Tester – Realm", "history panel"); Same(window.panel.waypoint:IsShown(), false, "no waypoint to a session")
slash(""); Same(window:IsShown(), false, "closes")

-- The route: its numbers, the tab and the world map
local function Shown(list, file)
	local count = 0
	for _, thing in ipairs(list) do if thing.isShown and (not file or tostring(thing.file):find(file, 1, true)) then count = count + 1 end end
	return count
end
FarmScoutDB.spots[8] = {}
for i, place in ipairs({ { 20, 20 }, { 60, 20 }, { 60, 80 }, { 20, 80 } }) do
	FarmScoutDB.spots[8][place[1] .. ":" .. place[2]] = { x = place[1], y = place[2], visits = i, kinds = { node = i }, items = { [i == 1 and 30 or 10] = 1 }, last = 1 }
end
FarmScoutDB.spots[8]["90:90"] = { x = 90, y = 90, visits = 9, kinds = { node = 9 }, items = { [40] = 9 }, last = 1 } -- Chests
FarmScoutDB.combat[8] = { ["40:50"] = { x = 40, y = 50, count = 2, seconds = 20 }, ["41:51"] = { x = 41, y = 51, count = 2, seconds = 0 }, ["80:80"] = { x = 80, y = 80, count = 1, seconds = 5 } }
ns.Changed()
local route = ns.GetRoute(8)
Same(#route.stops, 4, "stops"); Same(math.floor(route.length + 0.5), 4800, "length"); Same(route.visits, 10, "visits at the stops"); Same(ns.GetGatherTotals(8).visits, 10, "gathered in the zone, without chests"); Same(ns.GetGatherTotals(8).known, 0, "nothing from elsewhere")
Same(#ns.GetEnemyAreas(8), 1, "enemy areas"); Same(ns.GetEnemyAreas(8)[1].strength, 0.5, "fights and time")
Same(table.concat({ ns.HeatColor(0) }, " "), "1 0.85 0.1", "yellow"); Same(table.concat({ ns.HeatColor(0.5) }, " "), "1 0.45 0.05", "orange"); Same(table.concat({ ns.HeatColor(1) }, " "), "1 0.08 0.08", "red")
 Same(math.floor(ns.GetEnemyAreas(8)[1].x * 100), 41, "middle of an area")
slash("route"); local tab = ns.tabs.route
Same(window.panel:IsShown(), false, "no side panel"); Same(tab.title.text, "Map 7", "starts where you are")
tab.next.scripts.OnClick(); Same(tab.title.text, "Map 8", "next zone")
local function Pick() tab.controls[1].scripts.OnClick(tab.controls[1]); ns.Refresh() end
Pick(); Same(ns.GetSetting("routeKind"), "herb", "herbs only"); Same(tab.stops.text, "3", "without ore")
Pick(); Same(tab.stops.text, "0", "too little ore"); Pick()
Same(tab.stops.text, "4", "stops shown")
local function Says(text) return tab.note.text:find(text, 1, true) ~= nil end
Same(Says("Yellow to red"), true, "explains the colors"); Same(Says("Optional: with the addons GatherMate2"), true, "tells of GatherMate2")
local combat = FarmScoutDB.combat[8]; FarmScoutDB.combat[8] = nil; ns.Refresh(); Same(Says("No enemy areas here yet"), true, "says that there are none"); FarmScoutDB.combat[8] = combat
hasData = true; ns.Refresh(); Same(Says("Optional"), false, "not once it is there"); hasData = false; ns.Refresh(); Same(tab.length.text, "4800 yards", "length shown")
Same(Shown(textures, "glow.png"), 1, "red area"); Same(Shown(textures, "switch-knob") >= 8, true, "dots"); Same(Shown(lines) > 20, true, "dashes")
tab.controls[2].scripts.OnClick(tab.controls[2]); ns.Refresh(); Same(Shown(textures, "glow.png"), 0, "enemy areas off")
ns.SetSetting("routeEnemies", true); ns.SetSetting("routeSpots", true); ns.SetSetting("routeSpots", false)
-- Zooming keeps the place under the cursor, and the window grows and shrinks
Same(Shown(textures, "arrow.png") > 0, true, "direction")
tab.mapPane.GetWidth = function() return 474 end; tab.mapPane.GetHeight = function() return 316 end
local width = tab.width; tab.plus.scripts.OnClick(); Same(tab.width, width * 1.5, "zoomed in")
tab.minus.scripts.OnClick(); tab.minus.scripts.OnClick(); Same(tab.width, width, "not smaller than the pane")
UIParent.GetWidth, UIParent.GetHeight = function() return 1920 end, function() return 1080 end
window.SetPoint = function(self, point) self.place = point end; FarmScoutDB.left, FarmScoutDB.top = 5, 6
tab.large.scripts.OnClick(); Same(window.place, "CENTER", "enlarged in the middle"); Same(tab.large.text, "Shrink", "enlarged"); Same(math.floor(select(2, tab:GetWindowSize())), 972, "window size")
Same(tab.width > width * 2, true, "larger map"); ns.Open("spots"); Same(window.place, "TOPLEFT", "back in its place"); ns.Open("route")
tab.large.scripts.OnClick(); Same(tab.width, width, "shrunk")
for i, stop in ipairs(route.stops) do local after = route.stops[i % 4 + 1]; if stop.y < 0.5 and after.y < 0.5 then Same(after.x > stop.x, true, "clockwise") end end
ns.tabs.route.back.scripts.OnClick(); Same(Shown(lines), 0, "no route, no lines")
-- Follows the player to another zone, unless a zone was picked with the arrows
do
	local getMap, here = C_Map.GetBestMapForUnit, 8
	C_Map.GetBestMapForUnit = function() return here end
	local function Wait() for _, frame in ipairs(frames) do if frame.parent and frame.parent.parent == tab.mapPane and frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame, 1) end end end
	Wait(); Same(tab.title.text, "Map 7", "a picked zone stays")
	ns.Open("spots"); ns.Open("route"); Same(tab.title.text, "Map 7", "also over another tab")
	window:Hide(); tab.pane.scripts.OnHide(tab.pane); ns.Open("route"); Same(tab.title.text, "Map 8", "the player's zone when opened again")
	here = 7; Wait(); Same(tab.title.text, "Map 7", "follows the player")
	here = 99; Wait(); Same(tab.title.text, "Map 7", "stays where the new zone has nothing")
	C_Map.GetBestMapForUnit = getMap
end
window:Hide()

local canvas, mapID = New(), 8
WorldMapFrame = New(); WorldMapFrame.GetMapID = function() return mapID end
WorldMapFrame.GetPinFrameLevelsManager = function() end
WorldMapFrame.ScrollContainer = New(); WorldMapFrame.ScrollContainer.Child = canvas
Fire("PLAYER_LOGIN")
local watcher = frames[#frames]
C_Texture = { GetAtlasInfo = function() return {} end }
local menu, choices = {}, {}
function menu:CreateTitle() end
function menu:CreateDivider() end
function menu:CreateButton() end
function menu:CreateRadio(label, isOn, pick) choices[label] = { isOn, pick } end
function menu:CreateCheckbox(label, isOn, toggle) choices[label] = { isOn, toggle } end
MenuUtil = { CreateContextMenu = function(owner, build) build(owner, menu) end }
local function Look() watcher.scripts.OnUpdate(watcher, 0.1) end
Look(); Same(Shown(lines) > 20, true, "world map route"); Same(Shown(textures, "glow.png"), 2, "red areas of the tab and the world map")
local pin
for _, frame in ipairs(frames) do if frame.tile then pin = frame end end
pin.scripts.OnEnter(pin); pin.scripts.OnClick(pin)
Same(choices["Show route"][1](), true, "ticked"); choices["Show route"][2](); Same(ns.GetSetting("worldMapRoute"), false, "menu"); Look(); Same(Shown(lines), 0, "world map route off")
choices["Ore"][2](); Same(ns.GetSetting("routeKind"), "ore", "ore in the menu"); Same(choices["Herbs"][1](), false, "not herbs")
choices["Herbs and ore"][2]()
ns.SetSetting("worldMapRoute", true); canvas.scale = 2; Look(); Same(Shown(lines) > 20, true, "zoomed in")
local view
for _, frame in ipairs(frames) do if frame.parent == canvas then view = frame end end
Same(view.scale, 0.5, "zoom undone"); Same(view:IsShown(), true, "on the map")
QuestMapFrame = New(); QuestMapFrame.IsVisible = Region.IsShown
for i, name in ipairs({ "QuestsTab", "EventsTab", "MapLegendTab" }) do
	local tab = New(QuestMapFrame); QuestMapFrame[name] = tab
	tab.IsVisible, tab.GetSize = Region.IsShown, function() return 40, 50 end
end
Look(); Same(pin.parent, QuestMapFrame, "beside the tabs"); QuestMapFrame:Hide(); Look(); Same(pin.parent, WorldMapFrame.ScrollContainer, "on the map")
mapID = 99; Look(); Same(view:IsShown(), false, "nothing on other maps"); Same(pin:IsShown(), true, "button on other maps")
mapID = 8; ns.SetSetting("worldMap", false); Look(); Same(view:IsShown(), false, "turned off"); Same(pin:IsShown(), false, "button turned off too")
WorldMapFrame = nil

-- The minimap button and the options
local button = named.FarmScoutMinimapButton
Same(button:IsShown(), true, "minimap button")
button.scripts.OnClick(button, "LeftButton"); Same(window:IsShown(), true, "button opens the window")
button.scripts.OnEnter(button)
local hudClicks, toggleHud = 0, ns.ToggleHud
ns.ToggleHud = function() hudClicks = hudClicks + 1 end
button.scripts.OnClick(button, "RightButton"); Same(hudClicks, 1, "right-click opens the HUD"); ns.ToggleHud = toggleHud
ns.SetSetting("rightClick", "options"); button.scripts.OnEnter(button)
button.scripts.OnClick(button, "RightButton"); Same(named.FarmScoutOptions:IsShown(), true, "options")
local entry = LibStub("LibDataBroker-1.1"):GetDataObjectByName("FarmScout")
entry.OnTooltipShow(button); entry.OnClick(button, "LeftButton"); Same(window:IsShown(), false, "data broker")
ns.SetSetting("minimapButton", false); Same(button:IsShown(), false, "button turned off")
local function Page()
	local counts = {}
	for i, group in ipairs(LimoUIPages.FarmScout.groups) do counts[i] = #group.options end
	return table.concat(counts, " ")
end
Same(Page(), "2 3 6 6 6 1", "options in LimoUI")
local points = button.points
button:SetParent(UIParent); ns.SetSetting("minimapButton", true)
Same(button.points, points, "left alone while the HUD has the minimap")

-- The warband bank: bags and tabs hold { id, count }, and a move takes two turns of the timer
local slots, cursor, canUse, moves, reagentSlots = {}, nil, true, {}, 0
local noSplit, late, refuse, splitErrors = false, false, nil, 0
local function Slot(bag, slot) return slots[bag] and slots[bag][slot] end
bit = {
	bor = function(...) local sum = 0; for _, n in ipairs({ ... }) do sum = sum + n end return sum end,
	band = function(a, b) local sum, at = 0, 1; while at <= a and at <= b do if math.floor(a / at) % 2 == 1 and math.floor(b / at) % 2 == 1 then sum = sum + at end at = at * 2 end return sum end,
}
ItemLocation = { CreateFromBagAndSlot = function(_, bag, slot) return { bag = bag, slot = slot } end }
C_Item.GetItemMaxStackSizeByID = function() return 100 end
C_Item.CanBeRefunded = function(at) return Slot(at.bag, at.slot).refund == true end
GetCursorInfo = function() return cursor and "item" end
ClearCursor = function() cursor = nil end
C_Container = {
	GetContainerNumSlots = function(bag) return (bag == 0 or bag >= 12) and 3 or bag == 5 and reagentSlots or 0 end,
	GetContainerNumFreeSlots = function() return 0, 0 end,
	GetContainerItemInfo = function(bag, slot)
		local at = Slot(bag, slot)
		return at and { itemID = at[1], stackCount = at[2], isLocked = at.locked }
	end,
	SplitContainerItem = function(bag, slot, count) cursor = { bag, slot, count } end,
	PickupContainerItem = function(bag, slot)
		if not cursor then cursor = { bag, slot, Slot(bag, slot)[2] } return end
		local from = Slot(cursor[1], cursor[2])
		assert(not from.locked, "moved while busy")
		from.locked = true
		moves[#moves + 1] = { from = cursor, to = { bag, slot }, turns = 2 }
		cursor = nil
	end,
}
C_Bank = {
	CanUseBank = function() return canUse end,
	IsItemAllowedInBankType = function(_, at) return not Slot(at.bag, at.slot).bound end,
	FetchPurchasedBankTabIDs = function() return { 12, 13 } end,
	FetchPurchasedBankTabData = function() return { { ID = 12, depositFlags = 2 }, { ID = 13, depositFlags = 128 } } end,
}
local After = C_Timer.After
C_Timer.After = function(_, f)
	for i = #moves, 1, -1 do
		local move = moves[i]
		move.turns = move.turns - 1
		if move.turns == 0 then
			local from, to = Slot(move.from[1], move.from[2]) or {}, Slot(unpack(move.to))
			if to and to[1] == from[1] then move.from[3] = math.min(move.from[3], 100 - to[2]) end
			if to and to[1] ~= (move.id or from[1]) or noSplit and from[2] ~= move.from[3] and move.to[1] >= 12 or refuse and move.to[1] == refuse[1] and move.to[2] == refuse[2] then
				splitErrors, from.locked = splitErrors + 1, nil
				table.remove(moves, i)
			elseif late and not move.hasLeft then
				-- The bags show it first, the bank three turns later
				move.hasLeft, move.turns, move.id = true, 3, from[1]
				from[2], from.locked = from[2] - move.from[3], nil
				if from[2] == 0 then slots[move.from[1]][move.from[2]] = nil end
			elseif move.hasLeft then
				if to then to[2] = to[2] + move.from[3] else slots[move.to[1]][move.to[2]] = { move.id, move.from[3] } end
				table.remove(moves, i)
			else
			if to then to[2] = to[2] + move.from[3] else slots[move.to[1]][move.to[2]] = { from[1], move.from[3] } end
			assert(Slot(unpack(move.to))[1] == from[1] and Slot(unpack(move.to))[2] <= 100, "bad place")
			from[2], from.locked = from[2] - move.from[3], nil
			if from[2] == 0 then slots[move.from[1]][move.from[2]] = nil end
			table.remove(moves, i)
			end
		end
	end
	f()
end
local function Bank(bags, first, second)
	slots = { [0] = bags, [5] = {}, [12] = first or {}, [13] = second or {} }; printed = {}
	Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 8); Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 8)
	local text = {}
	for _, bag in ipairs({ 0, 12, 13 }) do
		for slot = 1, 3 do local at = Slot(bag, slot); text[#text + 1] = at and at[1] .. "x" .. at[2] or "-" end
	end
	return table.concat(text, " ")
end
local herb = "Ihr erhaltet Beute: " .. Link(10) .. "x"
FarmScoutDB = nil; ns = Load(true)
Same(Bank({ { 10, 50 } }), "10x50 - - - - - - - -", "nothing is stored by default")
ns.SetSetting("warbankStore", true)
Same(Bank({ { 10, 50 } }), "10x50 - - - - - - - -", "not looted")
Fire("CHAT_MSG_LOOT", herb .. "30."); Fire("CHAT_MSG_LOOT", "Ihr erhaltet Beute: " .. Link(40) .. "x5.")
Same(Bank({ { 10, 50 }, { 40, 5 } }), "10x20 40x5 - - - - 10x30 - -", "only what was looted, into the tab for reagents")
Same(#printed, 1, "one chat line"); Same(printed[1]:find("Stored in the warband bank: 30 ", 1, true) ~= nil, true, "chat line")
Same(Bank({ { 10, 20 } }), "10x20 - - - - - - - -", "stored only once")
Fire("CHAT_MSG_LOOT", herb .. "30."); Bank({}); Same(Bank({ { 10, 30 } }), "10x30 - - - - - - - -", "looted ones were sold")
ns.SetSetting("warbankSource", "bags"); ns.SetSetting("warbankKeep", 20); ns.SetSetting("warbankChat", false)
Same(Bank({ { 10, 60 }, { 10, 100 }, { 30, 15 } }, { { 10, 90 } }), "10x20 - 30x15 10x100 - - 10x100 10x30 -", "fills stacks, keeps some")
Same(#printed, 0, "no chat line")
ns.SetSetting("warbankKeep", 0); ns.SetSetting("warbankKind", "ore")
Same(Bank({ { 10, 60 }, { 30, 15 }, { 30, 9, bound = true } }), "10x60 - 30x9 - - - 30x15 - -", "only ore, nothing bound")
Same(Bank({ { 30, 9, refund = true } }), "30x9 - - - - - - - -", "keeps what can be refunded")
local full = { { 1, 1 }, { 1, 1 }, { 1, 1 } }
Same(Bank({ { 30, 15 } }, full, { { 1, 1 }, { 30, 95 }, { 1, 1 } }), "30x10 - - 1x1 1x1 1x1 1x1 30x100 1x1", "full bank")
Same(printed[1]:find("no room", 1, true) ~= nil, true, "says that it is full")
canUse = false; Same(Bank({ { 30, 15 } }), "30x15 - - - - - - - -", "bank not available"); canUse = true
cursor = { 0, 1, 1 }; Same(Bank({ { 30, 15 } }), "30x15 - - - - - - - -", "the player holds something"); Same(printed[1]:find("couldn't be moved", 1, true) ~= nil, true, "says that it gave up"); cursor = nil
-- Taking out, for a profession at the highest level
local level, learned = 100, "Midnight Alchemy"
GetProfessions = function() return nil, 4, nil, 5, nil end
GetProfessionInfo = function(index)
	if index == 4 then return "Alchemy", 1, level, 100, 1, 1, 171, 0, 1, 1, learned end
	return "Fishing", 1, 100, 100, 1, 1, 356
end
local alchemy = ns.GetTakeOut(171)
ns.SetSetting("warbankStore", false); ns.SetSetting("warbankChat", true)
Same(Bank({}, { { 10, 90 } }), "- - - 10x90 - - - - -", "an empty list takes nothing out")
Same(ns.db.warbank[10], 90, "remembers what is in the bank")
alchemy[10] = 50
Same(Bank({ { 10, 20 } }, { { 10, 90 } }), "10x50 - - 10x60 - - - - -", "fills up to the amount")
Same(#printed, 1, "one line for taking out"); Same(printed[1]:find("Taken out of the warband bank: 30 ", 1, true) ~= nil, true, "taking out in the chat")
level = 99; Same(Bank({}, { { 10, 90 } }), "- - - 10x90 - - - - -", "not at the highest level")
level, learned = 100, "Khaz Algar Alchemy"
Same(Bank({}, { { 10, 90 } }), "- - - 10x90 - - - - -", "only an older expansion at the highest level")
ns.SetSetting("warbankStore", true); ns.SetSetting("warbankSource", "bags"); ns.SetSetting("warbankKind", "both"); local keep = ns.GetSetting("warbankKeep"); ns.SetSetting("warbankKeep", 0)
Same(Bank({ { 10, 30 } }), "- - - - - - 10x30 - -", "keeps nothing for the list then"); ns.SetSetting("warbankStore", false); ns.SetSetting("warbankKeep", keep)
learned = nil; Same(Bank({}, { { 10, 90 } }), "- - - 10x90 - - - - -", "can't tell")
learned = "Khaz Algar Alchemy"; tradeLines[2906][3], tradeLines[2906][4] = 100, 100
Same(Bank({}, { { 10, 90 } }), "10x50 - - 10x40 - - - - -", "the newest part tells its own level"); tradeLines[2906][3] = nil
learned = "Midnight Alchemy"; alchemy[10] = nil; ns.GetTakeOut(164)[10] = 50
Same(Bank({}, { { 10, 90 } }), "- - - 10x90 - - - - -", "not this profession"); ns.GetTakeOut(164)[10] = nil; alchemy[10] = 50
Same(Bank({ { 10, 70 } }, { { 10, 90 } }), "10x70 - - 10x90 - - - - -", "has enough")
alchemy[10] = 150
Same(Bank({ { 10, 90 }, { 1, 1 } }, { { 10, 30 } }, { { 10, 100 } }), "10x100 1x1 10x50 - - - 10x70 - -", "from several stacks into several")
Same(Bank({ { 10, 90 } }, { { 10, 30 } }), "10x100 10x20 - - - - - - -", "takes what there is")
Same(printed[2]:find("Still missing: 30 ", 1, true) ~= nil, true, "says what is missing")
Bank({ { 10, 100 }, { 10, 20 } }); Same(#printed, 0, "says it once")
ns.TakeOutNow(); Same(#printed, 0, "nothing without a bank")
Same(Bank({ { 1, 1 }, { 1, 1 }, { 10, 95 } }, { { 10, 80 } }), "1x1 1x1 10x100 10x75 - - - - -", "full bags")
Same(printed[#printed]:find("Your bags have no room", 1, true) ~= nil, true, "says that the bags are full")
ns.SetSetting("warbankStore", true); ns.SetSetting("warbankKind", "both"); alchemy[10] = 40
Same(Bank({ { 10, 60 }, { 30, 5 } }), "10x40 - - - - - 30x5 10x20 -", "stores only what is above the list")
Same(Bank({ { 10, 10 }, { 30, 5 } }, { { 10, 80 } }), "10x40 - - 10x50 - - 30x5 - -", "stores and takes out")
reagentSlots = 1; local plain = C_Item.GetItemInfo
C_Item.GetItemInfo = function() return "n", nil, 1, 1, 1, "", "", 1, "", 1, 1, 1, 1, 1, 1, nil, true end
ns.SetSetting("warbankStore", false); Same(Bank({}, { { 10, 90 } }), "- - - 10x50 - - - - -", "a reagent"); Same(Slot(5, 1)[2], 40, "into the reagent bag")
ns.SetSetting("warbankStore", true); ns.SetSetting("warbankSource", "bags"); ns.SetSetting("warbankKind", "all"); reagentSlots = 0; alchemy[10] = nil
Same(Bank({ { 40, 5 } }), "40x5 - - - - - - - -", "a reagent of another kind isn't a material")
ns.SetSetting("warbankKind", "reagents"); Same(Bank({ { 40, 5 } }), "- - - - - - 40x5 - -", "all reagents")
C_Item.GetItemInfo = function() return "n" end; Same(Bank({ { 40, 5 } }), "40x5 - - - - - - - -", "not a reagent")
C_Item.GetItemInfo = plain

-- The bank shows what arrives later than the bags do
ns.SetSetting("warbankStore", true); ns.SetSetting("warbankSource", "bags"); ns.SetSetting("warbankKeep", 20); ns.SetSetting("warbankKind", "both")
alchemy[10] = nil; late = true
Same(Bank({ { 10, 60 }, { 30, 50 } }), "10x20 30x20 - - - - 10x40 30x30 -", "waits until the bank shows it"); Same(splitErrors, 0, "no errors")
late, refuse = false, { 13, 1 }
Same(Bank({ { 10, 60 } }), "10x20 - - - - - - 10x40 -", "tries another place after an error"); Same(splitErrors, 2, "a split and a stack failed")
refuse = nil; noSplit = true; splitErrors = 0
Same(Bank({ { 10, 60 }, { 30, 50 } }), "10x20 30x20 - - - - 10x40 30x30 -", "splits in the bags if it has to"); Same(splitErrors, 1, "tries it only once")
noSplit = false
refuse = nil; alchemy[10] = 40; ns.SetSetting("warbankStore", false); ns.SetSetting("warbankKeep", 0)

-- The window for the list
SlashCmdList.FARMSCOUT("bank")
local takeOut = ns.tabs.warbank
Same(takeOut.name.text, "Craft 171", "opens with the profession of this character")
Same(takeOut.level.text, "Midnight Alchemy 100/100: takes out here.", "at the highest level")
learned = "Khaz Algar Alchemy"; ns.RefreshTakeOut(); Same(takeOut.level.text, "Midnight Alchemy not learned: takes nothing out.", "says why"); learned = "Midnight Alchemy"
level = 62; ns.RefreshTakeOut(); Same(takeOut.level.text, "Midnight Alchemy 62/100: not yet.", "not yet"); level = 100
takeOut.crafts[2].scripts.OnClick(); Same(takeOut.name.text, "Craft 164", "another profession")
Same(takeOut.level.text:find("doesn't have", 1, true) ~= nil, true, "not learned"); Same(takeOut.list.rows[1]:IsShown(), false, "its own list")
takeOut.crafts[1].scripts.OnClick()
Same(takeOut.now.enabled, false, "nothing to take out from without a bank")
ns.db.warbank = { [10] = 90, [30] = 5 }; ns.RefreshTakeOut()
Same(takeOut.bank.rows[2]:IsShown(), true, "what is in the bank")
C_Item.GetItemInfo = function() return "n" end; ns.db.warbank[20] = 3; ns.RefreshTakeOut()
Same(takeOut.bank.rows[3] and takeOut.bank.rows[3]:IsShown() or false, false, "only reagents"); C_Item.GetItemInfo = plain
takeOut.bank.rows[2].scripts.OnClick(takeOut.bank.rows[2]); Same(alchemy[30], 100, "a click adds it")
local row = takeOut.list.rows[2]; Same(row.itemID, 30, "the new row")
row.amount.box:SetText("250"); row.amount.box.scripts.OnEditFocusLost(row.amount.box); Same(alchemy[30], 250, "types an amount")
row.amount.box:SetText(""); row.amount.box.scripts.OnEditFocusLost(row.amount.box); Same(alchemy[30], 250, "an empty amount changes nothing")
row.remove.scripts.OnClick(row.remove); Same(alchemy[30], nil, "the cross removes it"); Same(row:IsShown(), false, "and its row")
GetCursorInfo = function() return cursor and "item", 30 end
cursor = {}; takeOut.list.rows[1].scripts.OnReceiveDrag(); Same(alchemy[30], 100, "dropped on the list"); cursor = nil
ns.Toggle(); takeOut.name.text = "old"; ns.RefreshTakeOut(); Same(takeOut.name.text, "old", "not drawn while closed")
C_Timer.After = After

-- An empty first start
FarmScoutDB, MarketKeeper = nil, nil; ns = Load()
for _, tab in ipairs({ "session", "spots", "route", "warbank", "history" }) do ns.Open(tab) end
Same(ns.Money(1234567), "123 |cffffd35ag|r", "gold"); Same(ns.Money(1234), "12 |cffc7c7cfs|r 34 |cffeda55fc|r", "silver")

-- What's new: nothing without notes. Otherwise not for someone new, once for everyone else,
-- and again from the options
local function News() return named.LimoUI_ReleaseNotes end
Same(News(), nil, "no window without notes"); Same(FarmScoutDB.seenVersion, nil, "nothing seen without notes")
Same(Page(), "2 3 6 6 6 1", "no button without notes")
FarmScoutDB.seenVersion = "v0.3.0"; ns = Load(); Same(News(), nil, "no window after an update without notes")
notes = 'local RELEASES = { { version = "v9.0.0", { group = "new", id = "a", icon = "a" }, { group = "fixed", id = "b", icon = "b" } } }'
FarmScoutDB = nil; ns = Load()
Same(FarmScoutDB.seenVersion, "v9.0.0", "someone new has seen it"); Same(News(), nil, "no news for someone new")
FarmScoutDB.seenVersion = "v0.3.0"; ns = Load()
Same(News():IsShown(), true, "news after an update"); Same(#News().rows, 2, "all changes listed")
Same(Page(), "2 3 6 6 6 1", "LimoUI has its own button for the notes")
ns.ToggleOptions(); local hasButton
for _, frame in ipairs(frames) do hasButton = hasButton or frame.text == "Release notes" end
Same(hasButton, true, "button for the notes in the own options"); ns.ToggleOptions()
News():Hide(); ns.ToggleNews(); Same(News():IsShown(), true, "news from the options")
ns.ToggleNews(); Same(News():IsShown(), false, "news closes")
-- The notes that ship. Between releases the addon's version is ahead of theirs
local testNotes = notes; notes = false
FarmScoutDB = { seenVersion = "v0.4.0" }; ns = Load()
Same(News():IsShown(), true, "the real notes show"); Same(#News().rows, 11, "all real notes listed")
local toc = io.open("FarmScout.toc"):read("*a")
local function Number(version)
	local major, minor, patch = version:match("(%d+)%.(%d+)%.(%d+)")
	return major * 1e6 + minor * 1e3 + patch
end
News():Hide()
Same(Number(FarmScoutDB.seenVersion) <= Number(toc:match("## Version: ([%d%.]+)")), true, "real notes seen, not newer than the .toc")
notes = testNotes

-- EllesmereUI hands its look over before or after the window is made
local calls = 0
local skin = setmetatable({ GetAccentColor = function() return 0, 1, 0 end }, { __index = function() return function() calls = calls + 1 end end })
local handOver
CreateColor = function() end
EllesmereUI = { RegisterSkin = function(_, f) handOver = f end }
FarmScoutDB = nil; ns = Load(); ns.Open("spots"); handOver(skin)
Same(ns.IsSkinned(), true, "skinned"); Same(calls > 20, true, "painted")
ns.ToggleOptions(); ns.Open("history"); ns.ToggleNews()
EllesmereUI = nil

-- The route: near places count as one area, legs don't cross, and it needs three areas
local function Places(...)
	local places = {}
	for i, place in ipairs({ ... }) do places[i] = { x = place[1], y = place[2], value = place[3] or 100, visits = 1, known = 0 } end
	return places
end
local function NoTime() return 0 end
FarmScoutDB = nil; ns = Load()
Same(ns.BuildRoute(Places({ 100, 100 }, { 190, 100 }, { 500, 500 }), NoTime, 0), nil, "two areas")
Same(ns.BuildRoute({}, NoTime, 0), nil, "no places")
local loop = ns.BuildRoute(Places({ 100, 100 }, { 900, 900 }, { 900, 100 }, { 100, 900 }), NoTime, 0)
local around = 0
for i, stop in ipairs(loop) do
	local after = loop[i % 4 + 1]
	around = around + math.sqrt((stop.x - after.x) ^ 2 + (stop.y - after.y) ^ 2)
end
Same(math.floor(around + 0.5), 3200, "no crossing")

-- Poor areas are left out, but never below three. Time counts against an area.
local four = Places({ 100, 100, 100 }, { 900, 900, 100 }, { 900, 100, 100 }, { 100, 900, 10 })
Same(#ns.BuildRoute(four, NoTime, 0), 3, "poor area")
Same(#ns.BuildRoute(Places({ 100, 100, 100 }, { 900, 900, 100 }, { 900, 100, 1 }), NoTime, 0), 3, "three stay")
local slow = ns.BuildRoute(Places({ 100, 100 }, { 900, 900 }, { 900, 100 }, { 100, 900 }), function(x) return x < 500 and 180 or 0 end, 360)
for _, stop in ipairs(slow) do Same(stop.strength, stop.x < 500 and 0.5 or 1, "time in an area") end
local joined = ns.BuildRoute(Places({ 100, 100, 300 }, { 180, 100, 100 }, { 900, 900 }, { 900, 100 }), NoTime, 0)
for _, stop in ipairs(joined) do if stop.x < 500 then Same(stop.x, 120, "middle by value"); Same(stop.visits, 2, "visits of an area") end end
local many = {}
for i = 0, 1599 do many[i + 1] = { x = i % 40 * 120, y = math.floor(i / 40) * 120, value = i + 1000, visits = 1, known = 0 } end
local started = os.clock(); Same(#ns.BuildRoute(many, NoTime, 0), 20, "limit"); assert(os.clock() - started < 0.2, "too slow")

-- A price that arrives late updates the route once
FarmScoutDB.spots[7] = { ["1:1"] = { x = 1, y = 1, kinds = { node = 1 }, items = { [30] = 2 } } }
local updates = 0; ns.OnChange(function() updates = updates + 1 end)
local after, runNow = nil, C_Timer.After; C_Timer.After = function(_, f) after = f end; vendor[30] = nil
Same(ns.GetGatherPlaces(7, 1000, 1000, "ore")[1].value, 2, "no price yet")
vendor[30] = 60
Fire("GET_ITEM_INFO_RECEIVED", 30, true); after(); after = nil; Same(updates, 1, "price arrived")
Same(ns.GetGatherPlaces(7, 1000, 1000, "ore")[1].value, 120, "with the price")
Fire("GET_ITEM_INFO_RECEIVED", 30, true); Same(after, nil, "asked once"); C_Timer.After = runNow

-- Known places from GatherMate2_Data: loaded once and not in a fight, near ones count as
-- one, and the player's own finds and time weigh more and more
hasData, fighting = true, true
GatherMateData2HerbDB = { [7] = { [1010101000] = 1, [1040103000] = 1, [4010101000] = 1, [9010101000] = 2, [9010901000] = 2, [1010901000] = 2 } }
GatherMateData2MineDB = { [7] = { [5010501000] = 3 } }
FarmScoutDB = nil; ns = Load()
Same(ns.GetRoute(7), nil, "no data in a fight"); Same(dataLoads, 0, "not loaded in a fight")
fighting = false; Fire("PLAYER_REGEN_ENABLED")
Same(#ns.GetRoute(7).stops, 6, "known places"); Same(ns.GetGatherTotals(7).visits, 0, "never gathered"); Same(ns.GetGatherTotals(7).known, 6, "from the data")
Same(dataLoads, 1, "loaded once"); Same(next(FarmScoutDB.spots), nil, "nothing saved")
Same(#ns.GetKnownPlaces(7, "herb")[1], 5, "near ones are one"); Same(ns.GetKnownPlaces(7, "herb")[1][1].x > 0, true, "in percent")
ns.SetSetting("routeKind", "herb"); Same(#ns.GetRoute(7).stops, 5, "only known herbs")
ns.SetSetting("knownPlaces", false); Same(ns.GetRoute(7), nil, "turned off"); ns.SetSetting("knownPlaces", true)
position = { 0.5, 0.5 }; ns.Open("route"); Same(ns.tabs.route.stops.text, "5", "tab where you never farmed"); ns.Toggle()
-- Own finds stay and count the same with the data on or off
FarmScoutDB.spots[7] = { ["10:10"] = { x = 10, y = 10, visits = 7, kinds = { node = 7 }, items = { [10] = 9 }, last = 1 } }; ns.Changed()
ns.Open("route"); local own = ns.tabs.route
Same(own.visits.text, "7", "own on the route"); Same(own.allVisits.text, "7", "own with the data"); Same(own.known.text, "5", "places from the data"); Same(own.rows[6]:IsShown(), true, "shows them")
ns.SetSetting("knownPlaces", false); ns.Refresh(); Same(own.visits.text, "0", "no route without it"); Same(own.allVisits.text, "7", "own without it"); Same(own.rows[6]:IsShown(), false, "no places to show")
ns.SetSetting("knownPlaces", true); ns.Toggle(); FarmScoutDB.spots[7] = nil; ns.Changed()
local function Strength(places, seconds, x)
	for _, stop in ipairs(ns.BuildRoute(places, function(at) return at < 500 and seconds or 0 end, seconds)) do
		if (stop.x < 500) == (x < 500) then return stop.strength end
	end
	return 0
end
local function Mixed(value)
	return { { x = 100, y = 100, value = value, visits = 5, known = 1 }, { x = 900, y = 100, value = 0, visits = 0, known = 1 }, { x = 900, y = 900, value = 0, visits = 0, known = 1 } }
end
Same(Strength(Mixed(1000), 60, 100), 1, "own finds win"); Same(Strength(Mixed(0), 1800, 100) < 0.2, true, "nothing found in a long time")
hasData, GatherMateData2HerbDB, GatherMateData2MineDB = false, nil, nil

-- Smaller maps are part of the zone around them, on every map and with their own places kept
FarmScoutDB = nil; ns = Load(); vendor[10] = 50
local function Spot(id, x, y) FarmScoutDB.spots[id] = FarmScoutDB.spots[id] or {}; FarmScoutDB.spots[id][x .. ":" .. y] = { x = x, y = y, visits = 1, kinds = { node = 1 }, items = { [10] = 1 } } end
Spot(8, 90, 10); Spot(8, 90, 90); Spot(9, 50, 50); Spot(10, 99, 99); Spot(12, 50, 50); Spot(11, 10, 10); ns.Changed()
local function Near(a, b, what) assert(math.abs(a - b) < 0.0001, what .. ": got " .. a .. ", want " .. b) end
local main, there = ns.GetMainMap(9); Same(main, 8, "a town is in its zone"); Near(there.left, 0.2, "left"); Near(there.height, 0.4, "height")
main, there = ns.GetMainMap(10); Same(main, 8, "two steps up"); Near(there.left, 0.3, "left of the inner map"); Near(there.width, 0.1, "its width")
Same(ns.GetMainMap(8), 8, "a zone"); Same(ns.GetMainMap(11), 11, "a dungeon stays"); Same(ns.GetMainMap(12), 12, "another world stays"); Same(ns.GetMainMap(1), 1, "a continent")
local joint = ns.GetRoute(8); Same(#joint.stops, 4, "one route"); Same(ns.GetRoute(9), joint, "the same in the town"); Same(ns.GetRoute(11), nil, "not from a dungeon")
local inTown = false
for _, stop in ipairs(joint.stops) do inTown = inTown or math.abs(stop.x - 0.301) < 0.0001 and math.abs(stop.y - 0.602) < 0.0001 end
Same(inTown, true, "in its place"); Same(FarmScoutDB.spots[9]["50:50"].x, 50, "saved as it was")
FarmScoutDB.areas[8] = { ["2:5"] = { seconds = 100 } }; FarmScoutDB.areas[9] = { ["4:4"] = { seconds = 50 }, ["1:1"] = { seconds = 7 } }
local bySquare, all = ns.GetZoneSeconds(8); Same(bySquare["2:5"], 150, "time in a square"); Same(bySquare["2:4"], 7, "time in another"); Same(all, 157, "time in the zone")
position = nil; ns.Open("route"); tab = ns.tabs.route
local titles = {}
for _ = 1, 3 do titles[tab.title.text] = true; tab.next.scripts.OnClick(tab.next); ns.Refresh() end
Same(titles["Map 8"] and titles["Map 11"] and titles["Map 12"], true, "zones in the tab"); Same(titles["Map 9"], nil, "no town in the tab"); ns.Toggle()
-- On the town's own map, only the part of the route that lies there
local townView = ns.CreateRouteView(UIParent); local before, dotsBefore = Shown(lines), Shown(textures, "switch-knob")
townView:Draw(9, 1000, 1000, { route = true, spots = true })
Same(Shown(lines) > before, true, "route in the town"); Same(Shown(textures, "switch-knob") - dotsBefore, 8, "two stops and two spots, with rims")
for i = #lines, 1, -1 do
	local line = lines[i]
	if line.parent == townView and line.isShown then assert(line.from[#line.from - 1] >= -0.01 and line.from[#line.from - 1] <= 1000.01, "inside the town's map") end
end
townView:Draw(99, 1000, 1000, {})
-- Stops too near each other are one, and the richer one stays where it is
local close = ns.BuildRoute(Places({ 100, 100, 300 }, { 300, 100, 100 }, { 900, 900 }, { 900, 100 }), NoTime, 0)
Same(#close, 3, "near stops are one")
for _, stop in ipairs(close) do if stop.x < 500 then Same(stop.x, 100, "the richer one"); Same(stop.visits, 2, "with both visits") end end

-- The dashes: 100 yards north is up, or to the right while facing west
local north = { { x = 500, y = 300 }, { x = 500, y = 290 }, { x = 500, y = 295 } }
local function First(facing, x, y)
	local got
	ns.EachDash(north, x or 500, y or 400, facing, 1, 150, function(...) got = got or { ... } end)
	return got
end
local up, right = First(0), First(math.pi / 2)
Same(math.floor(up[1] + 0.5), 0, "north x"); Same(math.floor(up[2] + 0.5), 100, "north y")
Same(math.floor(right[1] + 0.5), 100, "west x"); Same(math.floor(right[2] + 0.5), 0, "west y")
Same(First(0, 500, 900), nil, "out of view")
ns.EachDash({ { x = 0, y = 400 }, { x = 1000, y = 400 }, { x = 500, y = 5000 } }, 500, 400, 0, 1, 150, function(x1, y1, x2, y2)
	for _, value in ipairs({ x1, y1, x2, y2 }) do assert(math.abs(value) <= 150.001, "dash outside the map") end
end)

-- The arrows: from the stop in the south to the one in the north, so up, or right while facing west
local function Arrow(facing)
	local got = {}
	ns.EachArrow({ { x = 500, y = 440 }, { x = 500, y = 360 }, { x = 5000, y = 400 } }, 500, 400, facing, 1, 150,
		function(...) got[#got + 1] = { ... } end)
	return got[1]
end
Same(math.floor(Arrow(0)[4] + 0.5), 1, "arrow points north"); Same(math.floor(Arrow(math.pi / 2)[3] + 0.5), 1, "arrow points right")

-- The trail: 10 yards north then 10 east, with a break before the last point
local walked = {}
ns.EachStep({ { x = 0, y = 0, isStart = true }, { x = 0, y = -10 }, { x = 10, y = -10 }, { x = 90, y = 0, isStart = true } },
	10, -10, 0, 2, 150, function(...) walked[#walked + 1] = { ... } end)
Same(#walked, 2, "steps"); Same(walked[1][2], -20, "starts south"); Same(walked[2][1], -20, "from the west")
Same(walked[2][3], 0, "ends at the player"); Same(walked[2][5], 2, "step number")

-- The HUD borrows the minimap and gives everything back
local cluster = New(); Minimap.parent = cluster
Minimap:ClearAllPoints(); Minimap:SetPoint("TOPRIGHT", cluster, "TOPRIGHT", -3, -4); Minimap:SetZoom(2)
function Minimap:SetIconScale(scale) self.iconScale = scale end
ns = Load(); Minimap:SetMaskTexture(77); Minimap:SetIconScale(1.2); button = named.FarmScoutMinimapButton
local late = CreateFrame("Frame", nil, Minimap); late:SetFrameStrata("HIGH"); late:SetPoint("CENTER", Minimap, "CENTER", 1, 2)
local function Borrowed()
	return Minimap.anchors[#Minimap.anchors][2] == named.FarmScoutHud and Minimap:GetParent() == named.FarmScoutHud
end
local function CheckReturned(what)
	Same(ns.IsHudShown(), false, what); Same(Minimap:GetParent(), cluster, what .. ": parent")
	Same(#Minimap.anchors, 1, what .. ": anchors"); Same(Minimap.anchors[1][4], -3, what .. ": place")
	Same(Minimap:GetZoom(), 2, what .. ": zoom"); Same(Minimap.mask, 77, what .. ": mask"); Same(Minimap:GetAlpha(), 1, what .. ": alpha")
	Same(Minimap:IsMouseEnabled(), true, what .. ": mouse"); Same(cvars.rotateMinimap, "0", what .. ": rotation")
	Same(button:GetParent(), Minimap, what .. ": button"); Same(late:GetParent(), Minimap, what .. ": late frame")
	Same(Minimap.iconScale, 1.2, what .. ": icons")
	Same(late:GetFrameStrata(), "HIGH", what .. ": layer"); Same(late.anchors[1][5], 2, what .. ": anchor")
end
slash("hud"); local hud = named.FarmScoutHud
Same(ns.IsHudShown(), true, "HUD opens"); Same(Borrowed(), true, "map moved"); Same(cvars.rotateMinimap, "1", "map turns")
Same(Minimap:IsMouseEnabled(), false, "clicks go through"); Same(button:GetParent() ~= Minimap, true, "button put away")
Same(hud.message.text:match("^No session") ~= nil, true, "no session")
ns.StartSession(); Same(hud.message.text:match("^New area") ~= nil, true, "new area")
position = { 0.2, 0.2 }; Fire("LOOT_READY"); Fire("CHAT_MSG_LOOT", "You receive loot: " .. Link(10) .. "x3."); Fire("LOOT_CLOSED")
Same(hud.message.text:match("^%+3 Thing x2%.") ~= nil, true, "latest loot"); Same(hud.icon.isShown, true, "icon")
for _, place in ipairs({ { 0.6, 0.2 }, { 0.6, 0.7 } }) do
	position = place; now = now + 10
	Fire("LOOT_READY"); Fire("CHAT_MSG_LOOT", "You receive loot: " .. Link(10) .. "."); Fire("LOOT_CLOSED")
end
hud.scripts.OnUpdate(hud, 0.1); Same(#lines > 5, true, "route drawn")
Minimap:SetPoint("TOPLEFT", cluster, "TOPLEFT", 0, 0); Same(Borrowed(), true, "comes back when moved")
late:SetParent(Minimap); Fire("PLAYER_ENTERING_WORLD"); Same(late:GetParent() ~= Minimap, true, "put away again")
ns.SetSetting("hudRotate", false); Same(cvars.rotateMinimap, "0", "north up"); ns.SetSetting("hudRotate", true)
ns.SetSetting("hudIconSize", 150); Same(math.floor(Minimap.iconScale * 10 + 0.5), 18, "bigger icons")
ns.SetSetting("hudMapOpacity", 0); Same(Minimap:GetAlpha(), 0, "no terrain")
Minimap:SetAlpha(1); Same(Minimap:GetAlpha(), 0, "no flash")
fighting = true; Minimap:SetAlpha(1); Same(Minimap:GetAlpha(), 0, "no terrain in a fight"); fighting = false
-- How far the rings are from the middle, in yards
local function Rings()
	hud.scripts.OnUpdate(hud, 0.1)
	local found, list = {}, {}
	for _, line in ipairs(lines) do
		-- A ring starts straight up, and its first part ends 5 degrees on
		local from, to = line:IsShown() and line.from, line.to
		if from and from[1] == 0 and from[2] > 0 and math.abs(to[1] / to[2] - math.tan(math.pi / 36)) < 0.0001 then
			found[math.floor(from[2] / (hud:GetWidth() / 2) * 233 + 0.5)] = true
		end
	end
	for yards in pairs(found) do list[#list + 1] = yards end
	table.sort(list)
	return table.concat(list, " ")
end
Same(Rings(), "50 100 165", "all rings"); local drawn = #lines
ns.SetSetting("hudRing1", false); Same(Rings(), "100 165", "one ring off")
ns.SetSetting("hudRing2Range", 75); Same(Rings(), "75 165", "another distance")
ns.SetSetting("hudNodeRing", false); Same(Rings(), "75", "colored ring off")
ns.SetSetting("hudNodeRing", true); ns.SetSetting("hudRing1", true); Same(Rings(), "50 75 165", "on again")
Same(#lines, drawn, "lines are used again")
position = { 0.32, 0.3 }; hud.scripts.OnUpdate(hud, 0.1)
fighting = true; slash("hud"); Same(ns.IsHudShown(), true, "waits in a fight")
fighting = false; Fire("PLAYER_REGEN_ENABLED"); CheckReturned("closed after the fight")
ns.SetSetting("hudMapSize", 55); slash("hud"); slash("hud"); ns.SetSetting("hudMapSize", 65)
slash("hud"); ns.SetSetting("hudMapSize", 45); slash("hud"); ns.SetSetting("hudMapSize", 65); slash("hud")
do
	local size; local change = ns.ChangeMap
	ns.ChangeMap = function(s, ...) size = s; change(s, ...) end
	ns.SetSetting("hudMapSize", 45); Same(size, math.floor(UIParent:GetHeight() * 0.45), "a size from before the HUD was closed")
	ns.ChangeMap = change; slash("hud")
end
-- Enemy areas on the HUD
slash("hud"); position = { 0.6, 0.7 }; hud.scripts.OnUpdate(hud, 0.1)
local function Glows() local n = 0; for _, t in ipairs(textures) do if t.parent == hud.enemies and t:IsShown() then n = n + 1 end end return n end
Same(Glows(), 0, "no enemies yet"); for _ = 1, 2 do now = now + 60; Fire("PLAYER_REGEN_DISABLED"); now = now + 5; Fire("PLAYER_REGEN_ENABLED") end
now = now + 20; hud.scripts.OnUpdate(hud, 0.1); Same(Glows(), 1, "enemy area on the HUD")
ns.SetSetting("hudEnemies", false); hud.scripts.OnUpdate(hud, 0.1); Same(Glows(), 0, "enemy areas off"); ns.SetSetting("hudEnemies", true)
slash("hud"); position = { 0.32, 0.3 }
slash("hud"); instance = true; Fire("PLAYER_ENTERING_WORLD"); CheckReturned("closed in an instance")
slash("hud"); CheckReturned("not opened in an instance"); instance = false
slash("hud"); Fire("PLAYER_LOGOUT"); Same(cvars.rotateMinimap, "0", "logout"); slash("hud"); CheckReturned("closed")
slash("hud"); hud.strip.center = 80; hud.strip.scripts.OnDragStop(hud.strip)
local place = hud.strip.anchors[1]
Same(#hud.strip.anchors, 1, "one place"); Same(place[4], 30, "strip x"); Same(place[5], -94, "strip y")
hud.strip.scripts.OnClick(hud.strip); Same(named.FarmScoutWindow:IsShown(), true, "strip opens the window")
hud.close.scripts.OnClick(hud.close); CheckReturned("closed with the X"); Same(hud:IsShown(), false, "HUD hidden")
FarmHud = New(); slash("hud"); CheckReturned("not with FarmHud"); FarmHud = nil

-- EllesmereUI puts the map back under its own parent at once. Cut to size, that parent grows too
local holder = New(); holder.size = { 140, 100 }
function holder:GetSize() return unpack(self.size) end
function holder:SetSize(w, h) self.size = { w, h } end
Minimap.parent = holder
local guarded = Minimap.SetParent
Minimap.SetParent = function(self) guarded(self, holder) end
slash("hud"); Same(ns.IsHudShown(), true, "opens beside EllesmereUI")
Same(Minimap.anchors[#Minimap.anchors][2], named.FarmScoutHud, "still moved"); Same(holder.size[1], math.floor(UIParent:GetHeight() * 0.45), "holder grows")
slash("hud"); Same(holder.size[1], 140, "holder shrinks"); Same(Minimap.anchors[1][4], -3, "moved back")

-- The ring settings of 1.0.0 are taken over
FarmScoutDB.settings = { hudRings = false, hudNodeRange = 0 }; ns = Load()
Same(ns.GetSetting("hudRing2"), false, "thin rings stay off"); Same(ns.GetSetting("hudNodeRing"), false, "colored ring stays off")
Same(ns.GetSetting("hudNodeRange"), 165, "range has a value again")
ns.SetSetting("hudRing2", true); ns.SetSetting("hudNodeRange", 90); FarmScoutDB.settings.hudRing3, FarmScoutDB.settings.hudRing3Range = true, 200; ns = Load()
Same(ns.GetSetting("hudRing2"), true, "taken over once"); Same(ns.GetSetting("hudRing3"), nil, "the third ring is gone"); Same(ns.GetSetting("hudNodeRange"), 90, "range is kept")
-- Sharing: the code has the bytes that website/public/format.js describes. Here they stay unpacked
Enum.CompressionMethod, Enum.CompressionLevel, Enum.Base64Variant = { Deflate = 0 }, { OptimizeForSize = 2 }, { StandardUrlSafe = 1 }
local plain
C_EncodingUtil = {
	CompressString = function(text, method) assert(method == 0); plain = text; return text end,
	EncodeBase64 = function(text, variant) assert(variant == 1); return ("A"):rep(math.ceil(#text / 3) * 4 - 2) .. "==" end,
}
local function Gather(time, x, y, kind, node) return { time = time, x = x, y = y, kind = kind, node = node, shard = 3 } end
local function Hex(text) return (text:gsub(".", function(c) return ("%02x"):format(c:byte()) end)) end
FarmScoutDB = nil; ns = Load(); ns.Open("route"); slash("share")
local share = named.FarmScoutShare
Same(share.intro.text:match("nothing to share") ~= nil, true, "nothing to share"); Same(share.sent:IsShown(), false, "nothing to send"); slash("share")
FarmScoutDB.gathers = {
	[300] = { Gather(12, 1000, 5, "ore", 70000), Gather(13, 1, 2, "herb", 400), Gather(14, 1, 2, "herb", 400), Gather(15, 0, 3, "herb", 400), Gather(16, 0, 3, "herb") },
	[7] = { Gather(20, 10, 20, "ore", 5) },
}
slash("share"); Same(share:IsShown(), true, "share window")
Same(Hex(plain), "0007" .. "01" .. "000005" .. "02" .. "0001" .. "002724" .. "01"
	.. "012c" .. "02" .. "000190" .. "01" .. "0002" .. "000003" .. "01" .. "0003ea" .. "02" .. "011170" .. "02" .. "0001" .. "0f3e5d" .. "01", "bytes of the code")
Same(share.intro.text:match("holds (.-)%."), "4 places in 2 zones", "what it holds"); Same(share.page:IsShown(), false, "a link needs no page")
Same(share.code.box.text:match("^https://farmscout%.pages%.dev/#FS1%.A+$") ~= nil, true, "link")
share.code.box.scripts.OnTextChanged(share.code.box, true); Same(#share.code.box.text > 30, true, "typing changes nothing")
share.close.scripts.OnClick(); Same(FarmScoutDB.sharedUntil, 0, "not now")
slash("share"); table.insert(FarmScoutDB.gathers[7], Gather(21, 11, 21, "ore", 5)); share.sent.scripts.OnClick()
Same(FarmScoutDB.sharedUntil, 20, "sent"); Same(ns.UnsharedText(), "1 place you haven't shared yet.", "gathered meanwhile")
slash("share"); Same(Hex(plain), "00070100000502000100" .. "2b0d01", "only what is new"); share.sent.scripts.OnClick()
slash("share"); Same(share.intro.text:match("marked everything as sent") ~= nil, true, "all shared")
share.again.scripts.OnClick(); Same(share.intro.text:match("holds (.-)%."), "5 places in 2 zones", "all of it again"); Same(FarmScoutDB.sharedUntil, 21, "only once it is sent")
share.sent.scripts.OnClick(); Same(FarmScoutDB.sharedUntil, 21, "sent again")
-- "I sent them" changes nothing but that one time
local function Dump(value)
	if type(value) ~= "table" then return tostring(value) end
	local keys, list = {}, {}
	for key in pairs(value) do if key ~= "sharedUntil" then keys[#keys + 1] = key end end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for i, key in ipairs(keys) do list[i] = tostring(key) .. "=" .. Dump(value[key]) end
	return "{" .. table.concat(list, ",") .. "}"
end
FarmScoutDB.sharedUntil = 0
FarmScoutDB.spots[8] = { ["10:10"] = { x = 10, y = 10, visits = 7, kinds = { node = 7 }, items = { [10] = 9 }, last = 1 } }; ns.Changed()
local before, best, total = Dump(FarmScoutDB), Dump(ns.GetBestAreas()), ns.GetGatherTotals(8).visits
slash("share"); share.sent.scripts.OnClick(); ns.Changed()
Same(FarmScoutDB.sharedUntil, 21, "marked"); Same(Dump(FarmScoutDB), before, "nothing deleted"); Same(Dump(ns.GetBestAreas()), best, "best spots stay"); Same(total, 7, "a zone with finds"); Same(ns.GetGatherTotals(8).visits, total, "route numbers stay")
FarmScoutDB.sharedUntil = 0
-- A lot of finds: first the code instead of a link, then in parts
FarmScoutDB.gathers = {}
for map = 1, 8 do FarmScoutDB.gathers[map] = {}; for i = 1, 1500 do FarmScoutDB.gathers[map][i] = Gather(100 + i, i % 1000, map, "ore", 5) end end
slash("share"); Same(share.page:IsShown(), true, "code"); Same(share.code.box.text:match("^FS1%.") ~= nil, true, "no address in it"); slash("share")
for map = 9, 30 do FarmScoutDB.gathers[map] = {}; for i = 1, 1500 do FarmScoutDB.gathers[map][i] = Gather(100 + i, i % 1000, map, "ore", 5) end end
slash("share"); Same(#share.code.box.text <= 120000, true, "not longer than the page takes")
local parts = 0
repeat share.sent.scripts.OnClick(); parts = parts + 1; slash("share") until not share.sent:IsShown()
Same(parts > 1, true, "in parts"); Same(FarmScoutDB.sharedUntil, 1600, "all parts")

-- FarmHud: asks once
Load(); Same(popup, nil, "no FarmHud"); farmHudOn = true
Load(); Same(popup, "FARMSCOUT_FARMHUD", "asks"); StaticPopupDialogs[popup].OnCancel(); popup = nil
Load(); Same(popup, nil, "only once"); FarmScoutDB.askedFarmHud = nil
Load(); StaticPopupDialogs[popup].OnAccept(); Same(disabled, "FarmHud", "turned off"); Same(reloads, 1, "reload")
realPrint("All tests passed")
