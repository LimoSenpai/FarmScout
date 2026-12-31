-- Where herbs and ore can be, from the addon GatherMate2_Data, if the player has it. Its
-- data is only read while the game runs. Nothing of it is saved with the player's own finds.
local _, ns = ...

local ADDON = "GatherMate2_Data"
local NEEDS = "GatherMate2" -- Without it, the game doesn't load the data
local TABLES = { herb = "GatherMateData2HerbDB", ore = "GatherMateData2MineDB" }

local isLoaded -- Nil until it was tried
local isDelayed = false -- Wanted during a fight
local byMap = { herb = {}, ore = {} } -- What was read so far

function ns.HasKnownPlaces()
	return C_AddOns.DoesAddOnExist(ADDON) and C_AddOns.DoesAddOnExist(NEEDS)
end

-- The addon waits until something asks for it. It is large, so that takes a moment, and
-- in a fight the game may stop it halfway.
local function Load()
	if isLoaded == nil then
		if InCombatLockdown() then
			isDelayed = true
			return false
		end
		isLoaded = ns.HasKnownPlaces() and C_AddOns.LoadAddOn(ADDON) or false
	end
	return isLoaded
end

-- Many of its places are the same node, noted by players who stood a little apart. So those
-- within the same square of 1% of the zone's map count as one, in the middle of them.
local function Read(kind, mapID)
	local all = _G[TABLES[kind]]
	local squares, places = {}, {}
	ns.EachPart(mapID, function(part, Put)
		for code in pairs(type(all) == "table" and all[part] or {}) do
			-- XXXXYYYY00, where 1234 is 12.34%
			local x, y = Put(math.floor(code / 1000000) / 10000, math.floor(code % 1000000 / 100) / 10000)
			local key = math.floor(x * 100) .. ":" .. math.floor(y * 100)
			local place = squares[key]
			if not place then
				place = { x = 0, y = 0, count = 0 }
				squares[key] = place
				table.insert(places, place)
			end
			place.x, place.y, place.count = place.x + x, place.y + y, place.count + 1
		end
	end)
	for _, place in ipairs(places) do
		place.x, place.y = place.x / place.count, place.y / place.count
	end
	return places
end

-- Lists of places in a zone with x and y from 0 to 1, one for each kind that is wanted:
-- "herb", "ore" or "both". Empty without the addon.
function ns.GetKnownPlaces(mapID, wanted)
	local lists = {}
	if ns.GetSetting("knownPlaces") and Load() then
		for kind, places in pairs(byMap) do
			if wanted == "both" or wanted == kind then
				places[mapID] = places[mapID] or Read(kind, mapID)
				table.insert(lists, places[mapID])
			end
		end
	end
	return lists
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:SetScript("OnEvent", function()
	if isDelayed then
		isDelayed = false
		ns.Changed()
	end
end)
