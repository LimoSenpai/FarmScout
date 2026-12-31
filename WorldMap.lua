-- The route on the game's own map, with a button below the game's tabs beside the map that
-- opens a menu to choose what to see. It only adds frames of its own and looks at the map
-- while it is open, without changing anything there, so that it stays out of the way of the
-- game and of other addons.
local _, ns = ...

local TAB_ART = "questlog-tab-side" -- The game's picture for these tabs

local view, button
local isOld = true -- Something changed since the last drawing
local drawnMap, drawnScale, drawnWidth
local tabBeside -- The game's lowest tab while the button is below it

ns.OnChange(function()
	isOld = true
end)

local function OpenMenu(owner)
	GameTooltip:Hide()
	MenuUtil.CreateContextMenu(owner, function(_, menu)
		menu:CreateTitle("FarmScout")
		for _, entry in ipairs({
			{ "Show route", "worldMapRoute" },
			{ "Show enemy areas", "routeEnemies" },
			{ "Show all spots", "worldMapSpots" },
		}) do
			menu:CreateCheckbox(entry[1], function()
				return ns.GetSetting(entry[2])
			end, function()
				ns.SetSetting(entry[2], not ns.GetSetting(entry[2]))
			end)
		end
		menu:CreateDivider()
		menu:CreateTitle("Route for")
		local kinds = ns.FindSetting("routeKind")
		for _, kind in ipairs(kinds.choices) do
			menu:CreateRadio(kinds.names[kind], function()
				return ns.GetSetting("routeKind") == kind
			end, function()
				ns.SetSetting("routeKind", kind)
			end)
		end
		menu:CreateDivider()
		menu:CreateButton("Open the Route tab", function()
			ns.Open("route")
		end)
		menu:CreateButton("Options", ns.ToggleOptions)
	end)
end

local function ShowTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText("FarmScout", 1, 1, 1)
	local route = drawnMap and ns.GetRoute(drawnMap)
	if route then
		GameTooltip:AddLine(("Your route here goes through %d areas."):format(#route.stops), 1, 1, 1)
	else
		GameTooltip:AddLine("There is no route here yet. It needs three areas in a zone where you gathered.", 1, 1, 1, true)
	end
	GameTooltip:AddLine("Click: choose what the map shows")
	GameTooltip:Show()
end

local function CreateButton()
	button = CreateFrame("Button", nil, WorldMapFrame.ScrollContainer)
	button.tile = button:CreateTexture(nil, "BACKGROUND")
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetTexture(ns.MEDIA .. "minimap.tga")
	button.icon:SetPoint("CENTER")
	local hover = button:CreateTexture(nil, "HIGHLIGHT")
	hover:SetColorTexture(1, 1, 1, 0.12)
	hover:SetAllPoints(button.tile)
	button:SetScript("OnClick", OpenMenu)
	button:SetScript("OnEnter", ShowTooltip)
	button:SetScript("OnLeave", GameTooltip_Hide)
end

-- The two lowest of the game's tabs, while they are in view
local function LowestTabs()
	local quests = QuestMapFrame
	if not quests or not quests:IsVisible() then
		return nil
	end
	local lowest, above
	for _, name in ipairs({ "QuestsTab", "EventsTab", "MapLegendTab" }) do
		local tab = quests[name]
		if tab and tab:IsVisible() then
			lowest, above = tab, lowest
		end
	end
	return lowest, above
end

local function PlaceButton()
	local tab, above = LowestTabs()
	if tab == tabBeside and button.isPlaced then
		return
	end
	tabBeside = tab
	button.isPlaced = true
	button:ClearAllPoints()
	button.tile:ClearAllPoints()
	local width, height = 34, 34
	if tab then
		width, height = tab:GetSize()
		-- As far below as the tabs are from each other
		local step = above and above:GetTop() and tab:GetTop() and above:GetTop() - tab:GetTop() or height + 3
		button:SetParent(QuestMapFrame)
		button:SetFrameLevel(tab:GetFrameLevel())
		button:SetPoint("TOPLEFT", tab, "TOPLEFT", 0, -step)
	else
		-- Without the quest list there are no tabs. Then it is on the map, below the round buttons.
		local container = WorldMapFrame.ScrollContainer
		button:SetParent(container)
		button:SetFrameLevel(9000) -- Above the icons on the map
		button:SetPoint("TOPRIGHT", container, "TOPRIGHT", -4, -80)
	end
	button:SetSize(width, height)
	local size = math.min(width, height)
	button.icon:SetSize(size * 0.6, size * 0.6)
	if tab and not ns.IsSkinned() and C_Texture.GetAtlasInfo(TAB_ART) then
		button.tile:SetAtlas(TAB_ART)
		button.tile:SetAllPoints()
	else
		button.tile:SetColorTexture(0.05, 0.05, 0.06, 0.9)
		button.tile:SetPoint("CENTER")
		button.tile:SetSize(size, size)
	end
end

-- Just below the arrow of the player and the party, above the other icons
local function ViewLevel()
	local manager = WorldMapFrame.GetPinFrameLevelsManager and WorldMapFrame:GetPinFrameLevelsManager()
	local level = manager and manager.GetValidFrameLevel and manager:GetValidFrameLevel("PIN_FRAME_LEVEL_GROUP_MEMBER")
	return level and math.max(level - 1, 1) or 2100
end

local function Draw(mapID, canvas, scale)
	local isOn = ns.GetSetting("worldMap")
	button:SetShown(isOn)
	local showRoute = ns.GetSetting("worldMapRoute")
	local hasSomething = isOn and mapID ~= nil
		and (ns.HasSpots(ns.GetMainMap(mapID)) or showRoute and ns.GetRoute(mapID) ~= nil)
	view:SetShown(hasSomething)
	if hasSomething then
		-- The game zooms by scaling the map. Undone here, so that lines keep their thickness.
		view:SetScale(1 / scale)
		view:Draw(mapID, canvas:GetWidth() * scale, canvas:GetHeight() * scale, {
			route = showRoute,
			enemies = ns.GetSetting("routeEnemies"),
			spots = ns.GetSetting("worldMapSpots"),
		})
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
		if scale <= 0 or width <= 0 then
			return -- Not laid out yet
		end
		if not button then
			view = ns.CreateRouteView(canvas)
			view:SetPoint("TOPLEFT")
			view:SetFrameLevel(ViewLevel())
			CreateButton()
		end
		PlaceButton()
		if isOld or mapID ~= drawnMap or scale ~= drawnScale or width ~= drawnWidth then
			isOld, drawnMap, drawnScale, drawnWidth = false, mapID, scale, width
			Draw(mapID, canvas, scale)
		end
	end)
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", Start)
