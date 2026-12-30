-- The route on the game's own map, with a small box to choose what to see. It only adds
-- frames of its own and looks at the map while it is open, without changing anything
-- there, so that it stays out of the way of the game and of other addons.
local _, ns = ...

local UI = ns.UI
local BOX_WIDTH, ROW_HEIGHT = 190, 26

local view, box
local isOld = true -- Something changed since the last drawing
local drawnMap, drawnScale, drawnWidth

ns.OnChange(function()
	isOld = true
end)

local function BuildBox(container)
	box = UI.Pane(container)
	box:SetFrameLevel(9000) -- Above the icons on the map
	box:EnableMouse(true)
	box:SetSize(BOX_WIDTH, 34 + 3 * ROW_HEIGHT)
	-- Left of the game's own buttons
	box:SetPoint("TOPRIGHT", -50, -8)
	local fill = box:CreateTexture(nil, "BACKGROUND", nil, 3)
	fill:SetColorTexture(0.05, 0.05, 0.06, 0.75)
	fill:SetAllPoints()

	local title = UI.Text(box, "GameFontNormal")
	title:SetPoint("LEFT", box, "TOPLEFT", 10, -16)
	title:SetText("FarmScout route")
	ns.WithAccent(function(r, g, b)
		title:SetTextColor(r, g, b)
	end)
	local close = CreateFrame("Button", nil, box, "UIPanelCloseButton")
	close:SetSize(20, 20)
	close:SetPoint("TOPRIGHT", -4, -5)
	close:SetScript("OnClick", function()
		ns.SetSetting("worldMap", false)
		ns.Print("The route is off the world map. Turn it on again with /farmscout options.")
	end)
	ns.Style("closeButtons", close)

	local function AddRow(index, label)
		local name = UI.Text(box, "GameFontHighlight")
		name:SetPoint("LEFT", box, "TOPLEFT", 10, -30 - (index - 0.5) * ROW_HEIGHT)
		name:SetText(label)
		return -30 - (index - 0.5) * ROW_HEIGHT
	end
	box.stops = UI.Text(box, "GameFontHighlight", "RIGHT")
	box.stops:SetPoint("RIGHT", box, "TOPRIGHT", -10, AddRow(1, "Stops"))
	box.switches = {}
	for i, entry in ipairs({ { "Route", "worldMapRoute" }, { "Enemy areas", "routeEnemies" } }) do
		local switch = UI.Switch(box, { key = entry[2] })
		switch:SetPoint("RIGHT", box, "TOPRIGHT", -10, AddRow(i + 1, entry[1]))
		box.switches[i] = switch
	end
end

-- Just below the arrow of the player and the party, above the other icons
local function ViewLevel()
	local manager = WorldMapFrame.GetPinFrameLevelsManager and WorldMapFrame:GetPinFrameLevelsManager()
	local level = manager and manager.GetValidFrameLevel and manager:GetValidFrameLevel("PIN_FRAME_LEVEL_GROUP_MEMBER")
	return level and math.max(level - 1, 1) or 2100
end

local function Draw(mapID, canvas, scale)
	local hasBox = ns.GetSetting("worldMap") and mapID ~= nil and next(ns.GetSpots(mapID)) ~= nil
	box:SetShown(hasBox)
	view:SetShown(hasBox)
	if not hasBox then
		return
	end
	-- The game zooms by scaling the map. Undone here, so that lines keep their thickness.
	view:SetScale(1 / scale)
	view:Draw(mapID, canvas:GetWidth() * scale, canvas:GetHeight() * scale, {
		route = ns.GetSetting("worldMapRoute"),
		enemies = ns.GetSetting("routeEnemies"),
	})
	local route = ns.GetRoute(mapID)
	box.stops:SetText(route and #route.stops or 0)
	for _, switch in ipairs(box.switches) do
		switch.Paint()
	end
end

local function Start()
	local container = WorldMapFrame and WorldMapFrame.ScrollContainer
	local canvas = container and container.Child
	if not canvas then
		return
	end
	-- Runs only while the map is open
	local watcher = CreateFrame("Frame", nil, container)
	watcher:SetScript("OnUpdate", function()
		local mapID, scale, width = WorldMapFrame:GetMapID(), canvas:GetScale(), canvas:GetWidth()
		if not isOld and mapID == drawnMap and scale == drawnScale and width == drawnWidth then
			return
		end
		if scale <= 0 or width <= 0 then
			return -- Not laid out yet
		end
		isOld, drawnMap, drawnScale, drawnWidth = false, mapID, scale, width
		if not box then
			view = ns.CreateRouteView(canvas)
			view:SetPoint("TOPLEFT")
			view:SetFrameLevel(ViewLevel())
			BuildBox(container)
		end
		Draw(mapID, canvas, scale)
	end)
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", Start)
