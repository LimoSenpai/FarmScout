-- The route through the areas where gathering paid off most: which ones, in what order,
-- and where its dashes are on a map that is centered on the player. The same for
-- the trail behind the player.
local _, ns = ...

-- A picked herb or ore often seems to come back at another spot nearby. So the route goes
-- through areas and not to single spots. Nodes show on the minimap from about 90 yards or
-- more, so from the middle of an area you see nearly all of it.
local AREA_RADIUS = 100 -- In yards
local MIN_GAP = 250 -- Between two stops, in yards. Of areas closer together only the richest is a stop
local MAX_STOPS = 20
local MIN_STOPS = 3 -- Fewer don't make a round
local MIN_SHARE = 0.25 -- Areas worth less than this part of the middle one are left out
-- Every area counts as if the player had been there for so long before, and had found nothing,
-- or as much as its known places promise. So one lucky find says little, and the player's own
-- finds say more the longer they farm there.
local EXTRA_SECONDS = 180
local BEGINNINGS = 3 -- More of them find a slightly shorter round, but take longer
local DASH, GAP = 8, 7
local MAX_DASHES = 250
local ARROW_ROOM = 24 -- Shorter legs have no space for an arrow
local ARROW_EVERY = 120 -- On long legs
local ARROW_EDGE = 8 -- An arrow doesn't stick out of the map

local waiting = {} -- True for items the game is still loading, false once it has answered
local isUpdating = false

-- "herb", "ore" or nil. Chests are nodes to the game too, but have neither.
function ns.GetGatherKind(itemID)
	local _, _, _, _, _, class, subclass = C_Item.GetItemInfoInstant(itemID)
	if class == Enum.ItemClass.Tradegoods then
		return subclass == 9 and "herb" or subclass == 7 and "ore" or nil
	end
end

-- Where herbs or ore were gathered in a zone: x and y in yards from its top left corner,
-- the number of visits and the value of the herbs and ore. Also the places that are known
-- from elsewhere, with known = 1. wanted is "herb", "ore" or "both".
function ns.GetGatherPlaces(mapID, width, height, wanted)
	local places = {}
	ns.EachSpot(mapID, function(spot, x, y)
		if (spot.kinds.node or 0) > 0 then
			local value = 0
			for itemID, count in pairs(spot.items) do
				local kind = ns.GetGatherKind(itemID)
				if kind and (wanted == "both" or wanted == kind) then
					local price = ns.GetPrice(itemID, itemID)
					if not price and waiting[itemID] == nil then
						waiting[itemID] = true
					end
					-- Something without a price still counts a little
					value = value + math.max(price or 0, 1) * count
				end
			end
			if value > 0 then
				table.insert(places, {
					x = x * width,
					y = y * height,
					visits = spot.kinds.node,
					value = value,
					known = 0,
				})
			end
		end
	end)
	for _, list in ipairs(ns.GetKnownPlaces(mapID, wanted)) do
		for _, place in ipairs(list) do
			table.insert(places, {
				x = place.x * width,
				y = place.y * height,
				visits = 0,
				value = 0,
				known = 1,
			})
		end
	end
	return places
end

local function Richer(a, b)
	if a.score ~= b.score then
		return a.score > b.score
	elseif a.x ~= b.x then
		return a.x < b.x
	end
	return a.y < b.y
end

