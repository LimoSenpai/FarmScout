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

local hud
local lines, usedLines = {}, 0
local route, routeMap, mapWidth, mapHeight
local isRouteOld = true
local isWaiting = false -- For the end of a fight, to open or close
local lastSession, lastCounts, latest = nil, {}, nil

local function IsSecret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

local function MapOptions()
	return math.floor(UIParent:GetHeight() * ns.GetSetting("hudMapSize") / 100),
		ns.GetSetting("hudMapOpacity") / 100, ns.GetSetting("hudRotate")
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

local function UpdateRoute(mapID)
	if mapID == routeMap and not isRouteOld then
		return
	end
	routeMap = mapID
	isRouteOld = false
	mapWidth, mapHeight = C_Map.GetMapWorldSize(mapID)
	if mapWidth and mapWidth > 0 and mapHeight > 0 then
		route = ns.BuildRoute(ns.GetSpots(mapID), mapWidth, mapHeight)
	else
		route = nil
	end
end

local function DrawDash(x1, y1, x2, y2)
	usedLines = usedLines + 1
	local line = lines[usedLines]
	if not line then
		line = hud.route:CreateLine(nil, "ARTWORK")
		line:SetThickness(2)
		lines[usedLines] = line
	end
	line:SetColorTexture(hud.r, hud.g, hud.b, 0.85)
	line:SetStartPoint("CENTER", hud.route, x1, y1)
	line:SetEndPoint("CENTER", hud.route, x2, y2)
	line:Show()
end

local function DrawRoute()
	local shownBefore = usedLines
	usedLines = 0
	local mapID, x, y = ns.GetPosition()
	if x then
		UpdateRoute(mapID)
		local radius = C_Minimap.GetViewRadius()
		local facing = ns.GetSetting("hudRotate") and GetPlayerFacing() or 0
		if route and radius and not IsSecret(radius) and radius > 0 and not IsSecret(facing) then
			local half = hud:GetWidth() / 2
			ns.EachDash(route, x * mapWidth, y * mapHeight, facing, half / radius, half, DrawDash)
		end
	else
		route, routeMap = nil, nil
	end
	for index = usedLines + 1, shownBefore do
		lines[index]:Hide()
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
		DrawRoute()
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
	local size, opacity, rotates = MapOptions()
	SetHudSize(size)
	lastSession = nil
	hud:Show()
	ns.BorrowMap(hud, size, opacity, rotates)
	DrawRoute()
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
	local size, opacity, rotates = MapOptions()
	SetHudSize(size)
	ns.ChangeMap(size, opacity, rotates)
end

local shownOptions
ns.OnChange(function()
	isRouteOld = true
	if not ns.IsHudShown() then
		return
	end
	UpdateNumbers()
	-- Loot comes here too, and that doesn't change the map.
	local options = strjoin(" ", tostringall(MapOptions()))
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
