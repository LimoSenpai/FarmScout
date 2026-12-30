-- The route between the places where you gathered: which ones, in what order,
-- and where its dashes are on a map that is centered on the player. The same for
-- the trail behind the player.
local _, ns = ...

local MAX_STOPS = 60 -- The most visited places of a map
local MIN_STOPS = 3 -- Fewer don't make a round
local SAME_PLACE = 1.5 -- In percent of the map. You rarely stand on the same spot twice
local DASH, GAP = 8, 7
local MAX_DASHES = 250

-- Places closer together than SAME_PLACE count as one. Returns them in yards.
local function PickStops(spots, width, height)
	local places = {}
	for _, spot in pairs(spots) do
		if (spot.kinds.node or 0) > 0 then
			table.insert(places, spot)
		end
	end
	table.sort(places, function(a, b)
		if a.kinds.node ~= b.kinds.node then
			return a.kinds.node > b.kinds.node
		elseif a.x ~= b.x then
			return a.x < b.x
		end
		return a.y < b.y
	end)

	local stops, picked = {}, {}
	for _, spot in ipairs(places) do
		local isNew = true
		for _, other in ipairs(picked) do
			if (spot.x - other.x) ^ 2 + (spot.y - other.y) ^ 2 < SAME_PLACE ^ 2 then
				isNew = false
				break
			end
		end
		if isNew then
			table.insert(picked, spot)
			-- A spot is a square of 1%, so its middle is half a percent further.
			table.insert(stops, {
				x = (spot.x + 0.5) / 100 * width,
				y = (spot.y + 0.5) / 100 * height,
			})
			if #stops == MAX_STOPS then
				break
			end
		end
	end
	return stops
end

local function Distance(a, b)
	return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end

-- Always on to the nearest stop, then untangled: where two legs cross, turning
-- around the part between them makes the round shorter.
local function Order(stops)
	local route = { table.remove(stops, 1) }
	while #stops > 0 do
		local nearest, nearestDistance
		for index, stop in ipairs(stops) do
			local distance = Distance(route[#route], stop)
			if not nearest or distance < nearestDistance then
				nearest, nearestDistance = index, distance
			end
		end
		table.insert(route, table.remove(stops, nearest))
	end

	local count = #route
	local isBetter = true
	local rounds = 0
	while isBetter and rounds < 20 do
		isBetter = false
		rounds = rounds + 1
		for i = 1, count - 2 do
			-- The leg after the last stop leads back to the first.
			for j = i + 2, i == 1 and count - 1 or count do
				local a, b, c, d = route[i], route[i + 1], route[j], route[j % count + 1]
				if Distance(a, c) + Distance(b, d) < Distance(a, b) + Distance(c, d) - 0.01 then
					local low, high = i + 1, j
					while low < high do
						route[low], route[high] = route[high], route[low]
						low, high = low + 1, high - 1
					end
					isBetter = true
				end
			end
		end
	end
	return route
end

-- Returns the stops of the round in order, in yards from the map's top left
-- corner, or nil while there are too few.
function ns.BuildRoute(spots, width, height)
	local stops = PickStops(spots, width, height)
	if #stops < MIN_STOPS then
		return nil
	end
	return Order(stops)
end

-- The part of a leg inside the square from -half to half, as two fractions of its length.
local function Clip(x1, y1, x2, y2, half)
	local from, to = 0, 1
	local function Cut(start, change)
		if change == 0 then
			return start >= -half and start <= half
		end
		local a, b = (-half - start) / change, (half - start) / change
		if a > b then
			a, b = b, a
		end
		from, to = math.max(from, a), math.min(to, b)
		return from < to
	end
	if Cut(x1, x2 - x1) and Cut(y1, y2 - y1) then
		return from, to
	end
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
