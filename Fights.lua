-- Where the player gets into fights, to find the areas with many enemies.
local _, ns = ...

-- Counts per square of 1% of the map, like the spots in Session.lua.
-- Each has x, y, count and last.
function ns.GetFights(mapID)
	return ns.db.fights[mapID] or {}
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:SetScript("OnEvent", function()
	if not ns.IsCounting() then
		return
	end
	local mapID, x, y = ns.GetPosition()
	if not x then
		return
	end
	local fights = ns.db.fights[mapID] or {}
	ns.db.fights[mapID] = fights
	local column, row = math.floor(x * 100), math.floor(y * 100)
	local key = column .. ":" .. row
	local fight = fights[key]
	if not fight then
		fight = { x = column, y = row, count = 0 }
		fights[key] = fight
	end
	fight.count = fight.count + 1
	fight.last = GetServerTime()
end)
