-- Farming sessions: what is saved and what it adds up to.
--
-- For the HUD and the tracker window:
--   ns.GetSession()       the running session as a summary, or nil
--   ns.GetHistory()       the finished sessions, newest last; pass one to ns.Summarize
--   ns.GetSpots(mapID)    where loot was gathered on a map, over all sessions
--   ns.OnChange(callback) called after loot, a start, a stop or a changed setting
-- Time passes without a call, so a display of gold per hour also has to refresh itself.
local addonName, ns = ...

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

-- Only time in the game counts. Offline time never gets here.
local function CountTime(session)
	local now = GetTime()
	session.seconds = session.seconds + (now - (countedSince or now))
	countedSince = now
end

function ns.IsRunning()
	return Current() ~= nil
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
		seconds = 0,
		money = 0,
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
	local session = Current()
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
	local session = Current()
	if session then
		session.money = session.money + copper
		ns.Changed()
	end
end

-- A spot is a square of 1% of the map's width and height.
-- isNewVisit is false for more loot from the same corpse or node.
function ns.AddSpot(mapID, x, y, kind, itemID, count, isNewVisit)
	if not Current() then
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
	local hasVendorPrices = false
	for _, item in pairs(session.items) do
		local price, source = item.price, item.source
		if not price then
			price, source = ns.GetPrice(item.id, item.link)
		end
		local total = (price or 0) * item.count
		value = value + total
		hasVendorPrices = hasVendorPrices or source == "vendor"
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

	return {
		character = session.character,
		realm = session.realm,
		class = session.class,
		startedAt = session.startedAt,
		endedAt = session.endedAt,
		seconds = seconds,
		money = money,
		value = value,
		-- The first seconds would give absurd rates, so a session counts as a minute at least.
		goldPerHour = math.floor(value * 3600 / math.max(seconds, 60)),
		items = items,
		hasVendorPrices = hasVendorPrices,
	}
end

function ns.GetSession()
	local session = Current()
	return session and ns.Summarize(session)
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_LOGOUT")
eventFrame:SetScript("OnEvent", function(_, event, ...)
	if event == "ADDON_LOADED" then
		if ... == addonName then
			FarmScoutDB = FarmScoutDB or {}
			local db = FarmScoutDB
			db.settings = db.settings or {}
			db.current = db.current or {} -- The running session per character
			db.history = db.history or {}
			db.spots = db.spots or {} -- Per map
			ns.db = db
			ns.StartSettings()
		end
	elseif event == "PLAYER_LOGIN" then
		me = UnitGUID("player")
		if Current() then
			countedSince = GetTime()
			ns.Print("Your farming session goes on. Stop it with /farmscout stop.")
			ns.Changed()
		end
	elseif event == "PLAYER_LOGOUT" then
		-- Also fires on /reload
		if Current() then
			CountTime(Current())
		end
	end
end)
