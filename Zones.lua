-- Smaller maps inside a zone, such as Silvermoon City in Eversong Woods. For the route they
-- are parts of the zone. What is saved keeps its own map and place there; it is only put
-- together when it is read. Places on a map go from 0 to 1 here.
local _, ns = ...

local MAX_STEPS = 5 -- From a map to the one around it

local places = {} -- By map: main, and left, top, width and height there
local parts = {} -- By zone

local function PointOn(world, position, mapID)
	local onMap, point = C_Map.GetMapPosFromWorldPos(world, position, mapID)
	if onMap == mapID and point then
		return point:GetXY()
	end
end

-- Where a map is on another one, or nil if the game can't tell, as for an instance.
local function PlaceOn(mapID, bigger)
	-- Two points say it all, as maps are neither turned nor bent.
	local x, y = {}, {}
	for i, at in ipairs({ 0.4, 0.6 }) do
		local world, position = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(at, at))
		if not position then
			return nil
		end
		x[i], y[i] = PointOn(world, position, bigger)
		if not x[i] or x[i] < 0 or x[i] > 1 or y[i] < 0 or y[i] > 1 then
			return nil
		end
	end
	local width, height = (x[2] - x[1]) / 0.2, (y[2] - y[1]) / 0.2
	if width <= 0 or height <= 0 or width > 1 or height > 1 then
		return nil
	end
	return { left = x[1] - 0.4 * width, top = y[1] - 0.4 * height, width = width, height = height }
end

-- The zone that a map belongs to, which is mostly the map itself, and where it is there.
function ns.GetMainMap(mapID)
	local place = places[mapID]
	if place then
		return place.main, place
	end
	place = { main = mapID, left = 0, top = 0, width = 1, height = 1 }
	local info = C_Map.GetMapInfo(mapID)
	for _ = 1, MAX_STEPS do
		-- Dungeons are left out, and continents are no zones.
		local isPart = info and (info.mapType == Enum.UIMapType.Zone or info.mapType == Enum.UIMapType.Micro)
		local around = isPart and info.parentMapID and C_Map.GetMapInfo(info.parentMapID)
		if not around or around.mapType ~= Enum.UIMapType.Zone then
			break
		end
		local step = PlaceOn(place.main, info.parentMapID)
		if not step then
			break
		end
		place.left, place.top = step.left + place.left * step.width, step.top + place.top * step.height
		place.width, place.height = place.width * step.width, place.height * step.height
		place.main = info.parentMapID
		info = around
	end
	places[mapID] = place
	return place.main, place
end

-- The zone itself and all smaller maps in it: mapID, and place as above.
local function GetParts(main)
	if not parts[main] then
		parts[main] = { { mapID = main, place = { left = 0, top = 0, width = 1, height = 1 } } }
		for _, info in ipairs(C_Map.GetMapChildrenInfo(main, nil, true) or {}) do
			local around, place = ns.GetMainMap(info.mapID)
			if around == main and info.mapID ~= main then
				table.insert(parts[main], { mapID = info.mapID, place = place })
			end
		end
	end
	return parts[main]
end

-- Calls callback(mapID, Put) for the zone and each smaller map in it. Put(x, y) turns a
-- place on that map into one on the zone's map.
function ns.EachPart(main, callback)
	for _, part in ipairs(GetParts(main)) do
		local place = part.place
		callback(part.mapID, function(x, y)
			return place.left + x * place.width, place.top + y * place.height
		end)
	end
end

-- Calls callback(spot, x, y) for all spots of a zone, with the middle of each.
function ns.EachSpot(main, callback)
	ns.EachPart(main, function(mapID, Put)
		for _, spot in pairs(ns.GetSpots(mapID)) do
			-- A spot is a square of 1%, so its middle is half a percent further.
			callback(spot, Put((spot.x + 0.5) / 100, (spot.y + 0.5) / 100))
		end
	end)
end

function ns.HasSpots(main)
	for _, part in ipairs(GetParts(main)) do
		if next(ns.GetSpots(part.mapID)) then
			return true
		end
	end
	return false
end
