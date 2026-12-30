-- The game's own waypoint: the pin on the map with the marker in the world.
local _, ns = ...

-- x and y in percent of the map
function ns.IsWaypointAt(mapID, x, y)
	local point = C_Map.GetUserWaypoint()
	return point ~= nil and point.uiMapID == mapID
		and math.abs(point.position.x * 100 - x) < 0.01 and math.abs(point.position.y * 100 - y) < 0.01
end

-- Puts the waypoint there, or takes it away if it already is.
function ns.ToggleWaypoint(mapID, x, y)
	if ns.IsWaypointAt(mapID, x, y) then
		C_Map.ClearUserWaypoint()
	elseif not C_Map.CanSetUserWaypointOnMap(mapID) then
		ns.Print("The game doesn't allow waypoints on this map.")
	else
		C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, x / 100, y / 100))
		C_SuperTrack.SetSuperTrackedUserWaypoint(true)
	end
end
