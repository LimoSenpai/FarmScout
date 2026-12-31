-- The farm HUD: the map around the character, the numbers of the session below it
-- and the latest loot below that. Only the strip with the numbers takes the mouse:
-- it can be dragged, opens the window and has the button that closes the HUD.
--
--   ns.ToggleHud()    opens or closes it
--   ns.IsHudShown()
local _, ns = ...

local CORNER, CORNER_WIDTH = 34, 3
local STRIP_WIDTH, STRIP_HEIGHT = 480, 62
local GRAY = 0.64
local RINGS = { "hudRing1", "hudRing2" } -- Their settings
local RING_PARTS = 72 -- A ring is drawn with straight lines
local ROUTE_PAUSE = 10 -- In seconds. Working out the route takes too long to do after every loot
local TRAIL_STEP = 8 -- In yards
local TRAIL_LENGTH = 200 -- In steps
local TRAIL_GAP = 100 -- Further apart in one frame is a portal, not a walk

local hud
local dashes, steps, ringParts -- Lines, see Pool
local trail, trailContinent = {}, nil
local shownRings -- What the rings were drawn for
local route, routeMap, mapWidth, mapHeight
local isRouteOld = true
local routeBuiltAt = 0
local arrows, usedArrows = {}, 0
local enemyAreas = {} -- Of the zone, in yards
local glows = {}
local shownOptions -- What the map was last set to
local isWaiting = false -- For the end of a fight, to open or close
local lastSession, lastCounts, latest = nil, {}, nil

local function IsSecret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

local function MapOptions()
	return math.floor(UIParent:GetHeight() * ns.GetSetting("hudMapSize") / 100),
		ns.GetSetting("hudMapOpacity") / 100, ns.GetSetting("hudRotate"),
		ns.GetSetting("hudIconSize") / 100
end

local function OptionsText()
	return strjoin(" ", tostringall(MapOptions()))
end

-- The camera shows the character a little below the middle of the screen.
local function SetHudSize(size)
	hud:SetSize(size, size)
	hud:SetPoint("CENTER", 0, -math.floor(UIParent:GetHeight() * 0.025))
end

-- Below the map, or where the player dragged it.
local function PlaceStrip()
	local place = ns.db.hudStrip or { x = 0, y = -8 }
	hud.strip:ClearAllPoints()
	hud.strip:SetPoint("TOP", hud, "BOTTOM", place.x, place.y)
end

-- The route and the enemy areas
local function UpdateRoute(mapID)
	if mapID == routeMap and (not isRouteOld or (route or enemyAreas[1]) and GetTime() - routeBuiltAt < ROUTE_PAUSE) then
		return
	end
	routeBuiltAt = GetTime()
	routeMap = mapID
	isRouteOld = false
	wipe(enemyAreas)
	mapWidth, mapHeight = C_Map.GetMapWorldSize(mapID)
	if mapWidth and mapWidth > 0 and mapHeight > 0 then
		route = ns.BuildMapRoute(mapID, mapWidth, mapHeight)
		for index, area in ipairs(ns.GetEnemyAreas(mapID)) do
			enemyAreas[index] = {
				x = area.x * mapWidth,
				y = area.y * mapHeight,
				size = area.size * mapWidth,
				strength = area.strength,
			}
		end
	else
		route = nil
	end
end

-- Lines to draw with. They are used again, as the game can't delete them.
local function Pool(thickness, layer)
	local lines, used, usedBefore = {}, 0, 0
	local pool = {}
	function pool.Start()
		usedBefore, used = used, 0
	end
	function pool.Draw(x1, y1, x2, y2, r, g, b, a)
		used = used + 1
		local line = lines[used]
		if not line then
			line = hud.route:CreateLine(nil, layer)
			line:SetThickness(thickness)
			lines[used] = line
		end
		line:SetColorTexture(r, g, b, a)
		line:SetStartPoint("CENTER", hud.route, x1, y1)
		line:SetEndPoint("CENTER", hud.route, x2, y2)
		line:Show()
	end
	function pool.Finish()
		for index = used + 1, usedBefore do
			lines[index]:Hide()
		end
	end
	return pool
end