-- Puts places near each other together, beginning where the most is.
local function GroupPlaces(places)
	-- A known place weighs as much as a usual one of the player's own.
	local total, count = 0, 0
	for _, place in ipairs(places) do
		if place.value > 0 then
			total, count = total + place.value, count + 1
		end
	end
	local usual = count > 0 and total / count or 1
	for _, place in ipairs(places) do
		place.weight = place.value / usual + place.known
	end

	local squares = {} -- To look only at places nearby
	local function Square(x, y)
		local key = x .. ":" .. y
		squares[key] = squares[key] or {}
		return squares[key]
	end
	local function EachNear(place, callback)
		local column, row = math.floor(place.x / AREA_RADIUS), math.floor(place.y / AREA_RADIUS)
		for x = column - 1, column + 1 do
			for y = row - 1, row + 1 do
				for _, other in ipairs(squares[x .. ":" .. y] or {}) do
					if (place.x - other.x) ^ 2 + (place.y - other.y) ^ 2 <= AREA_RADIUS ^ 2 then
						callback(other)
					end
				end
			end
		end
	end
	for _, place in ipairs(places) do
		table.insert(Square(math.floor(place.x / AREA_RADIUS), math.floor(place.y / AREA_RADIUS)), place)
	end
	for _, place in ipairs(places) do
		place.score = 0
		EachNear(place, function(other)
			place.score = place.score + other.weight
		end)
	end
	table.sort(places, Richer)

	local areas, isTaken = {}, {}
	for _, place in ipairs(places) do
		if not isTaken[place] then
			local area = { x = 0, y = 0, visits = 0, value = 0, known = 0, weight = 0 }
			EachNear(place, function(other)
				if not isTaken[other] then
					isTaken[other] = true
					area.x, area.y = area.x + other.x * other.weight, area.y + other.y * other.weight
					area.visits, area.value = area.visits + other.visits, area.value + other.value
					area.known, area.weight = area.known + other.known, area.weight + other.weight
				end
			end)
			area.x, area.y = area.x / area.weight, area.y / area.weight
			table.insert(areas, area)
		end
	end
	return areas
end

-- Leaves out every area too close to a richer one, which gets its visits. Richest first.
local function JoinNear(areas)
	local kept = {}
	for _, area in ipairs(areas) do
		local near
		for _, other in ipairs(kept) do
			if (area.x - other.x) ^ 2 + (area.y - other.y) ^ 2 < MIN_GAP ^ 2 then
				near = other
				break
			end
		end
		if near then
			near.visits, near.known = near.visits + area.visits, near.known + area.known
		elseif #kept < MAX_STOPS then
			table.insert(kept, area)
		end
	end
	return kept
end

