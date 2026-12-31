-- The Route tab: the map of a zone with the route on it, and its numbers at the side.
local _, ns = ...

local UI = ns.UI
local VIEW_WIDTH, VIEW_HEIGHT = 474, 316
local WINDOW_WIDTH, WINDOW_HEIGHT = 860, 480
local MAX_ZOOM, ZOOM_STEP = 6, 1.25
local ROW_HEIGHT = 24
local NO_ENEMIES = "No enemy areas here yet. They show where you got into two fights or more."
local OTHER_ADDON = "Optional: with the addons GatherMate2 and GatherMate2_Data, you also get a route in zones where you haven't farmed."

local tab = { label = "Route" }
ns.tabs.route = tab

local shownMap -- The zone in view
local isPicked = false -- With the arrows. Then it stays until the window is closed
local hereAtPaint -- The zone the player was in when the tab was last drawn
local paintedMap -- The map whose picture is loaded
local isLarge = false
local zoom, left, top = 1, 0, 0 -- The part of the map in view, from its top left corner

local function MapName(mapID)
	local info = C_Map.GetMapInfo(mapID)
	return info and info.name or "Unknown zone"
end

local function GetZone()
	local mapID = ns.GetPosition()
	return mapID and ns.GetMainMap(mapID)
end

-- All zones with spots and the one the player is in if it has a route, by name. Also the one
-- to start with: where the player is, or else the one with the most spots. The last result
-- is whether that is where the player is.
local function GetMaps()
	local maps, best, most = {}, nil, 0
	local here = GetZone()
	local counts = {}
	for mapID, spots in pairs(ns.db.spots) do
		local main = ns.GetMainMap(mapID)
		counts[main] = counts[main] or 0
		for _ in pairs(spots) do
			counts[main] = counts[main] + 1
		end
	end
	for mapID, count in pairs(counts) do
		if count > 0 then
			table.insert(maps, mapID)
			if mapID == here then
				count = math.huge
			end
			if count > most then
				best, most = mapID, count
			end
		end
	end
	if here and best ~= here and ns.GetRoute(here) then
		table.insert(maps, here)
		best = here
	end
	table.sort(maps, function(a, b)
		local nameA, nameB = MapName(a), MapName(b)
		if nameA ~= nameB then
			return nameA < nameB
		end
		return a < b
	end)
	return maps, best, best ~= nil and best == here
end

