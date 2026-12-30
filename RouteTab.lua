-- The Route tab: the map of a zone with the route on it, and its numbers at the side.
local _, ns = ...

local UI = ns.UI
local VIEW_WIDTH, VIEW_HEIGHT = 474, 316
local ROW_HEIGHT = 28

local tab = { label = "Route" }
ns.tabs.route = tab

local shownMap -- The map that is picked
local paintedMap -- The map whose picture is loaded

local function MapName(mapID)
	local info = C_Map.GetMapInfo(mapID)
	return info and info.name or "Unknown zone"
end

-- All maps with spots, by name, and the one to start with: where the player is, or else
-- the one with the most spots.
local function GetMaps()
	local maps, best, most = {}, nil, 0
	local here = ns.GetPosition()
	for mapID, spots in pairs(ns.db.spots) do
		local count = 0
		for _ in pairs(spots) do
			count = count + 1
		end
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
	table.sort(maps, function(a, b)
		local nameA, nameB = MapName(a), MapName(b)
		if nameA ~= nameB then
			return nameA < nameB
		end
		return a < b
	end)
	return maps, best
end

local function Step(by)
	local maps = GetMaps()
	for index, mapID in ipairs(maps) do
		if mapID == shownMap then
			shownMap = maps[(index - 1 + by) % #maps + 1]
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
		tab.width, tab.height = VIEW_WIDTH, VIEW_HEIGHT
		return
	end
	local scale = math.min(VIEW_WIDTH / art.layerWidth, VIEW_HEIGHT / art.layerHeight)
	tab.width, tab.height = art.layerWidth * scale, art.layerHeight * scale
	tab.canvas:SetSize(art.layerWidth, art.layerHeight)
	tab.canvas:SetScale(scale)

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

local function AddRow(pane, index, label)
	local row = CreateFrame("Frame", nil, pane)
	row:SetPoint("TOPLEFT", 1, -34 - (index - 1) * ROW_HEIGHT)
	row:SetPoint("TOPRIGHT", -1, -34 - (index - 1) * ROW_HEIGHT)
	row:SetHeight(ROW_HEIGHT)
	local line = row:CreateTexture(nil, "BORDER")
	line:SetColorTexture(1, 1, 1, 0.07)
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	line:SetHeight(1)
	local name = UI.Text(row, "GameFontHighlight")
	name:SetPoint("LEFT", 10, 0)
	name:SetText(label)
	return row
end

local function AddNumber(pane, index, label)
	local number = UI.Text(AddRow(pane, index, label), "GameFontHighlight", "RIGHT")
	number:SetPoint("RIGHT", -10, 0)
	return number
end

local function AddSwitch(pane, index, label, key)
	local row = AddRow(pane, index, label)
	local switch = UI.Switch(row, { key = key })
	switch:SetPoint("RIGHT", -10, 0)
	return switch
end

function tab:Build(pane)
	local mapPane = UI.Pane(pane)
	mapPane:SetPoint("TOPLEFT")
	mapPane:SetPoint("BOTTOMLEFT")
	mapPane:SetWidth(VIEW_WIDTH)
	local clip = CreateFrame("Frame", nil, mapPane)
	clip:SetAllPoints()
	clip:SetClipsChildren(true)
	self.canvas = CreateFrame("Frame", nil, clip)
	self.canvas:SetPoint("TOPLEFT")
	self.view = ns.CreateRouteView(clip)
	self.view:SetPoint("TOPLEFT")
	self.view:SetFrameLevel(self.canvas:GetFrameLevel() + 2)
	self.width, self.height = VIEW_WIDTH, VIEW_HEIGHT

	local top = CreateFrame("Frame", nil, clip)
	top:SetAllPoints()
	top:SetFrameLevel(self.view:GetFrameLevel() + 2)
	self.arrow = top:CreateTexture(nil, "OVERLAY")
	self.arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
	self.arrow:SetSize(28, 28)
	self.arrow:Hide()
	local wait = 0
	top:SetScript("OnUpdate", function(_, elapsed)
		wait = wait - elapsed
		if wait <= 0 then
			wait = 0.1
			PlacePlayer()
		end
	end)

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

	self.stops = AddNumber(side, 1, "Stops")
	self.length = AddNumber(side, 2, "Length of the round")
	self.visits = AddNumber(side, 3, "Times gathered at the stops")
	self.switches = {
		AddSwitch(side, 4, "Show enemy areas", "routeEnemies"),
		AddSwitch(side, 5, "Show all spots", "routeSpots"),
	}
	self.note = UI.Text(side)
	self.note:SetPoint("TOPLEFT", 10, -34 - 5 * ROW_HEIGHT - 10)
	self.note:SetPoint("RIGHT", -10, 0)
	self.note:SetWordWrap(true)
	self.note:SetSpacing(4)
	self.note:SetTextColor(0.63, 0.63, 0.63)
end

function tab:Paint()
	local maps, best = GetMaps()
	shownMap = shownMap or best
	local mapID = shownMap
	self.next:SetShown(#maps > 1)
	self.back:SetShown(#maps > 1)
	for _, switch in ipairs(self.switches) do
		switch.Paint() -- The world map has the same ones
	end
	if not mapID then
		self.title:SetText("No route yet")
		self.note:SetText("Start a session and gather herbs or ore. Your route shows after three places in a zone.")
		return
	end

	if mapID ~= paintedMap then
		paintedMap = mapID
		PaintMap(mapID)
	end
	self.title:SetText(MapName(mapID))
	self.view:Draw(mapID, self.width, self.height, {
		route = true,
		enemies = ns.GetSetting("routeEnemies"),
		spots = ns.GetSetting("routeSpots"),
	})
	PlacePlayer()

	local route = ns.GetRoute(mapID)
	self.stops:SetText(route and #route.stops or 0)
	self.length:SetText(route and BreakUpLargeNumbers(math.floor(route.length + 0.5)) .. " yards" or "–")
	self.visits:SetText(route and route.visits or 0)
	self.note:SetText((route and "Bigger dots: you gathered there more often."
		or "Your route shows after you gathered at three places in this zone.")
		.. "\nRed: you often got into fights there.")
end
