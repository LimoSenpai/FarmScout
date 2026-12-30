-- Where the player gets into fights and for how long, to find the areas with many enemies.
-- Enemies that spawn from a herb or ore the player gathered don't belong to the area, so
-- a fight that starts right after gathering, at that place, is left out.
local _, ns = ...

local AMBUSH_SECONDS = 10 -- After gathering, for a fight to count as caused by it
local AMBUSH_YARDS = 50
local LATE_LOOT = 3 -- The enemies can attack before the loot arrives

local gathered -- The last herb or ore: time, mapID, x and y
local fight -- The one going on: time, mapID, x, y and isAmbush

-- Per square of 1% of the map, like the spots in Session.lua.
-- Each has x, y, count, seconds and last.
function ns.GetFights(mapID)
	return ns.db.combat[mapID] or {}
end

local function IsNear(a, b)
	if a.mapID ~= b.mapID then
		return false
	end
	local width, height = C_Map.GetMapWorldSize(a.mapID)
	if not width or width <= 0 or height <= 0 then
		return true
	end
	return ((a.x - b.x) * width) ^ 2 + ((a.y - b.y) * height) ^ 2 <= AMBUSH_YARDS ^ 2
end

local function Here()
	local mapID, x, y = ns.GetPosition()
	return x and { time = GetTime(), mapID = mapID, x = x, y = y } or nil
end

-- Called when the player opens a herb, ore or chest.
function ns.OnGather()
	gathered = Here()
	if fight and gathered and gathered.time - fight.time <= LATE_LOOT and IsNear(fight, gathered) then
		fight.isAmbush = true
	end
end

local function StartFight()
	fight = ns.IsCounting() and Here() or nil
	if fight and gathered and fight.time - gathered.time <= AMBUSH_SECONDS and IsNear(fight, gathered) then
		fight.isAmbush = true
	end
end

local function EndFight()
	local ended = fight
	fight = nil
	-- A session that was paused or stopped meanwhile doesn't count the fight
	if not ended or ended.isAmbush or not ns.IsCounting() then
		return
	end
	local squares = ns.db.combat[ended.mapID] or {}
	ns.db.combat[ended.mapID] = squares
	local column, row = math.floor(ended.x * 100), math.floor(ended.y * 100)
	local key = column .. ":" .. row
	local square = squares[key]
	if not square then
		square = { x = column, y = row, count = 0, seconds = 0 }
		squares[key] = square
	end
	square.count = square.count + 1
	square.seconds = square.seconds + (GetTime() - ended.time)
	square.last = GetServerTime()
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_DISABLED" then
		StartFight()
	else
		EndFight()
	end
end)
