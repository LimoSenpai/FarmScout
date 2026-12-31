-- The best spots. Single nodes are too small to compare, so a map is divided into areas
-- of 20% of its width and height. Session.lua saves what was looted where, and this file
-- how long the player was where, in finer squares of 10%.
local _, ns = ...

local TICK = 5 -- Seconds between two looks at where the player is
local AWAY = 600 -- After so many seconds elsewhere, coming back is a new visit
local MIN_SECONDS = 180 -- Before that, gold per hour says little

local lastTick

function ns.AreaKey(x, y)
	return math.floor(x * 10) .. ":" .. math.floor(y * 10)
end

local function GetArea(mapID, x, y)
	local areas = ns.db.areas[mapID] or {}
	ns.db.areas[mapID] = areas
	local key = ns.AreaKey(x, y)
	local area = areas[key]
	if not area then
		area = { seconds = 0, visits = 0, money = 0, last = 0 }
		areas[key] = area
	end
	local now = GetServerTime()
	if now - area.last > AWAY then
		area.visits = area.visits + 1
	end
	area.last = now
	return area
end

function ns.CountAreaTime()
	if not ns.IsCounting() then
		lastTick = nil
		return
	end
	local now = GetTime()
	-- Loading screens make the wait longer, but that isn't time spent farming here.
	local elapsed = math.min(now - (lastTick or now), 2 * TICK)
	lastTick = now
	local mapID, x, y = ns.GetPosition()
	if mapID and elapsed > 0 then
		ns.AddZoneTime(mapID, elapsed)
		if x then
			local area = GetArea(mapID, x, y)
			area.seconds = area.seconds + elapsed
		end
	end
end

-- How long the player was in each square of a zone, by the key of the square, and in the
-- whole zone.
function ns.GetZoneSeconds(main)
	local bySquare, all = {}, 0
	ns.EachPart(main, function(mapID, Put)
		for key, area in pairs(ns.db.areas[mapID] or {}) do
			local column, row = key:match("^(%-?%d+):(%-?%d+)$")
			local square = ns.AreaKey(Put((column + 0.5) / 10, (row + 0.5) / 10))
			bySquare[square] = (bySquare[square] or 0) + area.seconds
			all = all + area.seconds
		end
	end)
	return bySquare, all
end

function ns.AddAreaMoney(copper)
	if not ns.IsCounting() then
		return
	end
	local mapID, x, y = ns.GetPosition()
	if x then
		local area = GetArea(mapID, x, y)
		area.money = area.money + copper
	end
end

-- Adds what is saved for the four squares of an area.
local function AddSquares(area, column, row)
	area.seconds, area.visits, area.money = 0, 1, 0
	local squares = ns.db.areas[area.mapID] or {}
	for x = column * 2, column * 2 + 1 do
		for y = row * 2, row * 2 + 1 do
			local square = squares[x .. ":" .. y]
			if square then
				area.seconds = area.seconds + square.seconds
				-- Not added up, as one visit often crosses several squares
				area.visits = math.max(area.visits, square.visits)
				if ns.GetSetting("countMoney") then
					area.money = area.money + square.money
				end
			end
		end
	end
end

-- What was looted of an item in an area. gear: what a vendor pays for the weapons or armor
-- looted there, see ns.AddGearValue.
local function ValueOf(itemID, count, gear)
	local price, source = ns.GetPrice(itemID, itemID)
	if gear and source ~= "market" then
		return gear.copper + math.max(count - gear.count, 0) * (price or 0)
	end
	return (price or 0) * count
end

-- All areas with loot, best first. goldPerHour is nil while too little time was spent
-- there; those come last. x and y are the middle of where the loot was, in percent.
function ns.GetBestAreas()
	local found = {}
	for mapID, spots in pairs(ns.db.spots) do
		local onMap = {}
		for _, spot in pairs(spots) do
			-- Spots are squares of 1%
			local column, row = math.floor(spot.x / 20), math.floor(spot.y / 20)
			local key = column .. ":" .. row
			local area = onMap[key]
			if not area then
				area = { key = mapID .. "/" .. key, mapID = mapID, x = 0, y = 0, weight = 0, counts = {}, gear = {}, last = 0 }
				onMap[key] = area
				AddSquares(area, column, row)
				table.insert(found, area)
			end
			local weight = math.max(spot.visits, 1)
			area.x, area.y = area.x + spot.x * weight, area.y + spot.y * weight
			area.weight = area.weight + weight
			area.last = math.max(area.last, spot.last or 0)
			for itemID, count in pairs(spot.items) do
				area.counts[itemID] = (area.counts[itemID] or 0) + count
			end
			for itemID, gear in pairs(spot.gear or {}) do
				local sum = area.gear[itemID] or { count = 0, copper = 0 }
				area.gear[itemID] = sum
				sum.count, sum.copper = sum.count + gear.count, sum.copper + gear.copper
			end
		end
	end

	for _, area in ipairs(found) do
		area.x = math.floor(area.x / area.weight + 0.5)
		area.y = math.floor(area.y / area.weight + 0.5)
		area.value = area.money
		area.items = {}
		for itemID, count in pairs(area.counts) do
			local value = ValueOf(itemID, count, area.gear[itemID])
			area.value = area.value + value
			table.insert(area.items, { id = itemID, count = count, value = value })
		end
		table.sort(area.items, function(a, b)
			if a.value ~= b.value then
				return a.value > b.value
			end
			return a.id < b.id
		end)
		if area.seconds >= MIN_SECONDS then
			area.goldPerHour = math.floor(area.value * 3600 / area.seconds)
		end
	end
	table.sort(found, function(a, b)
		local rateA, rateB = a.goldPerHour or -1, b.goldPerHour or -1
		if rateA ~= rateB then
			return rateA > rateB
		elseif a.value ~= b.value then
			return a.value > b.value
		end
		return a.key < b.key
	end)
	return found
end

C_Timer.NewTicker(TICK, ns.CountAreaTime)
