-- Where the player gets into fights and for how long, to find the areas with many enemies.
-- Enemies that spawn from a herb or ore the player gathered don't belong to the area, so
-- a fight that starts at the moment of gathering is left out. All others count.
local _, ns = ...

local AFTER_LOOT = 2 -- Seconds in which the enemies of a node attack
local BEFORE_LOOT = 1 -- They can also be faster than the loot

local gatheredAt = -math.huge -- When the last herb or ore was opened
local fight -- The one going on: time, mapID, x, y and isAmbush

-- Per square of 1% of the map, like the spots in Session.lua.
-- Each has x, y, count, seconds and last.
function ns.GetFights(mapID)
	return ns.db.combat[mapID] or {}
end

local function Here()
	local mapID, x, y = ns.GetPosition()
	return x and { time = GetTime(), mapID = mapID, x = x, y = y } or nil
end

-- Called when the player opens a herb, ore or chest.
function ns.OnGather()
	gatheredAt = GetTime()
	if fight and gatheredAt - fight.time <= BEFORE_LOOT then
		fight.isAmbush = true
	end
end

local function StartFight()
	fight = ns.IsCounting() and Here() or nil
	if fight and fight.time - gatheredAt <= AFTER_LOOT then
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
	ns.Changed()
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