-- The richest areas. What counts is the value for the time spent there, not the value
-- alone, or the route would only repeat where the player goes most.
local function PickStops(places, getSeconds, mapSeconds)
	local areas = GroupPlaces(places)
	local value, known, withKnown = 0, 0, 0
	for _, area in ipairs(areas) do
		value, known = value + area.value, known + area.known
		withKnown = withKnown + (area.known > 0 and 1 or 0)
	end
	-- An area with the usual number of known places promises what the player usually gets
	-- per second on this map. Where they never gathered, only the number of places counts.
	local perSecond = value > 0 and value / (mapSeconds + EXTRA_SECONDS) or 1
	local usual = withKnown > 0 and known / withKnown or 1
	for _, area in ipairs(areas) do
		local promised = perSecond * EXTRA_SECONDS * area.known / usual
		area.score = (area.value + promised) / (getSeconds(area.x, area.y) + EXTRA_SECONDS)
	end
	table.sort(areas, Richer)
	areas = JoinNear(areas)
	local middle = areas[math.ceil(#areas / 2)]
	while #areas > MIN_STOPS and areas[#areas].score < middle.score * MIN_SHARE do
		table.remove(areas)
	end
	for _, area in ipairs(areas) do
		area.strength = area.score / areas[1].score
	end
	return areas
end

local function Distance(a, b)
	return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end

-- Always on to the nearest stop, beginning with the given one.
local function NearestFirst(distances, count, start)
	local route, isUsed = { start }, { [start] = true }
	for place = 2, count do
		local from, nearest = distances[route[place - 1]], nil
		for stop = 1, count do
			if not isUsed[stop] and (not nearest or from[stop] < from[nearest]) then
				nearest = stop
			end
		end
		route[place] = nearest
		isUsed[nearest] = true
	end
	return route
end

-- Where two legs cross, turning around the part between them makes the round shorter.
local function Untangle(route, distances, count)
	local isBetter = false
	for i = 1, count - 2 do
		-- The leg after the last stop leads back to the first.
		for j = i + 2, i == 1 and count - 1 or count do
			local a, b, c, d = route[i], route[i + 1], route[j], route[j % count + 1]
			if distances[a][c] + distances[b][d] < distances[a][b] + distances[c][d] - 0.01 then
				local low, high = i + 1, j
				while low < high do
					route[low], route[high] = route[high], route[low]
					low, high = low + 1, high - 1
				end
				isBetter = true
			end
		end
	end
	return isBetter
end

-- Moves one to three stops in a row to another leg, where they are less of a detour.
local function MoveStops(route, distances, count)
	local isBetter = false
	for size = 1, math.min(3, count - 3) do
		for i = 1, count do
			local first, last = route[i], route[(i + size - 2) % count + 1]
			local before, after = route[(i - 2) % count + 1], route[(i + size - 1) % count + 1]
			local saved = distances[before][first] + distances[last][after] - distances[before][after]
			for step = size, count - 2 do
				local a, b = route[(i + step - 1) % count + 1], route[(i + step) % count + 1]
				local straight = distances[a][first] + distances[last][b]
				local turned = distances[a][last] + distances[first][b]
				if math.min(straight, turned) - distances[a][b] < saved - 0.01 then
					local new = {}
					for k = size, step do
						table.insert(new, route[(i + k - 1) % count + 1])
					end
					for k = 0, size - 1 do
						local from = turned < straight and size - 1 - k or k
						table.insert(new, route[(i + from - 1) % count + 1])
					end
					for k = step + 1, count - 1 do
						table.insert(new, route[(i + k - 1) % count + 1])
					end
					for k = 1, count do
						route[k] = new[k]
					end
					isBetter = true
					break
				end
			end
		end
	end
	return isBetter
end

-- A short round through all stops. Tries a few beginnings, as each ends up different.
local function Order(stops)
	local count, distances = #stops, {}
	for i, stop in ipairs(stops) do
		distances[i] = {}
		for j, other in ipairs(stops) do
			distances[i][j] = Distance(stop, other)
		end
	end

	local best, bestLength
	for try = 1, math.min(BEGINNINGS, count) do
		local route = NearestFirst(distances, count, math.floor((try - 1) * count / BEGINNINGS) + 1)
		local rounds = 0
		while rounds < 100 and (Untangle(route, distances, count) or MoveStops(route, distances, count)) do
			rounds = rounds + 1
		end
		local length = 0
		for i = 1, count do
			length = length + distances[route[i]][route[i % count + 1]]
		end
		if not best or length < bestLength - 0.01 then
			best, bestLength = route, length
		end
	end

	-- Always clockwise, so that the direction doesn't change with every new place
	local turn, ordered = 0, {}
	for i = 1, count do
		local a, b = stops[best[i]], stops[best[i % count + 1]]
		turn = turn + a.x * b.y - b.x * a.y
	end
	for i, stop in ipairs(best) do
		ordered[turn < 0 and count + 1 - i or i] = stops[stop]
	end
	return ordered
end

-- Returns the stops of the round in order, clockwise, or nil while there are too few.
-- Each has x and y in yards from the map's top left corner, visits, and strength: how rich
-- it is compared with the richest, up to 1. getSeconds(x, y) says how long the player was
-- there, and mapSeconds how long on the whole map.
function ns.BuildRoute(places, getSeconds, mapSeconds)
	local stops = PickStops(places, getSeconds, mapSeconds)
	if #stops < MIN_STOPS then
		return nil
	end
	return Order(stops)
end

-- The same for what is saved of a zone, and what the player wants to gather.
function ns.BuildMapRoute(mapID, width, height)
	local seconds, all = ns.GetZoneSeconds(mapID)
	return ns.BuildRoute(ns.GetGatherPlaces(mapID, width, height, ns.GetSetting("routeKind")), function(x, y)
		return seconds[ns.AreaKey(x / width, y / height)] or 0
	end, all)
end

-- The part of a leg inside a rectangle, as two fractions of its length.
function ns.ClipLeg(x1, y1, x2, y2, left, right, low, high)
	local from, to = 0, 1
	local function Cut(start, change, least, most)
		if change == 0 then
			return start >= least and start <= most
		end
		local a, b = (least - start) / change, (most - start) / change
		if a > b then
			a, b = b, a
		end
		from, to = math.max(from, a), math.min(to, b)
		return from < to
	end
	if Cut(x1, x2 - x1, left, right) and Cut(y1, y2 - y1, low, high) then
		return from, to
	end
end

local function Clip(x1, y1, x2, y2, half)
	return ns.ClipLeg(x1, y1, x2, y2, -half, half, -half, half)
end

-- Turns places in yards into pixels from the center, where the player is.
local function Projector(x, y, facing, pixelsPerYard)
	local cos, sin = math.cos(facing), math.sin(facing)
	return function(place)
		local east, north = (place.x - x) * pixelsPerYard, (y - place.y) * pixelsPerYard
		return east * cos + north * sin, north * cos - east * sin
	end
end

-- Calls draw(x1, y1, x2, y2, index) for every step of the trail in view, where the step
-- goes from point index to the next. Takes the same as ns.EachDash. A point with isStart
-- isn't connected to the one before it.
function ns.EachStep(trail, x, y, facing, pixelsPerYard, half, draw)
	local Project = Projector(x, y, facing, pixelsPerYard)
	local x1, y1
	for index, point in ipairs(trail) do
		local x2, y2 = Project(point)
		if x1 and not point.isStart then
			local from, to = Clip(x1, y1, x2, y2, half)
			if from then
				draw(x1 + (x2 - x1) * from, y1 + (y2 - y1) * from,
					x1 + (x2 - x1) * to, y1 + (y2 - y1) * to, index - 1)
			end
		end
		x1, y1 = x2, y2
	end
end

-- Calls draw(x, y, area) for each of the areas, with its place in pixels from the center and
-- y going up. The areas have x and y in yards. Takes the same as ns.EachDash.
function ns.EachArea(areas, x, y, facing, pixelsPerYard, half, draw)
	local Project = Projector(x, y, facing, pixelsPerYard)
	for _, area in ipairs(areas) do
		local atX, atY = Project(area)
		local reach = half + area.size / 2 * pixelsPerYard
		if math.abs(atX) < reach and math.abs(atY) < reach then
			draw(atX, atY, area)
		end
	end
end

-- Calls draw(x1, y1, x2, y2) for every dash in view, in pixels from the center,
-- with y going up. x and y are the player's place in yards. facing is 0 for north
-- and grows counterclockwise, as the game counts it; it is 0 on a map that doesn't turn.
function ns.EachDash(route, x, y, facing, pixelsPerYard, half, draw)
	local Project = Projector(x, y, facing, pixelsPerYard)
	local dashes = 0
	for index, stop in ipairs(route) do
		local x1, y1 = Project(stop)
		local x2, y2 = Project(route[index % #route + 1])
		local from, to = Clip(x1, y1, x2, y2, half)
		local length = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
		if from and length > 0 then
			from, to = from * length, to * length
			local alongX, alongY = (x2 - x1) / length, (y2 - y1) / length
			-- Counted from the stop, so that the dashes stay in place while you move.
			local dash = math.floor(from / (DASH + GAP)) * (DASH + GAP)
			while dash < to do
				local a, b = math.max(dash, from), math.min(dash + DASH, to)
				if b > a then
					dashes = dashes + 1
					if dashes > MAX_DASHES then
						return
					end
					draw(x1 + alongX * a, y1 + alongY * a, x1 + alongX * b, y1 + alongY * b)
				end
				dash = dash + DASH + GAP
			end
		end
	end
end

-- Calls draw(x, y, alongX, alongY) for every arrow in view: its place in pixels from the
-- center and its direction, with y going up. Takes the same as ns.EachDash.
function ns.EachArrow(route, x, y, facing, pixelsPerYard, half, draw)
	local Project = Projector(x, y, facing, pixelsPerYard)
	local edge = half - ARROW_EDGE
	for index, stop in ipairs(route) do
		local x1, y1 = Project(stop)
		local x2, y2 = Project(route[index % #route + 1])
		local length = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
		if length >= ARROW_ROOM then
			local count = math.max(1, math.floor(length / ARROW_EVERY))
			for number = 1, count do
				local part = (number - 0.5) / count
				local atX, atY = x1 + (x2 - x1) * part, y1 + (y2 - y1) * part
				if math.abs(atX) <= edge and math.abs(atY) <= edge then
					draw(atX, atY, (x2 - x1) / length, (y2 - y1) / length)
				end
			end
		end
	end
end

-- The game loads items a moment after they are first asked for. Then the prices are known.
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
eventFrame:SetScript("OnEvent", function(_, _, itemID)
	if not waiting[itemID] then
		return
	end
	waiting[itemID] = false
	if not isUpdating then
		isUpdating = true
		C_Timer.After(1, function() -- Several items arrive together
			isUpdating = false
			ns.Changed()
		end)
	end
end)