local function DrawDash(x1, y1, x2, y2)
	dashes.Draw(x1, y1, x2, y2, hud.r, hud.g, hud.b, 0.85)
end

local function DrawArrow(x, y, alongX, alongY)
	usedArrows = usedArrows + 1
	local arrow = arrows[usedArrows]
	if not arrow then
		arrow = {}
		-- A black one behind the white one makes its rim.
		for layer, size in ipairs({ 17, 12 }) do
			local picture = hud.route:CreateTexture(nil, "ARTWORK", nil, layer)
			picture:SetTexture(ns.MEDIA .. "arrow.png")
			picture:SetSize(size, size)
			local shade = layer - 1
			picture:SetVertexColor(shade, shade, shade, 1)
			arrow[layer] = picture
		end
		arrows[usedArrows] = arrow
	end
	for _, picture in ipairs(arrow) do
		picture:SetPoint("CENTER", hud.route, "CENTER", x, y)
		picture:SetRotation(math.atan2(-alongX, alongY)) -- The picture points up
		picture:Show()
	end
end

-- Fainter than on the Route tab, as the herbs, the ore and the world have to show through
local function DrawEnemies(x, y, facing, pixelsPerYard, half)
	local used = 0
	ns.EachArea(enemyAreas, x, y, facing, pixelsPerYard, half, function(atX, atY, area)
		used = used + 1
		local glow = glows[used]
		if not glow then
			glow = hud.enemies:CreateTexture(nil, "ARTWORK")
			glow:SetTexture(ns.MEDIA .. "glow.png")
			glows[used] = glow
		end
		local size = area.size * pixelsPerYard
		glow:SetSize(size, size)
		glow:SetPoint("CENTER", hud.enemies, "CENTER", atX, atY)
		local r, g, b = ns.HeatColor(area.strength)
		glow:SetVertexColor(r, g, b, 0.3 + 0.2 * area.strength)
		glow:Show()
	end)
	return used
end

