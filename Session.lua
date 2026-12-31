-- Farming sessions: what is saved and what it adds up to.
--
-- For the HUD and the tracker window:
--   ns.GetSession()       the running session as a summary, or nil. Its field paused is set
--                         while the session waits: then neither time nor loot counts. It is
--                         "instance" if FarmScout paused it, and true if the player did
--   ns.GetHistory()       the finished sessions, newest last; pass one to ns.Summarize
--   ns.GetSpots(mapID)    where loot was gathered on a map, over all sessions
--   ns.OnChange(callback) called after loot, a start, a pause, a stop or a changed setting
-- Time passes without a call, so a display of gold per hour also has to refresh itself.
local addonName, ns = ...

local MAX_GATHERS = 2000 -- Per map. The oldest go first

local callbacks = {}
local me -- The GUID of this character
local countedSince -- GetTime() up to which the running session's seconds are saved

function ns.Print(message)
	print("|cff40c7ebFarmScout|r: " .. message)
end

function ns.OnChange(callback)
	table.insert(callbacks, callback)
end

function ns.Changed()
	for _, callback in ipairs(callbacks) do
		callback()
	end
end

local function Current()
	return me and ns.db.current[me]
end

-- The session that time and loot count for now: none while it is paused.
local function Counting()
	local session = Current()
	return session and not session.paused and session or nil
end

-- Only time in the game counts. Offline time never gets here.
local function CountTime(session)
	if session.paused then
		return
	end
	local now = GetTime()
	session.seconds = session.seconds + (now - (countedSince or now))
	countedSince = now
end

function ns.IsRunning()
	return Current() ~= nil
end

function ns.IsCounting()
	return Counting() ~= nil
end

-- reason: true or "instance", see the top. Nil lets the session go on.
local function SetPaused(session, reason)
	CountTime(session)
	session.paused = reason
	countedSince = not reason and GetTime() or nil
	ns.Changed()
end

-- Pauses the running session, or lets it go on.
function ns.TogglePause()
	local session = Current()
	if not session then
		return
	end
	SetPaused(session, not session.paused or nil)
end

-- In instances the game can hide loot from addons, and then only the time would count. So
-- the session waits there. The player can let it go on inside, and what they paused
-- themselves stays paused when they leave.
local function CheckInstance()
	local session = Current()
	if not session then
		return
	end
	local isInside = IsInInstance() and true or false
	local wasInside = session.isInside or false
	session.isInside = isInside
	if isInside and not wasInside and not session.paused and ns.GetSetting("pauseInInstance") then
		SetPaused(session, "instance")
		ns.Print("Your session is paused while you are in here. To count this too, click Resume in the window.")
	elseif not isInside and session.paused == "instance" then
		SetPaused(session, nil)
		ns.Print("Your session goes on.")
	end
end

-- After the option was turned off
function ns.UpdateInstancePause()
	local session = Current()
	if session and session.paused == "instance" and not ns.GetSetting("pauseInInstance") then
		SetPaused(session, nil)
	end
end

function ns.StartSession()
	if not me or Current() then
		return false
	end
	local _, class = UnitClass("player")
	ns.db.current[me] = {
		character = UnitName("player"),
		realm = GetRealmName(),
		class = class,
		startedAt = GetServerTime(),
		isInside = IsInInstance() and true or false, -- In an instance
		seconds = 0,
		money = 0,
		zones = {}, -- Seconds per map
		items = {}, -- By item: id, link, count, and once finished price and source
	}
	countedSince = GetTime()
	ns.Changed()
	return true
end

