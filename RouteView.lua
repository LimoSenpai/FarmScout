-- Draws the route of a map, the spots and the enemy areas over a picture of that map.
-- The Route tab and the world map both use it.
local _, ns = ...

local DASH, GAP, MAX_DASHES = 8, 6, 400
local ARROW_ROOM = 24 -- Shorter legs have no space for an arrow between their stops
local ARROW_GAP = 45 -- From one arrow to the next, at least
local ARROW_EVERY = 120 -- On long legs
local FIGHT_GROUP = 5 -- Fights within squares of 5% of the map belong together
local MIN_FIGHTS = 2 -- One fight says nothing about an area
local SECONDS_PER_FIGHT = 20 -- So long in combat weighs as much as one more fight
local FULL_HEAT = 10 -- The least it takes for the last color
local HEAT = { { 1, 0.85, 0.1 }, { 1, 0.45, 0.05 }, { 1, 0.08, 0.08 } } -- Yellow, orange, red

local routes, totals = {}, {} -- By zone, until something changes

ns.OnChange(function()
	routes, totals = {}, {}
end)

-- The round of the zone that a map belongs to: stops with x and y from 0 to 1, visits and strength, its length in
-- yards, and the visits of all stops. Nil while there are too few areas.
function ns.GetRoute(anyMap)
	local mapID = ns.GetMainMap(anyMap)
	if routes[mapID] ~= nil then
		return routes[mapID] or nil
	end
	routes[mapID] = false
	local width, height = C_Map.GetMapWorldSize(mapID)
	if not width or width <= 0 or height <= 0 then
		return nil
	end
	local places = ns.BuildMapRoute(mapID, width, height)
	if not places then
		return nil
	end
	local route = { stops = {}, length = 0, visits = 0 }
	for i, place in ipairs(places) do
		route.stops[i] = { x = place.x / width, y = place.y / height, visits = place.visits, strength = place.strength }
		route.visits = route.visits + place.visits
		local after = places[i % #places + 1]
		route.length = route.length + math.sqrt((after.x - place.x) ^ 2 + (after.y - place.y) ^ 2)
	end
	routes[mapID] = route
	return route
end

-- What the route of a zone is chosen from, for the kind the player wants: how often they gathered
-- in the whole zone, and the number of places known from another addon.
function ns.GetGatherTotals(mapID)
	local total = totals[mapID]
	if not total then
		total = { visits = 0, known = 0 }
		totals[mapID] = total
		for _, place in ipairs(ns.GetGatherPlaces(mapID, 1, 1, ns.GetSetting("routeKind"))) do
			total.visits, total.known = total.visits + place.visits, total.known + place.known
		end
	end
	return total
end

-- Where the player often fights in a zone: x and y from 0 to 1, and strength up to 1, which grows
-- with the number of fights and the time in combat. size is how wide the color is, as a part
-- of the width of the zone.
function ns.GetEnemyAreas(main)
	local groups, areas, most = {}, {}, FULL_HEAT
	ns.EachPart(main, function(mapID, Put)
		for _, fight in pairs(ns.GetFights(mapID)) do
			local x, y = Put((fight.x + 0.5) / 100, (fight.y + 0.5) / 100)
			local key = math.floor(x * 100 / FIGHT_GROUP) .. ":" .. math.floor(y * 100 / FIGHT_GROUP)
			local group = groups[key]
			if not group then
				group = { x = 0, y = 0, count = 0, heat = 0 }
				groups[key] = group
			end
			group.x, group.y = group.x + x * fight.count, group.y + y * fight.count
			group.count = group.count + fight.count
			group.heat = group.heat + fight.count + fight.seconds / SECONDS_PER_FIGHT
			most = math.max(most, group.heat)
		end
	end)
	for _, group in pairs(groups) do
		if group.count >= MIN_FIGHTS then
			local strength = group.heat / most
			table.insert(areas, {
				x = group.x / group.count,
				y = group.y / group.count,
				strength = strength,
				size = 0.09 + 0.05 * strength,
			})
		end
	end
	return areas
end

-- The color for a strength from 0 to 1: yellow, over orange, to red.
function ns.HeatColor(strength)
	local place = math.min(math.max(strength, 0), 1) * (#HEAT - 1)
	local index = math.min(math.floor(place) + 1, #HEAT - 1)
	local from, to, part = HEAT[index], HEAT[index + 1], place - (index - 1)
	return from[1] + (to[1] - from[1]) * part, from[2] + (to[2] - from[2]) * part, from[3] + (to[3] - from[3]) * part
end

-- Things to draw with. They are used again, as the game can't delete them.
local function Pool(create)
	local pool, used = {}, 0
	return {
		Take = function()
			used = used + 1
			pool[used] = pool[used] or create()
			pool[used]:Show()
			return pool[used]
		end,
		Clear = function()
			for i = 1, used do
				pool[i]:Hide()
			end
			used = 0
		end,
	}
end

function ns.CreateRouteView(parent)
	local view = CreateFrame("Frame", nil, parent)
	view:EnableMouse(false)

	local glows = Pool(function()
		local glow = view:CreateTexture(nil, "ARTWORK", nil, 1)
		glow:SetTexture(ns.MEDIA .. "glow.png")
		return glow
	end)
	local function Lines(layer, thickness)
		return Pool(function()
			local line = view:CreateLine(nil, "ARTWORK", nil, layer)
			line:SetThickness(thickness)
			return line
		end)
	end
	local shadows, dashes = Lines(2, 4), Lines(3, 2)
	local function Pictures(layer, file)
		return Pool(function()
			local dot = view:CreateTexture(nil, "OVERLAY", nil, layer)
			dot:SetTexture(ns.MEDIA .. file)
			return dot
		end)
	end
	local rims, dots = Pictures(1, "switch-knob.png"), Pictures(2, "switch-knob.png")
	local arrowRims, arrows = Pictures(3, "arrow.png"), Pictures(4, "arrow.png")
	local pools = { glows, shadows, dashes, rims, dots, arrowRims, arrows }

	local function DrawDot(x, y, size, r, g, b)
		for i, pool in ipairs({ rims, dots }) do
			local dot = pool.Take()
			dot:ClearAllPoints()
			dot:SetPoint("CENTER", view, "TOPLEFT", x, -y)
			if i == 1 then
				dot:SetSize(size + 3, size + 3)
				dot:SetVertexColor(0, 0, 0, 0.8)
			else
				dot:SetSize(size, size)
				dot:SetVertexColor(r, g, b, 1)
			end
		end
	end

	-- alongX and alongY: the direction, with y going down
	local function DrawArrow(x, y, alongX, alongY)
		for i, pool in ipairs({ arrowRims, arrows }) do
			local arrow = pool.Take()
			arrow:ClearAllPoints()
			arrow:SetPoint("CENTER", view, "TOPLEFT", x, -y)
			arrow:SetSize(i == 1 and 17 or 12, i == 1 and 17 or 12)
			arrow:SetRotation(math.atan2(-alongX, -alongY)) -- The picture points up
			local shade = i == 1 and 0 or 1
			arrow:SetVertexColor(shade, shade, shade, 1)
		end
	end

	local function DrawLine(pool, x1, y1, x2, y2, r, g, b, a)
		local line = pool.Take()
		line:SetColorTexture(r, g, b, a)
		line:SetStartPoint("TOPLEFT", view, x1, -y1)
		line:SetEndPoint("TOPLEFT", view, x2, -y2)
	end

	-- width and height: of the picture of the map, which the view covers.
	-- show: what to draw, any of route, enemies and spots. On a smaller map in a zone, that is
	-- the part of the zone's that lies there.
	function view:Draw(mapID, width, height, show)
		for _, pool in ipairs(pools) do
			pool.Clear()
		end
		self:SetSize(width, height)
		local r, g, b = ns.Accent()
		local main, place = ns.GetMainMap(mapID)
		local function Pixels(x, y)
			return (x - place.left) / place.width * width, (y - place.top) / place.height * height
		end
		local function IsInside(x, y)
			return x >= 0 and x <= width and y >= 0 and y <= height
		end

		if show.enemies then
			for _, area in ipairs(ns.GetEnemyAreas(main)) do
				local x, y = Pixels(area.x, area.y)
				if IsInside(x, y) then
					local glow = glows.Take()
					local size = width / place.width * area.size
					glow:ClearAllPoints()
					glow:SetPoint("CENTER", self, "TOPLEFT", x, -y)
					glow:SetSize(size, size)
					local red, green, blue = ns.HeatColor(area.strength)
					glow:SetVertexColor(red, green, blue, 0.6 + 0.35 * area.strength)
				end
			end
		end
		if show.spots then
			ns.EachSpot(main, function(_, spotX, spotY)
				local x, y = Pixels(spotX, spotY)
				if IsInside(x, y) then
					DrawDot(x, y, 4, 0.85, 0.85, 0.85)
				end
			end)
		end

		local route = show.route and ns.GetRoute(mapID)
		if not route then
			return
		end
		local stops, legs, total = route.stops, {}, 0
		for i, stop in ipairs(stops) do
			local after = stops[i % #stops + 1]
			local x1, y1 = Pixels(stop.x, stop.y)
			local x2, y2 = Pixels(after.x, after.y)
			local from, to = ns.ClipLeg(x1, y1, x2, y2, 0, width, 0, height)
			if from then
				local alongX, alongY = x2 - x1, y2 - y1
				local whole = math.max(math.sqrt(alongX ^ 2 + alongY ^ 2), 1)
				local leg = { x = x1 + alongX * from, y = y1 + alongY * from, length = whole * (to - from) }
				leg.alongX, leg.alongY = alongX / whole, alongY / whole
				table.insert(legs, leg)
				total = total + leg.length
			end
		end
		-- Longer dashes instead of more of them when the map is zoomed in
		local stretch = math.max(1, total / (DASH + GAP) / MAX_DASHES)
		for _, leg in ipairs(legs) do
			DrawLine(shadows, leg.x, leg.y, leg.x + leg.alongX * leg.length, leg.y + leg.alongY * leg.length, 0, 0, 0, 0.55)
			local from = 0
			while from < leg.length do
				local to = math.min(from + DASH * stretch, leg.length)
				DrawLine(dashes, leg.x + leg.alongX * from, leg.y + leg.alongY * from,
					leg.x + leg.alongX * to, leg.y + leg.alongY * to, r, g, b, 1)
				from = to + GAP * stretch
			end
		end
		local sinceArrow = ARROW_GAP
		for _, leg in ipairs(legs) do
			sinceArrow = sinceArrow + leg.length / 2
			if leg.length >= ARROW_ROOM and sinceArrow >= ARROW_GAP then
				local count = math.max(1, math.floor(leg.length / ARROW_EVERY))
				for i = 1, count do
					local at = leg.length * (i - 0.5) / count
					DrawArrow(leg.x + leg.alongX * at, leg.y + leg.alongY * at, leg.alongX, leg.alongY)
				end
				sinceArrow = 0
			end
			sinceArrow = sinceArrow + leg.length / 2
		end
		for _, stop in ipairs(stops) do
			local x, y = Pixels(stop.x, stop.y)
			if IsInside(x, y) then
				DrawDot(x, y, 7 + 6 * stop.strength, r, g, b) -- Bigger where it is richer
			end
		end
	end
	return view
end