local function Step(by)
	local maps = GetMaps()
	for index, mapID in ipairs(maps) do
		if mapID == shownMap then
			shownMap = maps[(index - 1 + by) % #maps + 1]
			isPicked = true
			zoom = 1
			break
		end
	end
	ns.Refresh()
end

-------------------------------------------------------------------------------
-- The picture of the map
-------------------------------------------------------------------------------

local pieces, usedPieces = {}, 0

local function AddPiece(layer, file, x, y, width, height, right, bottom)
	usedPieces = usedPieces + 1
	local piece = pieces[usedPieces]
	if not piece then
		piece = tab.canvas:CreateTexture()
		pieces[usedPieces] = piece
	end
	piece:SetDrawLayer("BACKGROUND", layer)
	piece:SetTexture(file)
	piece:SetTexCoord(0, right, 0, bottom)
	piece:SetSize(width, height)
	piece:ClearAllPoints()
	piece:SetPoint("TOPLEFT", x, -y)
	piece:Show()
end

-- The last piece of a row or column is often only partly used. Its file has the next
-- power of two as its size. Returns the used size, and which part of the file that is.
local function LastPiece(total, size)
	local used = total % size
	if used == 0 then
		return size, 1
	end
	local file = 16
	while file < used do
		file = file * 2
	end
	return used, used / file
end

-- The game keeps a map in pieces: tiles for the bare map, and on top of them one picture
-- for each area that this character has explored.
local function PaintMap(mapID)
	for i = 1, usedPieces do
		pieces[i]:Hide()
	end
	usedPieces = 0
	local layers = C_Map.GetMapArtLayers(mapID)
	local art = layers and layers[1]
	if not art then
		tab.artWidth, tab.artHeight = VIEW_WIDTH, VIEW_HEIGHT
		return
	end
	tab.artWidth, tab.artHeight = art.layerWidth, art.layerHeight
	tab.canvas:SetSize(art.layerWidth, art.layerHeight)

	local columns = math.ceil(art.layerWidth / art.tileWidth)
	for i, file in ipairs(C_Map.GetMapArtLayerTextures(mapID, 1) or {}) do
		local column, row = (i - 1) % columns, math.floor((i - 1) / columns)
		AddPiece(-2, file, column * art.tileWidth, row * art.tileHeight, art.tileWidth, art.tileHeight, 1, 1)
	end

	for _, area in ipairs(C_MapExplorationInfo.GetExploredMapTextures(mapID) or {}) do
		local wide = math.ceil(area.textureWidth / art.tileWidth)
		-- Some only show under the mouse on the game's map
		local tall = area.isShownByMouseOver and 0 or math.ceil(area.textureHeight / art.tileHeight)
		for row = 1, tall do
			local height, bottom = art.tileHeight, 1
			if row == tall then
				height, bottom = LastPiece(area.textureHeight, art.tileHeight)
			end
			for column = 1, wide do
				local width, right = art.tileWidth, 1
				if column == wide then
					width, right = LastPiece(area.textureWidth, art.tileWidth)
				end
				AddPiece(area.isDrawOnTopLayer and 0 or -1, area.fileDataIDs[(row - 1) * wide + column],
					area.offsetX + (column - 1) * art.tileWidth, area.offsetY + (row - 1) * art.tileHeight,
					width, height, right, bottom)
			end
		end
	end
end

-- How much larger the window is than it normally is, while the map is enlarged
local function ExtraSize()
	if not isLarge then
		return 0, 0
	end
	local width = UIParent:GetWidth() * 0.95 - WINDOW_WIDTH
	local height = UIParent:GetHeight() * 0.9 - WINDOW_HEIGHT
	-- The map keeps its shape
	local ratio = VIEW_WIDTH / VIEW_HEIGHT
	height = math.max(0, math.min(height, width / ratio))
	return height * ratio, height
end

-- Puts the map where zoom, left and top say
local function PlaceMap()
	local extraWidth, extraHeight = ExtraSize()
	local viewWidth, viewHeight = VIEW_WIDTH + extraWidth, VIEW_HEIGHT + extraHeight
	local scale = math.min(viewWidth / tab.artWidth, viewHeight / tab.artHeight) * zoom
	tab.width, tab.height = tab.artWidth * scale, tab.artHeight * scale
	left = math.max(0, math.min(left, tab.width - viewWidth))
	top = math.max(0, math.min(top, tab.height - viewHeight))
	tab.mapPane:SetWidth(viewWidth)
	tab.canvas:SetScale(scale)
	tab.canvas:SetPoint("TOPLEFT", -left / scale, top / scale)
	tab.view:SetPoint("TOPLEFT", -left, top)
end

local function DrawRoute()
	tab.view:Draw(shownMap, tab.width, tab.height, {
		route = true,
		enemies = ns.GetSetting("routeEnemies"),
		spots = ns.GetSetting("routeSpots"),
	})
	tab.plus:SetEnabled(zoom < MAX_ZOOM)
	tab.minus:SetEnabled(zoom > 1)
end

-- The place at x and y in the view, from its top left corner, stays where it is.
local function Zoom(factor, x, y)
	local new = math.max(1, math.min(MAX_ZOOM, zoom * factor))
	if new == zoom or not shownMap then
		return
	end
	left = (left + x) * new / zoom - x
	top = (top + y) * new / zoom - y
	zoom = new
	PlaceMap()
	DrawRoute()
end

local function ZoomMiddle(factor)
	Zoom(factor, tab.mapPane:GetWidth() / 2, tab.mapPane:GetHeight() / 2)
end

local function Cursor(frame)
	local x, y = GetCursorPosition()
	local scale = frame:GetEffectiveScale()
	return x / scale - frame:GetLeft(), frame:GetTop() - y / scale
end

local function MakeMovable(frame)
	frame:EnableMouse(true)
	frame:EnableMouseWheel(true)
	frame:SetScript("OnMouseWheel", function(self, direction)
		Zoom(direction > 0 and ZOOM_STEP or 1 / ZOOM_STEP, Cursor(self))
	end)
	local function Stop(self)
		self:SetScript("OnUpdate", nil)
	end
	frame:SetScript("OnMouseDown", function(self)
		local lastX, lastY = Cursor(self)
		self:SetScript("OnUpdate", function()
			local x, y = Cursor(self)
			if shownMap and (x ~= lastX or y ~= lastY) then
				left, top = left + lastX - x, top + lastY - y
				lastX, lastY = x, y
				PlaceMap()
			end
		end)
	end)
	frame:SetScript("OnMouseUp", Stop)
	frame:SetScript("OnHide", Stop)
end

local function PlacePlayer()
	local arrow = tab.arrow
	local position = shownMap and C_Map.GetPlayerMapPosition(shownMap, "player")
	local x, y
	if position then
		x, y = position:GetXY()
	end
	if not x or (issecretvalue and issecretvalue(x)) or x <= 0 or x >= 1 or y <= 0 or y >= 1 then
		arrow:Hide()
		return
	end
	arrow:SetPoint("CENTER", tab.view, "TOPLEFT", x * tab.width, -y * tab.height)
	local facing = GetPlayerFacing()
	if facing and not (issecretvalue and issecretvalue(facing)) then
		arrow:SetRotation(facing)
	end
	arrow:Show()
end

-------------------------------------------------------------------------------
-- The tab
-------------------------------------------------------------------------------

-- Puts the rows below each other, without the hidden ones, and the note under them.
local function PlaceRows()
	local down = 34
	for _, row in ipairs(tab.rows) do
		if row:IsShown() then
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", 1, -down)
			row:SetPoint("TOPRIGHT", -1, -down)
			down = down + ROW_HEIGHT
		end
	end
	tab.note:ClearAllPoints()
	tab.note:SetPoint("TOPLEFT", 10, -down - 10)
	tab.note:SetPoint("RIGHT", -10, 0)
end

local function AddRow(pane, index, label, explanation)
	local row = CreateFrame("Frame", nil, pane)
	row:SetHeight(ROW_HEIGHT)
	tab.rows[index] = row
	local line = row:CreateTexture(nil, "BORDER")
	line:SetColorTexture(1, 1, 1, 0.07)
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	line:SetHeight(1)
	local name = UI.Text(row, "GameFontHighlight")
	name:SetPoint("LEFT", 10, 0)
	name:SetText(label)
	if explanation then
		UI.Tooltip(row, label, explanation)
	end
	return row
end

local function AddNumber(pane, index, label, explanation)
	local number = UI.Text(AddRow(pane, index, label, explanation), "GameFontHighlight", "RIGHT")
	number:SetPoint("RIGHT", -10, 0)
	return number
end

local function AddSwitch(pane, index, label, key, explanation)
	local row = AddRow(pane, index, label, explanation)
	local switch = UI.Switch(row, { key = key })
	switch:SetPoint("RIGHT", -10, 0)
	return switch
end

function tab:Build(pane)
	pane:SetScript("OnHide", function(self)
		if not self:GetParent():IsShown() then
			isPicked = false -- The window was closed, not just another tab opened
		end
	end)
	local mapPane = UI.Pane(pane)
	mapPane:SetPoint("TOPLEFT")
	mapPane:SetPoint("BOTTOMLEFT")
	mapPane:SetWidth(VIEW_WIDTH)
	self.mapPane = mapPane
	local clip = CreateFrame("Frame", nil, mapPane)
	clip:SetAllPoints()
	clip:SetClipsChildren(true)
	MakeMovable(clip)
	self.canvas = CreateFrame("Frame", nil, clip)
	self.view = ns.CreateRouteView(clip)
	self.view:SetFrameLevel(self.canvas:GetFrameLevel() + 2)
	self.artWidth, self.artHeight = VIEW_WIDTH, VIEW_HEIGHT

	local overlay = CreateFrame("Frame", nil, clip)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(self.view:GetFrameLevel() + 2)
	self.arrow = overlay:CreateTexture(nil, "OVERLAY")
	self.arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
	self.arrow:SetSize(28, 28)
	self.arrow:Hide()
	local wait = 0
	overlay:SetScript("OnUpdate", function(_, elapsed)
		wait = wait - elapsed
		if wait <= 0 then
			wait = 0.1
			PlacePlayer()
			if GetZone() ~= hereAtPaint then
				ns.Refresh()
			end
		end
	end)

	self.large = UI.Button(overlay, "Enlarge", 80, function()
		isLarge = not isLarge
		ns.Refresh()
	end)
	self.large:SetPoint("TOPRIGHT", -8, -8)
	self.plus = UI.Button(overlay, "+", 24, function()
		ZoomMiddle(1.5)
	end)
	self.plus:SetPoint("RIGHT", self.large, "LEFT", -4, 0)
	self.minus = UI.Button(overlay, "-", 24, function()
		ZoomMiddle(1 / 1.5)
	end)
	self.minus:SetPoint("RIGHT", self.plus, "LEFT", -4, 0)
	PlaceMap()

	local side = UI.Pane(pane)
	side:SetPoint("TOPLEFT", mapPane, "TOPRIGHT", 8, 0)
	side:SetPoint("BOTTOMRIGHT")
	self.title = UI.Text(side, "GameFontNormal")
	self.title:SetPoint("LEFT", side, "TOPLEFT", 10, -17)
	ns.WithAccent(function(r, g, b)
		self.title:SetTextColor(r, g, b)
	end)
	self.next = UI.Button(side, ">", 24, function()
		Step(1)
	end)
	self.next:SetPoint("TOPRIGHT", -8, -6)
	self.back = UI.Button(side, "<", 24, function()
		Step(-1)
	end)
	self.back:SetPoint("RIGHT", self.next, "LEFT", -4, 0)

	self.rows = {}
	local kind = UI.Choice(AddRow(side, 1, "Route for"), ns.FindSetting("routeKind"), 120)
	kind:SetPoint("RIGHT", -10, 0)
	self.stops = AddNumber(side, 2, "Areas")
	self.length = AddNumber(side, 3, "Length of the round")
	self.visits = AddNumber(side, 4, "You gathered on this route",
		"How often you gathered in the areas that the route goes through. This changes when the route goes to other areas.")
	self.allVisits = AddNumber(side, 5, "You gathered in this zone",
		"How often you gathered anywhere in the zone, on the route or not. All of it counts when the route is chosen.")
	self.known = AddNumber(side, 6, "Places from GatherMate2",
		"Places where herbs or ore can be, from the addon GatherMate2_Data. The route is chosen from these and your own finds together.")
	self.controls = {
		kind,
		AddSwitch(side, 7, "Show enemy areas", "routeEnemies",
			"Where you got into two fights or more during a session. Fights that start when you gather don't count."),
		AddSwitch(side, 8, "Show all spots", "routeSpots"),
	}
	self.note = UI.Text(side)
	self.note:SetWordWrap(true)
	self.note:SetSpacing(4)
	self.note:SetTextColor(0.63, 0.63, 0.63)
	PlaceRows()
end

function tab:GetWindowSize()
	local width, height = ExtraSize()
	return WINDOW_WIDTH + width, WINDOW_HEIGHT + height
end

function tab:Paint()
	local maps, best, isHere = GetMaps()
	hereAtPaint = GetZone()
	local mapID = shownMap or best
	if isHere and not isPicked then
		mapID = best
	end
	if mapID ~= shownMap then
		shownMap = mapID
		zoom = 1
	end
	self.next:SetShown(#maps > 1)
	self.back:SetShown(#maps > 1)
	self.large:SetText(isLarge and "Shrink" or "Enlarge")
	for _, control in ipairs(self.controls) do
		control.Paint() -- The world map has the same ones
	end
	if not mapID then
		self.title:SetText("No route yet")
		self.note:SetText("Start a session and gather herbs or ore. Your route shows after three areas in a zone."
			.. (ns.HasKnownPlaces() and "" or "\n\n" .. OTHER_ADDON))
		return
	end

	if mapID ~= paintedMap then
		paintedMap = mapID
		PaintMap(mapID)
	end
	self.title:SetText(MapName(mapID))
	PlaceMap()
	DrawRoute()
	PlacePlayer()

	local route = ns.GetRoute(mapID)
	self.stops:SetText(route and #route.stops or 0)
	self.length:SetText(route and BreakUpLargeNumbers(math.floor(route.length + 0.5)) .. " yards" or "–")
	local total = ns.GetGatherTotals(mapID)
	self.visits:SetText(BreakUpLargeNumbers(route and route.visits or 0))
	self.allVisits:SetText(BreakUpLargeNumbers(total.visits))
	self.known:SetText(BreakUpLargeNumbers(total.known))
	self.rows[6]:SetShown(total.known > 0)
	PlaceRows()
	local notes = {}
	if route then
		table.insert(notes, "The route goes through your richest areas, not to exact spots. Bigger dots: more value for your time.")
	else
		table.insert(notes, "Your route shows after you gathered this in three areas of the zone.")
	end
	if ns.GetSetting("routeEnemies") then
		if next(ns.GetEnemyAreas(mapID)) then
			table.insert(notes, "Yellow to red: how often and how long you fought there.")
		else
			table.insert(notes, NO_ENEMIES)
		end
	end
	table.insert(notes, "Mouse wheel: zoom. Drag: move the map.")
	if not ns.HasKnownPlaces() then
		table.insert(notes, OTHER_ADDON)
	end
	self.note:SetText(table.concat(notes, "\n"))
end