-- Returns the finished session, and whether it was kept. An empty one isn't.
function ns.StopSession()
	local session = Current()
	if not session then
		return nil
	end
	CountTime(session)
	session.paused, session.isInside = nil, nil
	session.endedAt = GetServerTime()
	-- Later price changes must not rewrite what an old session was worth.
	for _, item in pairs(session.items) do
		item.price, item.source = ns.GetPrice(item.id, item.link)
	end
	ns.db.current[me] = nil
	countedSince = nil

	local isKept = session.money > 0 or next(session.items) ~= nil
	if isKept then
		local history = ns.db.history
		table.insert(history, session)
		while #history > ns.GetSetting("historySize") do
			table.remove(history, 1)
		end
	end
	ns.Changed()
	return session, isKept
end

function ns.AddItem(key, itemID, link, count)
	local session = Counting()
	if not session then
		return
	end
	local item = session.items[key]
	if not item then
		item = { id = itemID, link = link, count = 0 }
		session.items[key] = item
	end
	item.count = item.count + count
	ns.Changed()
end

function ns.AddMoney(copper)
	local session = Counting()
	if session then
		session.money = session.money + copper
		ns.Changed()
	end
end

-- Time spent on a map, so that a session can name its zone.
function ns.AddZoneTime(mapID, seconds)
	local session = Counting()
	if session then
		-- Sessions from before 0.2 have no zones
		session.zones = session.zones or {}
		session.zones[mapID] = (session.zones[mapID] or 0) + seconds
	end
end

-- A spot is a square of 1% of the map's width and height.
-- isNewVisit is false for more loot from the same corpse or node. Returns the spot.
function ns.AddSpot(mapID, x, y, kind, itemID, count, isNewVisit)
	if not Counting() then
		return
	end
	local spots = ns.db.spots[mapID] or {}
	ns.db.spots[mapID] = spots
	local column, row = math.floor(x * 100), math.floor(y * 100)
	local key = column .. ":" .. row
	local spot = spots[key]
	if not spot then
		spot = { x = column, y = row, visits = 0, kinds = {}, items = {} }
		spots[key] = spot
	end
	if isNewVisit then
		spot.visits = spot.visits + 1
		spot.kinds[kind] = (spot.kinds[kind] or 0) + 1
	end
	spot.last = GetServerTime()
	if itemID then
		spot.items[itemID] = (spot.items[itemID] or 0) + count
	end
	return spot
end

-- Weapons and armor with the same ID can be worth more or less, and a spot only keeps IDs.
-- So it also saves what a vendor pays for the ones that were looted. Spots from before 1.3.0
-- don't have this.
function ns.AddGearValue(spot, itemID, link, count)
	-- The game may still have to load it
	Item:CreateFromItemLink(link):ContinueOnItemLoad(function()
		local price = select(11, C_Item.GetItemInfo(link))
		if not price then
			return
		end
		spot.gear = spot.gear or {}
		local gear = spot.gear[itemID] or { count = 0, copper = 0 }
		spot.gear[itemID] = gear
		gear.count, gear.copper = gear.count + count, gear.copper + price * count
	end)
end

-- One line for every herb or ore gathered, to find out later how soon they come back.
-- It stays on the player's computer, unless they share it (Share.lua). x and y go from 0 to 1000. node is the game's number
-- for this sort of herb or ore, and shard for the copy of the zone that the player was in.
function ns.AddGather(mapID, x, y, kind, time, node, shard)
	if not Counting() then
		return
	end
	local gathers = ns.db.gathers[mapID] or {}
	ns.db.gathers[mapID] = gathers
	table.insert(gathers, {
		time = time,
		x = math.floor(x * 1000),
		y = math.floor(y * 1000),
		kind = kind,
		node = node,
		shard = shard,
	})
	if #gathers > MAX_GATHERS then
		table.remove(gathers, 1)
	end
end

function ns.GetSpots(mapID)
	return ns.db.spots[mapID] or {}
end

function ns.GetHistory()
	return ns.db.history
end

