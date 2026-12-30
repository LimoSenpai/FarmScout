-- Runs the addon against a small stand-in for the game. Not loaded by the game.
local now, frames, printed = 1000, {}, {}
local position, secret, fishing, lootGUID = { 0.4567, 0.1234 }, false, false, "GameObject-0-1-2-3-4-5"
local vendor = { [10] = 50, [20] = 700 }

format, strmatch, strtrim = string.format, string.match, function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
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
	GetMapInfo = function(id) return { name = "Map " .. id } end,
	GetMapWorldSize = function() return 3000, 2000 end,
	GetMapArtLayers = function() return { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } } end,
	GetMapArtLayerTextures = function() return { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 } end,
}
C_MapExplorationInfo = { GetExploredMapTextures = function()
	return { { textureWidth = 300, textureHeight = 200, offsetX = 10, offsetY = 20, fileDataIDs = { 13, 14 } } }
end }
GetPlayerFacing = function() return 1 end
securecallfunction = function(f, ...) return f(...) end
C_Item = {
	GetItemInfoInstant = function(link)
		local id = tonumber(link:match("item:(%d+)"))
		if id then return id, "", "", "", 1, id == 20 and 4 or 7 end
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
	return setmetatable({ events = {}, scripts = {}, shown = true, parent = parent }, {
		__index = function(_, key)
			if Region[key] then return Region[key] end
			if type(key) == "string" and key:match("^%u") and not ({ ScrollBar = 1, NineSlice = 1, Bg = 1, PortraitContainer = 1, TitleContainer = 1 })[key] then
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
	local wasShown = self.shown
	self.shown = true
	if not wasShown and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Region:Hide() self.shown = false end
function Region:SetShown(shown) if shown then self:Show() else self:Hide() end end
function Region:IsShown() return self.shown end
function Region:GetParent() return self.parent end
function Region:SetParent(parent) self.parent = parent end
function Region:SetPoint(point, a, b, c, d)
	assert(type(point) == "string", "anchor")
	for _, value in pairs({ c, d }) do assert(type(value) == "number", "offset") end
	self.points = (self.points or 0) + 1
end
function Region:SetWidth(width) assert(width > 0, "width") end
function Region:SetTextScale(scale) assert(scale > 0 and scale <= 1, "scale") end
function Region:GetUnboundedStringWidth() return 7 * #(self.text or "") end
function Region:GetWidth() return 200 end
function Region:GetHeight() return 200 end
function Region:GetFrameLevel() return 1 end
function Region:GetLeft() return 5 end
function Region:GetTop() return 6 end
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
BreakUpLargeNumbers = function(n) return tostring(n) end
date = os.date
local realPrint = print
print = function(s) printed[#printed + 1] = s end

local function Fire(event, ...)
	for _, frame in ipairs(frames) do
		if frame.events[event] then frame.scripts.OnEvent(frame, event, ...) end
	end
end
local function Load(locale)
	frames, named, tickers, LibStub = {}, {}, {}, nil
	LOOT_ITEM_SELF = locale and "Ihr erhaltet Beute: %1$s." or "You receive loot: %s."
	LOOT_ITEM_SELF_MULTIPLE = locale and "Ihr erhaltet Beute: %1$sx%2$d." or "You receive loot: %sx%d."
	GOLD_AMOUNT, SILVER_AMOUNT, COPPER_AMOUNT = "%d Gold", "%d Silver", "%d Copper"
	local ns = {}
	for line in io.lines("FarmScout.toc") do
		if line:match("%.lua%s*$") then assert(loadfile((strtrim(line):gsub("\\", "/"))))("FarmScout", ns) end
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

-- Knowledge items, known by number or by their tooltip, and fights
position = nil
for _, id in ipairs({ 30, 237506, 237506 }) do Fire("CHAT_MSG_LOOT", "Ihr erhaltet Beute: " .. Link(id) .. ".") end
Same(ns.GetSession().knowledge, 3, "knowledge items")
position = { 0.6, 0.7 }; Fire("PLAYER_REGEN_DISABLED"); Fire("PLAYER_REGEN_DISABLED")
Same(ns.GetFights(7)["60:70"].count, 2, "fights")
slash("pause"); Fire("PLAYER_REGEN_DISABLED"); slash("pause"); Same(ns.GetFights(7)["60:70"].count, 2, "no fights while paused")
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
	for _, frame in ipairs(frames) do if frame.cells and frame.shown and frame.key then rows[#rows + 1] = frame end end
	return rows
end
ns.Open("spots"); local row = Rows()[1]
Same(row.cells[1].text:match("^Map 7") ~= nil, true, "spot name"); row.scripts.OnClick(row)
Same(window.panel:IsShown(), true, "side panel"); Same(window.panel.title.text, "Map 7 52, 38", "panel title")
row.scripts.OnClick(row); Same(window.panel:IsShown(), false, "side panel closes")
window.new.scripts.OnClick(); Same(ns.IsRunning(), true, "new session"); Same(#ns.GetSession().items, 0, "starts empty")
slash("stop"); Same(window.stop:IsShown(), false, "no stop button"); Same(window.new.text, "Start session", "start button")
ns.Open("history"); local shown
for _, r in ipairs(Rows()) do if type(r.key) == "number" then shown = shown or r end end
shown.scripts.OnClick(shown); Same(window.panel.note.text, "Tester – Realm", "history panel")
slash(""); Same(window:IsShown(), false, "closes")

-- The route: its numbers, the tab and the world map
local function Shown(list, file)
	local count = 0
	for _, thing in ipairs(list) do if thing.shown and (not file or tostring(thing.file):find(file, 1, true)) then count = count + 1 end end
	return count
end
FarmScoutDB.spots[8] = {}
for i, place in ipairs({ { 20, 20 }, { 60, 20 }, { 60, 80 }, { 20, 80 } }) do
	FarmScoutDB.spots[8][place[1] .. ":" .. place[2]] = { x = place[1], y = place[2], visits = i, kinds = { node = i }, items = {}, last = 1 }
end
FarmScoutDB.fights[8] = { ["40:50"] = { x = 40, y = 50, count = 2 }, ["41:51"] = { x = 41, y = 51, count = 2 }, ["80:80"] = { x = 80, y = 80, count = 1 } }
ns.Changed()
local route = ns.GetRoute(8)
Same(#route.stops, 4, "stops"); Same(math.floor(route.length + 0.5), 4800, "length"); Same(route.visits, 10, "visits at the stops")
Same(#ns.GetEnemyAreas(8), 1, "enemy areas"); Same(math.floor(ns.GetEnemyAreas(8)[1].x * 100), 41, "middle of an area")
slash("route"); local tab = ns.tabs.route
Same(window.panel:IsShown(), false, "no side panel"); Same(tab.title.text, "Map 7", "starts where you are")
tab.next.scripts.OnClick(); Same(tab.title.text, "Map 8", "next zone")
Same(tab.stops.text, "4", "stops shown"); Same(tab.length.text, "4800 yards", "length shown")
Same(Shown(textures, "glow.png"), 1, "red area"); Same(Shown(textures, "switch-knob") >= 8, true, "dots"); Same(Shown(lines) > 20, true, "dashes")
tab.switches[1].scripts.OnClick(tab.switches[1]); ns.Refresh(); Same(Shown(textures, "glow.png"), 0, "enemy areas off")
ns.SetSetting("routeEnemies", true); ns.SetSetting("routeSpots", true); ns.SetSetting("routeSpots", false)
-- Zooming keeps the place under the cursor, and the window grows and shrinks
Same(Shown(textures, "arrow.png") > 0, true, "direction")
tab.mapPane.GetWidth = function() return 474 end; tab.mapPane.GetHeight = function() return 316 end
local width = tab.width; tab.plus.scripts.OnClick(); Same(tab.width, width * 1.5, "zoomed in")
tab.minus.scripts.OnClick(); tab.minus.scripts.OnClick(); Same(tab.width, width, "not smaller than the pane")
UIParent.GetWidth, UIParent.GetHeight = function() return 1920 end, function() return 1080 end
tab.large.scripts.OnClick(); Same(tab.large.text, "Shrink", "enlarged"); Same(math.floor(select(2, tab:GetWindowSize())), 972, "window size")
Same(tab.width > width * 2, true, "larger map"); ns.Open("spots"); ns.Open("route")
tab.large.scripts.OnClick(); Same(tab.width, width, "shrunk")
for i, stop in ipairs(route.stops) do local after = route.stops[i % 4 + 1]; if stop.y < 0.5 and after.y < 0.5 then Same(after.x > stop.x, true, "clockwise") end end
ns.tabs.route.back.scripts.OnClick(); Same(Shown(lines), 0, "no route, no lines")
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
function menu:CreateCheckbox(label, isOn, toggle) choices[label] = { isOn, toggle } end
MenuUtil = { CreateContextMenu = function(owner, build) build(owner, menu) end }
local function Look() watcher.scripts.OnUpdate(watcher, 0.1) end
Look(); Same(Shown(lines) > 20, true, "world map route"); Same(Shown(textures, "glow.png"), 2, "red areas of the tab and the world map")
local pin
for _, frame in ipairs(frames) do if frame.tile then pin = frame end end
pin.scripts.OnEnter(pin); pin.scripts.OnClick(pin)
Same(choices["Show route"][1](), true, "ticked"); choices["Show route"][2](); Same(ns.GetSetting("worldMapRoute"), false, "menu"); Look(); Same(Shown(lines), 0, "world map route off")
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
button.scripts.OnClick(button, "RightButton"); Same(named.FarmScoutOptions:IsShown(), true, "options")
local entry = LibStub("LibDataBroker-1.1"):GetDataObjectByName("FarmScout")
entry.OnTooltipShow(button); entry.OnClick(button, "LeftButton"); Same(window:IsShown(), false, "data broker")
ns.SetSetting("minimapButton", false); Same(button:IsShown(), false, "button turned off")
Same(#LimoUIPages.FarmScout.groups[1].options, 4, "options in LimoUI")
local points = button.points
button:SetParent(UIParent); ns.SetSetting("minimapButton", true)
Same(button.points, points, "left alone while the HUD has the minimap")

-- An empty first start
FarmScoutDB, MarketKeeper = nil, nil; ns = Load()
for _, tab in ipairs({ "session", "spots", "route", "history" }) do ns.Open(tab) end
Same(ns.Money(1234567), "123 |cffffd35ag|r", "gold"); Same(ns.Money(1234), "12 |cffc7c7cfs|r 34 |cffeda55fc|r", "silver")

-- EllesmereUI hands its look over before or after the window is made
local calls = 0
local skin = setmetatable({ GetAccentColor = function() return 0, 1, 0 end }, { __index = function() return function() calls = calls + 1 end end })
local handOver
CreateColor = function() end
EllesmereUI = { RegisterSkin = function(_, f) handOver = f end }
FarmScoutDB = nil; ns = Load(); ns.Open("spots"); handOver(skin)
Same(ns.IsSkinned(), true, "skinned"); Same(calls > 20, true, "painted")
ns.ToggleOptions(); ns.Open("history")
realPrint("All tests passed")