-- The older, the fainter
local function DrawStep(x1, y1, x2, y2, index)
	steps.Draw(x1, y1, x2, y2, 1, 1, 1, 0.1 + 0.5 * index / #trail)
end

local function DrawRing(yards, pixelsPerYard, r, g, b, a)
	local radius = yards * pixelsPerYard
	if radius == 0 or radius > hud:GetWidth() / 2 then
		return
	end
	for part = 1, RING_PARTS do
		local from, to = (part - 1) / RING_PARTS * 2 * math.pi, part / RING_PARTS * 2 * math.pi
		ringParts.Draw(math.sin(from) * radius, math.cos(from) * radius,
			math.sin(to) * radius, math.cos(to) * radius, r, g, b, a)
	end
end

-- They stay in place while you move, so they are only drawn again after a change.
local function DrawRings(pixelsPerYard)
	local ranges = {}
	for i, key in ipairs(RINGS) do
		ranges[i] = ns.GetSetting(key) and ns.GetSetting(key .. "Range") or 0
	end
	local nodeRange = ns.GetSetting("hudNodeRing") and ns.GetSetting("hudNodeRange") or 0
	local rings = pixelsPerYard
		and strjoin(" ", pixelsPerYard, nodeRange, hud.r, hud.g, hud.b, unpack(ranges))
	if rings == shownRings then
		return
	end
	shownRings = rings
	ringParts.Start()
	if pixelsPerYard then
		for _, yards in ipairs(ranges) do
			DrawRing(yards, pixelsPerYard, 1, 1, 1, 0.22)
		end
		DrawRing(nodeRange, pixelsPerYard, hud.r, hud.g, hud.b, 0.6)
	end
	ringParts.Finish()
end

-- The trail is kept in yards on the continent, so that it goes on into the next zone.
-- Returns the player's place there, with x going east and y going south.
local function FollowTrail(mapID, mapX, mapY)
	local continent, place = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(mapX, mapY))
	if not place then
		return
	end
	local north, west = place:GetXY()
	local x, y = -west, -north
	if continent ~= trailContinent then
		wipe(trail)
		trailContinent = continent
	end
	local last = trail[#trail]
	local distance = last and math.sqrt((x - last.x) ^ 2 + (y - last.y) ^ 2)
	if not last or distance >= TRAIL_STEP then
		table.insert(trail, { x = x, y = y, isStart = not last or distance > TRAIL_GAP })
		if #trail > TRAIL_LENGTH then
			table.remove(trail, 1)
		end
	end
	return x, y
end

local function DrawMap()
	dashes.Start()
	steps.Start()
	local arrowsBefore, usedGlows = usedArrows, 0
	usedArrows = 0
	local radius = C_Minimap.GetViewRadius()
	local half = hud:GetWidth() / 2
	local pixelsPerYard = radius and not IsSecret(radius) and radius > 0 and half / radius or nil
	DrawRings(pixelsPerYard)
	local mapID, x, y = ns.GetPosition()
	if x then
		local main, place = ns.GetMainMap(mapID)
		UpdateRoute(main)
		local routeX, routeY = place.left + x * place.width, place.top + y * place.height
		local trailX, trailY = FollowTrail(mapID, x, y)
		local facing = ns.GetSetting("hudRotate") and GetPlayerFacing() or 0
		if pixelsPerYard and not IsSecret(facing) then
			if trailX and ns.GetSetting("hudTrail") then
				ns.EachStep(trail, trailX, trailY, facing, pixelsPerYard, half, DrawStep)
			end
			if ns.GetSetting("hudEnemies") and enemyAreas[1] then
				usedGlows = DrawEnemies(routeX * mapWidth, routeY * mapHeight, facing, pixelsPerYard, half)
			end
			if route then
				ns.EachDash(route, routeX * mapWidth, routeY * mapHeight, facing, pixelsPerYard, half, DrawDash)
				ns.EachArrow(route, routeX * mapWidth, routeY * mapHeight, facing, pixelsPerYard, half, DrawArrow)
			end
		end
	else
		route, routeMap = nil, nil
	end
	dashes.Finish()
	steps.Finish()
	for index = usedGlows + 1, #glows do
		glows[index]:Hide()
	end
	for index = usedArrows + 1, arrowsBefore do
		for _, picture in ipairs(arrows[index]) do
			picture:Hide()
		end
	end
end

-- The session only knows totals, so the latest loot is what has grown.
local function FindLatest(session)
	if not session or session.startedAt ~= lastSession then
		latest = nil
		wipe(lastCounts)
	end
	-- What was there before the HUD opened isn't news.
	local isFirstLook = session and session.startedAt ~= lastSession
	lastSession = session and session.startedAt
	for _, item in ipairs(session and session.items or {}) do
		local more = item.count - (lastCounts[item.link] or 0)
		if more > 0 and not isFirstLook then
			latest = { id = item.id, link = item.link, count = more, price = item.price }
		end
		lastCounts[item.link] = item.count
	end
end

local function ShowMessage()
	local icon, text
	if latest then
		icon = latest.id and C_Item.GetItemIconByID(latest.id)
		text = format("+%d %s", latest.count, latest.link:match("|h%[(.-)%]|h") or "")
		if latest.price then
			text = text .. "   " .. ns.Money(latest.price * latest.count)
		end
	elseif not ns.IsRunning() then
		text = "No session is running. Click the numbers to open the window"
	elseif not route then
		text = "New area: your route appears here once you have gathered a few times"
	end
	hud.message:SetText(text or "")
	hud.icon:SetShown(icon ~= nil)
	if icon then
		hud.icon:SetTexture(icon)
	end
	-- Together with its icon the text is centered.
	hud.message:SetPoint("TOP", hud.strip, "BOTTOM", icon and 15 or 0, -8)
end

local function UpdateNumbers()
	local session = ns.GetSession()
	FindLatest(session)
	hud.rate:SetText(ns.Money(session and session.goldPerHour or 0))
	hud.value:SetText(ns.Money(session and session.value or 0))
	hud.time:SetText(ns.Duration(session and session.seconds or 0))
	hud.timeLabel:SetText(session and session.paused and "Paused" or "Time")
	ShowMessage()
end

local function AddNumber(label, point, x, font)
	local title = hud.strip:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	title:SetPoint("TOPLEFT", hud.strip, point, x, -11)
	title:SetText(label)
	title:SetTextColor(GRAY, GRAY, GRAY)
	local number = hud.strip:CreateFontString(nil, "ARTWORK", font)
	number:SetPoint("BOTTOMLEFT", hud.strip, point == "TOPLEFT" and "BOTTOMLEFT" or "BOTTOM", x, 11)
	number:SetJustifyH("LEFT")
	return number, title
end

local function PaintStrip()
	if ns.IsSkinned() then
		hud.strip:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8X8",
			edgeFile = "Interface\\Buttons\\WHITE8X8",
			edgeSize = 1,
		})
		hud.strip:SetBackdropColor(0.086, 0.086, 0.098, 0.86)
		hud.strip:SetBackdropBorderColor(0, 0, 0, 1)
	else
		hud.strip:SetBackdrop({
			bgFile = "Interface\\Buttons\\WHITE8X8",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 14,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		hud.strip:SetBackdropColor(0.09, 0.082, 0.075, 0.86)
		hud.strip:SetBackdropBorderColor(0.6, 0.55, 0.49, 1)
	end
end

-- Runs again when EllesmereUI hands over its look or the accent changes.
local function Paint(r, g, b)
	PaintStrip()
	hud.r, hud.g, hud.b = r, g, b
	hud.rate:SetTextColor(r, g, b)
	for _, bar in ipairs(hud.corners) do
		bar:SetColorTexture(r, g, b, 1)
	end
end

local function Build()
	hud = CreateFrame("Frame", "FarmScoutHud", UIParent)
	hud:SetFrameStrata("BACKGROUND")
	hud:EnableMouse(false)
	hud:Hide()

	hud.shade = hud:CreateTexture(nil, "BACKGROUND")
	hud.shade:SetAllPoints()
	hud.shade:SetColorTexture(0.05, 0.08, 0.06, 0.26)

	-- Above the map, which sits one level over the HUD.
	hud.route = CreateFrame("Frame", nil, hud)
	hud.route:SetAllPoints()
	hud.route:SetFrameLevel(hud:GetFrameLevel() + 5)
	-- Below the lines, and cut off at the edge of the map
	local clip = CreateFrame("Frame", nil, hud)
	clip:SetAllPoints()
	clip:SetClipsChildren(true)
	clip:SetFrameLevel(hud:GetFrameLevel() + 2)
	hud.enemies = CreateFrame("Frame", nil, clip)
	hud.enemies:SetAllPoints()
	hud.enemies:SetFrameLevel(hud:GetFrameLevel() + 3)
	ringParts, steps, dashes = Pool(1.5, "BACKGROUND"), Pool(2, "BORDER"), Pool(2, "ARTWORK")
	hud.corners = {}
	for _, corner in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
		for _, size in ipairs({ { CORNER, CORNER_WIDTH }, { CORNER_WIDTH, CORNER } }) do
			local bar = hud.route:CreateTexture(nil, "OVERLAY")
			bar:SetPoint(corner)
			bar:SetSize(size[1], size[2])
			table.insert(hud.corners, bar)
		end
	end

	hud.strip = CreateFrame("Button", nil, hud, "BackdropTemplate")
	hud.strip:SetSize(STRIP_WIDTH, STRIP_HEIGHT)
	hud.strip:SetFrameStrata("LOW") -- Above the map, so that it gets the clicks
	hud.strip:SetClampedToScreen(true)
	hud.strip:SetMovable(true)
	hud.strip:RegisterForDrag("LeftButton")
	hud.strip:SetScript("OnDragStart", function(self)
		GameTooltip:Hide()
		self:StartMoving()
	end)
	hud.strip:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		self:SetUserPlaced(false) -- We remember the place ourselves
		local x = self:GetCenter()
		local middle = hud:GetCenter()
		ns.db.hudStrip = { x = x - middle, y = self:GetTop() - hud:GetBottom() }
		PlaceStrip()
	end)
	hud.strip:SetScript("OnClick", function()
		ns.Toggle()
	end)
	ns.UI.Tooltip(hud.strip, "FarmScout", "Click: open or close the window. Drag: move this strip.")
	PlaceStrip()
	hud.close = CreateFrame("Button", nil, hud.strip, "UIPanelCloseButton")
	hud.close:SetSize(22, 22)
	hud.close:SetPoint("TOPRIGHT", -3, -3)
	hud.close:SetScript("OnClick", function()
		ns.ToggleHud()
	end)
	ns.UI.Tooltip(hud.close, "Close the map HUD")
	ns.Style("closeButtons", hud.close)
	hud.rate = AddNumber("Gold per hour", "TOPLEFT", 20, "GameFontNormalHuge")
	hud.value = AddNumber("This session", "TOP", -40, "GameFontHighlightLarge")
	hud.time, hud.timeLabel = AddNumber("Time", "TOP", 120, "GameFontHighlightLarge")

	hud.message = hud:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
	hud.message:SetShadowOffset(1, -1)
	hud.icon = hud:CreateTexture(nil, "ARTWORK")
	hud.icon:SetSize(24, 24)
	hud.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	hud.icon:SetPoint("RIGHT", hud.message, "LEFT", -6, 0)

	ns.WithAccent(Paint)

	local untilNumbers = 0
	hud:SetScript("OnUpdate", function(_, elapsed)
		DrawMap()
		untilNumbers = untilNumbers - elapsed
		if untilNumbers <= 0 then
			untilNumbers = 1
			UpdateNumbers()
		end
	end)
end

function ns.IsHudShown()
	return ns.IsMapBorrowed()
end

local function Open()
	if FarmHud and FarmHud.IsShown and FarmHud:IsShown() then
		ns.Print("Close FarmHud first. Both need the game's minimap.")
		return
	elseif IsInInstance() then
		ns.Print("The map HUD is for farming outside, not for instances.")
		return
	end
	if not hud then
		Build()
	end
	local size, opacity, rotates, icons = MapOptions()
	SetHudSize(size)
	shownOptions = OptionsText()
	lastSession = nil
	wipe(trail) -- Where you went meanwhile isn't known
	hud:Show()
	ns.BorrowMap(hud, size, opacity, rotates, icons)
	DrawMap()
	UpdateNumbers()
end

local function Close()
	ns.ReturnMap()
	hud:Hide()
	-- The minimap button left itself alone while the map was away.
	ns.UpdateMinimapButton()
	-- EllesmereUI has more to put right on its map than can be read back, such as its mask.
	if _EMM_ApplyMinimap then
		_EMM_ApplyMinimap()
	end
end

function ns.ToggleHud()
	-- Some buttons on the minimap may not be moved in a fight, and the map with them.
	if InCombatLockdown() then
		isWaiting = not isWaiting
		if isWaiting then
			ns.Print(ns.IsHudShown() and "The map HUD closes after the fight." or "The map HUD opens after the fight.")
		else
			ns.Print("The map HUD stays as it is.")
		end
	elseif ns.IsHudShown() then
		Close()
	else
		Open()
	end
end

local function ApplyOptions()
	local size, opacity, rotates, icons = MapOptions()
	SetHudSize(size)
	ns.ChangeMap(size, opacity, rotates, icons)
end

ns.OnChange(function()
	isRouteOld = true
	if not ns.IsHudShown() then
		return
	end
	UpdateNumbers()
	-- Loot comes here too, and that doesn't change the map.
	local options = OptionsText()
	if options ~= shownOptions and not InCombatLockdown() then
		shownOptions = options
		ApplyOptions()
	end
end)

-- For Bindings.xml, which can only reach globals.
BINDING_NAME_FARMSCOUT_HUD = "FarmScout: open or close the map HUD"
function FarmScout_ToggleHud()
	ns.ToggleHud()
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_LOGOUT")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("UI_SCALE_CHANGED")
eventFrame:RegisterEvent("DISPLAY_SIZE_CHANGED")
eventFrame:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then
		ns.RestoreRotation() -- Only after a crash with the HUD open
		if EditModeManagerFrame then
			EditModeManagerFrame:HookScript("OnShow", function()
				if ns.IsHudShown() and not InCombatLockdown() then
					Close()
				end
			end)
		end
	elseif event == "PLAYER_LOGOUT" then
		ns.RestoreRotation()
	elseif event == "PLAYER_REGEN_ENABLED" and isWaiting then
		isWaiting = false
		ns.ToggleHud()
	elseif ns.IsHudShown() and not InCombatLockdown() then
		if IsInInstance() then
			Close()
		else
			ApplyOptions()
		end
	end
end)