-- Adds a session up. The items are sorted by value, highest first.
function ns.Summarize(session)
	local seconds = session.seconds
	if session == Current() and countedSince then
		seconds = seconds + (GetTime() - countedSince)
	end

	local money = ns.GetSetting("countMoney") and session.money or 0
	local value = money
	local items = {}
	local hasVendorPrices, hasMarketPrices = false, false
	local knowledge = 0
	for _, item in pairs(session.items) do
		local price, source = item.price, item.source
		if not price then
			price, source = ns.GetPrice(item.id, item.link)
		end
		local total = (price or 0) * item.count
		value = value + total
		hasVendorPrices = hasVendorPrices or source == "vendor"
		hasMarketPrices = hasMarketPrices or source == "market"
		if ns.IsKnowledgeItem(item.id, item.link) then
			knowledge = knowledge + item.count
		end
		table.insert(items, {
			id = item.id,
			link = item.link,
			count = item.count,
			price = price,
			source = source,
			value = total,
		})
	end
	table.sort(items, function(a, b)
		if a.value ~= b.value then
			return a.value > b.value
		end
		return a.link < b.link
	end)

	local mapID, longest = nil, 0
	for zone, time in pairs(session.zones or {}) do
		if time > longest then
			mapID, longest = zone, time
		end
	end

	return {
		character = session.character,
		realm = session.realm,
		class = session.class,
		startedAt = session.startedAt,
		endedAt = session.endedAt,
		paused = session.paused,
		mapID = mapID, -- Where most of the time was spent
		seconds = seconds,
		money = money,
		value = value,
		-- The first seconds would give absurd rates, so a session counts as a minute at least.
		goldPerHour = math.floor(value * 3600 / math.max(seconds, 60)),
		items = items,
		knowledge = knowledge, -- How many items that teach profession knowledge
		hasVendorPrices = hasVendorPrices,
		hasMarketPrices = hasMarketPrices,
	}
end

function ns.GetSession()
	local session = Current()
	return session and ns.Summarize(session)
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_LOGOUT")
eventFrame:SetScript("OnEvent", function(_, event, ...)
	if event == "ADDON_LOADED" then
		if ... == addonName then
			local isNew = FarmScoutDB == nil
			FarmScoutDB = FarmScoutDB or {}
			local db = FarmScoutDB
			db.settings = db.settings or {}
			db.current = db.current or {} -- The running session per character
			db.history = db.history or {}
			db.spots = db.spots or {} -- Per map
			db.gathers = db.gathers or {} -- Per map, see ns.AddGather
			db.sharedUntil = db.sharedUntil or 0 -- Gathers up to this time were sent, see Share.lua
			db.looted = db.looted or {} -- Per character, see Warbank.lua
			db.takeOut = db.takeOut or {} -- Per profession, see Warbank.lua
			db.areas = db.areas or {} -- Per map, see Areas.lua
			db.combat = db.combat or {} -- Per map, see Fights.lua. Before 1.0.0 it was db.fights,
			-- which also counted the enemies that spawn from herbs and ore
			db.minimapAngle = db.minimapAngle or 215 -- Degrees, counterclockwise from the right
			ns.db = db
			ns.StartSettings()
			if isNew then
				ns.SkipNews()
			end
			ns.StartOptions()
			ns.StartSkin()
			ns.CreateMinimapButton()
		ns.CreateBroker()
		end
	elseif event == "PLAYER_LOGIN" then
		me = UnitGUID("player")
		ns.AnnounceNews()
		if Current() then
			if Current().paused == "instance" then
				if IsInInstance() then
					ns.Print("Your farming session is paused while you are in here. Open it with /farmscout.")
				end -- Otherwise it goes on in a moment, see CheckInstance
			elseif Current().paused then
				ns.Print("Your farming session is paused. Open it with /farmscout.")
			else
				countedSince = GetTime()
				ns.Print("Your farming session goes on. Open it with /farmscout.")
			end
			ns.Changed()
		end
	elseif event == "PLAYER_ENTERING_WORLD" then
		CheckInstance()
	elseif event == "PLAYER_LOGOUT" then
		-- Also fires on /reload
		if Current() then
			CountTime(Current())
		end
	end
end)
