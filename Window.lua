-- The tracker window: the running session, the best spots and the history.
local _, ns = ...

local WIDTH, HEIGHT, SIDE = 860, 480, 8
local PANEL_WIDTH = 290
local PANE_TOP, FOOTER = 126, 38
local HEADER_HEIGHT, ROW_HEIGHT = 27, 28
local PANEL_TITLE, PANEL_NOTE = 32, 44
local PANEL_BUTTON = 26 -- Room for the button below the note
local BAR_WIDTH = 110

local HEADER_GRAY = { 0.74, 0.74, 0.74 }
local GRAY = { 0.63, 0.63, 0.63 }
local QUESTION_MARK, COINS = 134400, 133784 -- INV_Misc_QuestionMark, INV_Misc_Coin_01

local UI = {}
ns.UI = UI

local window -- Made when it is first opened
local currentTab = "session"
local picked = {} -- By tab: the row in the side panel
local isRefreshing = false

-------------------------------------------------------------------------------
-- Numbers and names
-------------------------------------------------------------------------------

-- Whole gold for big amounts, the two biggest coins for small ones.
function ns.Money(copper)
	copper = math.floor(copper)
	local gold, silver = math.floor(copper / 10000), math.floor(copper / 100) % 100
	local goldText = BreakUpLargeNumbers(gold) .. " |cffffd35ag|r"
	if gold >= 100 then
		return goldText
	elseif gold > 0 then
		return ("%s %d |cffc7c7cfs|r"):format(goldText, silver)
	elseif silver > 0 then
		return ("%d |cffc7c7cfs|r %d |cffeda55fc|r"):format(silver, copper % 100)
	end
	return ("%d |cffeda55fc|r"):format(copper)
end

-- 42:18 while under an hour, then 3h 10m
function ns.Duration(seconds)
	local minutes = math.floor(seconds / 60)
	if minutes < 60 then
		return ("%d:%02d"):format(minutes, seconds % 60)
	end
	return ("%dh %02dm"):format(math.floor(minutes / 60), minutes % 60)
end

local function Day(time)
	local today = GetServerTime()
	if date("%Y%m%d", time) == date("%Y%m%d", today) then
		return "Today"
	elseif date("%Y%m%d", time) == date("%Y%m%d", today - 86400) then
		return "Yesterday"
	end
	return date("%d %b", time)
end

local function ZoneName(mapID)
	local info = mapID and C_Map.GetMapInfo(mapID)
	return info and info.name or "Unknown zone"
end

-- Links show their name in brackets.
local function NameOf(link)
	return link and link:match("|h%[(.-)%]|h")
end

-- The name, picture and link of an item that is known by its number. The game may still
-- have to load it, and then tells us with GET_ITEM_INFO_RECEIVED.
local function DescribeItem(itemID)
	local name, link = C_Item.GetItemInfo(itemID)
	return NameOf(link) or name or "Loading...", C_Item.GetItemIconByID(itemID) or QUESTION_MARK, link
end
ns.DescribeItem = DescribeItem

-------------------------------------------------------------------------------
-- Parts
-------------------------------------------------------------------------------

function UI.Text(parent, font, justify)
	local text = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlightSmall")
	text:SetJustifyH(justify or "LEFT")
	text:SetWordWrap(false)
	return ns.Style("text", text)
end

-- Makes a text smaller instead of cutting it off. Returns its size, up to 1.
local function Fit(text, width)
	text:SetTextScale(1)
	local needed = text:GetUnboundedStringWidth()
	local scale = needed > width and math.max(0.5, width / needed) or 1
	text:SetTextScale(scale)
	return scale
end
UI.Fit = Fit

function UI.Tooltip(frame, title, line)
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title, 1, 1, 1)
		if line then
			GameTooltip:AddLine(line, nil, nil, nil, true)
		end
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", GameTooltip_Hide)
end

function UI.Button(parent, label, width, onClick)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetSize(width, 22)
	button:SetText(label)
	button:SetScript("OnClick", onClick)
	return ns.Style("buttons", button)
end

function UI.Pane(parent)
	local pane = CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
	local fill = pane:CreateTexture(nil, "BACKGROUND", nil, 2)
	fill:SetColorTexture(0, 0, 0, 0.28)
	fill:SetAllPoints()
	return ns.Style("panes", pane)
end

function UI.Window(name, title, strata, glowSize)
	local frame = CreateFrame("Frame", name, UIParent, "ButtonFrameTemplate")
	frame.glowSize = glowSize
	ButtonFrameTemplate_HidePortrait(frame)
	ButtonFrameTemplate_HideButtonBar(frame)
	frame.Inset:Hide()
	frame:SetTitle(title)
	frame:SetFrameStrata(strata)
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	table.insert(UISpecialFrames, name) -- Closes with Escape
	return ns.Style("windows", frame)
end

-- A tab button. The open one stays lit with white text in the game's standard look, and
-- gets a line in the accent color with EllesmereUI's.
local function CreateTab(parent, label, onClick)
	local button = UI.Button(parent, label, 110, onClick)
	button:SetHeight(24)
	local holder = CreateFrame("Frame", nil, button)
	holder:SetAllPoints()
	local line = holder:CreateTexture(nil, "OVERLAY")
	line:SetPoint("BOTTOMLEFT", 1, 0)
	line:SetPoint("BOTTOMRIGHT", -1, 0)
	line:SetHeight(2)

	local isOpen = false
	local function Paint()
		local isLit = isOpen and not ns.IsSkinned()
		line:SetShown(isOpen and ns.IsSkinned())
		button:SetNormalFontObject(isLit and "GameFontHighlight" or "GameFontNormal")
		if isLit then
			button:LockHighlight()
		else
			button:UnlockHighlight()
		end
	end
	function button:SetOpen(open)
		isOpen = open
		Paint()
	end
	-- Runs again when EllesmereUI hands us its look
	ns.WithAccent(function(r, g, b)
		line:SetColorTexture(r, g, b)
		Paint()
	end)
	return button
end

-------------------------------------------------------------------------------
-- Tables
-------------------------------------------------------------------------------

local function Place(text, column, parent)
	if column.left then
		text:SetPoint("LEFT", parent, "LEFT", column.left, 0)
	else
		text:SetPoint("RIGHT", parent, "RIGHT", -column.right, 0)
	end
end

local function CreateRow(list, index)
	local row = CreateFrame("Button", nil, list.content)
	row:SetHeight(ROW_HEIGHT)
	row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
	row:SetPoint("TOPRIGHT", 0, -(index - 1) * ROW_HEIGHT)
	local hover = row:CreateTexture(nil, "HIGHLIGHT")
	hover:SetColorTexture(1, 1, 1, 0.08)
	hover:SetAllPoints()
	row.selected = row:CreateTexture(nil, "BACKGROUND")
	row.selected:SetAllPoints()
	local line = row:CreateTexture(nil, "BORDER")
	line:SetColorTexture(1, 1, 1, 0.07)
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	line:SetHeight(1)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(16, 16)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	row.icon:SetPoint("LEFT", 10, 0)
	row.bar = row:CreateTexture(nil, "ARTWORK")
	row.bar:SetHeight(10)
	ns.WithAccent(function(r, g, b)
		row.selected:SetColorTexture(r, g, b, 0.15)
		row.bar:SetColorTexture(r, g, b)
	end)

	row.cells = {}
	for i, column in ipairs(list.columns) do
		local cell = UI.Text(row, "GameFontHighlight", column.left and "LEFT" or "RIGHT")
		Place(cell, column, row)
		row.cells[i] = cell
	end

	row:SetScript("OnEnter", function(self)
		if self.link then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetHyperlink(self.link)
			GameTooltip:Show()
		end
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnClick", function(self)
		if list.onPick and self.key then
			list.onPick(self.key)
		end
	end)
	return row
end

-- A list with gray headers above a thin line. Each column has a label, and either left or
-- right: how far it is from that side. A column with hasBar starts with a bar.
-- top and bottom: the space that the pane keeps free for other things.
-- height: of the pane, if it isn't in the tracker window.
local function CreateTable(pane, columns, top, bottom, height)
	local list = { columns = columns, rows = {} }
	local header = CreateFrame("Frame", nil, pane)
	header:SetPoint("TOPLEFT", 1, -top)
	header:SetPoint("TOPRIGHT", -1, -top)
	header:SetHeight(HEADER_HEIGHT)
	list.labels = {}
	for i, column in ipairs(columns) do
		local label = UI.Text(header, nil, column.left and "LEFT" or "RIGHT")
		Place(label, column, header)
		label:SetText(column.label)
		label:SetTextColor(unpack(HEADER_GRAY))
		list.labels[i] = label
	end
	local line = header:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 1, 1, 0.12)
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	line:SetHeight(1)

	list.empty = UI.Text(pane, nil)
	list.empty:SetPoint("TOPLEFT", 10, -top - HEADER_HEIGHT - 10)
	list.empty:SetPoint("RIGHT", -10, 0)
	list.empty:SetWordWrap(true)
	list.empty:SetTextColor(unpack(GRAY))

	local scroll = CreateFrame("ScrollFrame", nil, pane, "ScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 1, -top - HEADER_HEIGHT)
	scroll:SetPoint("BOTTOMRIGHT", -1, bottom + 1)
	list.scroll = scroll
	list.content = CreateFrame("Frame", nil, scroll)
	list.content:SetSize(1, 1)
	scroll:SetScrollChild(list.content)
	local bar = scroll.ScrollBar
	if bar then
		bar:ClearAllPoints()
		bar:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", -5, -5)
		bar:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", -5, 5)
		ns.Style("scrollBars", bar)
	end

	function list:SetBottom(space)
		bottom = space
		scroll:SetPoint("BOTTOMRIGHT", -1, bottom + 1)
	end

	-- entries: what to show in each row. key: what a click picks, cells: the texts,
	-- icon and link: of an item, bar: 0 to 1.
	-- width: of the pane, which can change with the side panel.
	function list:Show(entries, width, pickedKey, emptyText)
		local viewHeight = (height or HEIGHT - PANE_TOP - FOOTER) - top - bottom - HEADER_HEIGHT - 1
		local isLong = #entries * ROW_HEIGHT > viewHeight
		width = width - 2 - (isLong and 18 or 0)
		header:SetPoint("TOPRIGHT", isLong and -19 or -1, -top)
		self.content:SetSize(width, math.max(#entries * ROW_HEIGHT, 1))
		if bar then
			bar:SetShown(isLong)
		end
		if not isLong then
			scroll:SetVerticalScroll(0)
		end

		local smallest = 1 -- Of the first column, which has one size in all rows
		for i, entry in ipairs(entries) do
			local row = self.rows[i]
			if not row then
				row = CreateRow(self, i)
				self.rows[i] = row
			end
			row.key, row.link = entry.key, entry.link
			row.selected:SetShown(entry.key ~= nil and entry.key == pickedKey)
			row.icon:SetShown(entry.icon ~= nil)
			row.icon:SetTexture(entry.icon)
			row.bar:SetShown(entry.bar ~= nil)
			for c, column in ipairs(columns) do
				local cell = row.cells[c]
				cell:SetText(entry.cells[c])
				if column.left then
					local left = column.left
					if c == 1 and entry.icon then
						left = left + 24
					elseif column.hasBar and entry.bar then
						local length = math.max(BAR_WIDTH * entry.bar, 1)
						row.bar:SetPoint("LEFT", left, 0)
						row.bar:SetWidth(length)
						left = left + length + 8
					end
					cell:SetPoint("LEFT", row, "LEFT", left, 0)
					-- Up to the next column, or to the text of one that is at the right
					local nextColumn, limit = columns[c + 1], width - 10
					if nextColumn and nextColumn.left then
						limit = nextColumn.left - 10
					elseif nextColumn then
						limit = width - nextColumn.right - nextColumn.space
					end
					local scale = Fit(cell, limit - left)
					if c == 1 then
						smallest = math.min(smallest, scale)
					end
				end
			end
			row:Show()
		end
		for i = 1, #entries do
			self.rows[i].cells[1]:SetTextScale(smallest)
		end
		for i = #entries + 1, #self.rows do
			self.rows[i]:Hide()
		end
		self.empty:SetShown(#entries == 0)
		self.empty:SetText(emptyText or "")
	end
	return list
end
UI.Table = CreateTable

-------------------------------------------------------------------------------
-- What the tabs show
-------------------------------------------------------------------------------

local function ItemIcon(item)
	return item.id and C_Item.GetItemIconByID(item.id) or QUESTION_MARK
end

-- The running session. Without one, the last that was saved.
local function LatestSession()
	local running = ns.GetSession()
	if running then
		return running, true
	end
	local history = ns.GetHistory()
	local last = history[#history]
	return last and ns.Summarize(last), false
end

local function SessionEntries(session, isShort)
	local entries = {}
	for _, item in ipairs(session and session.items or {}) do
		local name = NameOf(item.link) or "Unknown item"
		local cells
		if isShort then
			cells = { BreakUpLargeNumbers(item.count) .. " " .. name, ns.Money(item.value) }
		else
			cells = {
				name,
				BreakUpLargeNumbers(item.count),
				item.price and ns.Money(item.price) or "?",
				ns.Money(item.value),
			}
		end
		table.insert(entries, { icon = ItemIcon(item), link = item.link, cells = cells })
	end
	if session and session.money > 0 then
		local value = ns.Money(session.money)
		table.insert(entries, { icon = COINS, cells = isShort and { "Looted gold", value } or { "Looted gold", "", "", value } })
	end
	return entries
end

-- A tab has either columns for a table, or Build(pane), Paint() and GetWindowSize() for
-- something else, such as RouteTab.lua and WarbankTab.lua.
local tabs = {}
ns.tabs = tabs

tabs.session = {
	label = "This session",
	columns = {
		{ label = "Loot", left = 10 },
		{ label = "Amount", right = 310, space = 80 },
		{ label = "Price each", right = 160, space = 130 },
		{ label = "Value", right = 10, space = 130 },
	},
	GetEntries = function()
		return SessionEntries((LatestSession()))
	end,
	GetEmptyText = function()
		return ns.IsRunning() and "Nothing looted yet. Go gather or loot something."
			or "No session yet. Click Start session, then go farming."
	end,
}

tabs.spots = {
	label = "Best spots",
	columns = {
		{ label = "Spot", left = 10 },
		{ label = "Gold per hour", left = 190, hasBar = true },
		{ label = "Visits", right = 100, space = 50 },
		{ label = "Time there", right = 10, space = 80 },
	},
	emptyText = "No spots yet. FarmScout remembers where you loot during a session.",
	GetEntries = function(self)
		self.areas = {}
		local entries = {}
		local best
		for _, area in ipairs(ns.GetBestAreas()) do
			self.areas[area.key] = area
			best = best or area.goldPerHour
			table.insert(entries, {
				key = area.key,
				bar = area.goldPerHour and best > 0 and area.goldPerHour / best or nil,
				cells = {
					("%s |cffa1a1a1%d, %d|r"):format(ZoneName(area.mapID), area.x, area.y),
					area.goldPerHour and ns.Money(area.goldPerHour) or "|cffa1a1a1Too early to tell|r",
					area.visits,
					ns.Duration(area.seconds),
				},
			})
		end
		return entries
	end,
	GetDetails = function(self, key)
		local area = self.areas[key]
		if not area then
			return nil
		end
		-- Per hour once that says something, otherwise everything so far
		local factor = area.goldPerHour and 3600 / area.seconds or 1
		local entries = {}
		for _, item in ipairs(area.items) do
			local name, icon, link = DescribeItem(item.id)
			table.insert(entries, {
				icon = icon,
				link = link,
				cells = {
					BreakUpLargeNumbers(math.floor(item.count * factor + 0.5)) .. " " .. name,
					ns.Money(item.value * factor),
				},
			})
		end
		if area.money > 0 then
			table.insert(entries, { icon = COINS, cells = { "Looted gold", ns.Money(area.money * factor) } })
		end
		return {
			title = ("%s %d, %d"):format(ZoneName(area.mapID), area.x, area.y),
			header = area.goldPerHour and "Per hour here" or "Looted here so far",
			entries = entries,
			place = area,
			note = (area.visits == 1 and "One visit" or ("Average of %d visits"):format(area.visits))
				.. ", last on " .. date("%d %B", area.last)
				.. (area.goldPerHour and "" or ". Gold per hour shows after 3 minutes here."),
		}
	end,
}

tabs.history = {
	label = "History",
	columns = {
		{ label = "Session", left = 10 },
		{ label = "Zone", left = 100 },
		{ label = "Time", right = 250, space = 70 },
		{ label = "Value", right = 130, space = 110 },
		{ label = "Gold per hour", right = 10, space = 110 },
	},
	emptyText = "No finished sessions yet.",
	GetEntries = function(self)
		self.sessions = {}
		local entries = {}
		local history = ns.GetHistory()
		for i = #history, 1, -1 do
			local session = ns.Summarize(history[i])
			-- Two characters can't start in the same second.
			self.sessions[session.startedAt] = session
			table.insert(entries, {
				key = session.startedAt,
				cells = {
					Day(session.startedAt),
					ZoneName(session.mapID),
					ns.Duration(session.seconds),
					ns.Money(session.value),
					ns.Money(session.goldPerHour),
				},
			})
		end
		return entries
	end,
	GetDetails = function(self, key)
		local session = self.sessions[key]
		if not session then
			return nil
		end
		local color = session.class and C_ClassColor.GetClassColor(session.class)
		local name = color and color:WrapTextInColorCode(session.character) or session.character
		return {
			title = Day(session.startedAt) .. ", " .. date("%H:%M", session.startedAt),
			header = "Loot",
			entries = SessionEntries(session, true),
			note = name .. " – " .. session.realm
				.. (session.knowledge > 0 and "\nKnowledge items: " .. session.knowledge or ""),
		}
	end,
}

local ORDER = { "session", "spots", "route", "warbank", "history" }

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------

local function CreateNumber(left, label, font)
	local caption = UI.Text(window, "GameFontHighlight")
	caption:SetPoint("TOPLEFT", left, -34)
	caption:SetText(label)
	caption:SetTextColor(unpack(GRAY))
	local number = UI.Text(window, font)
	number:SetPoint("LEFT", window, "TOPLEFT", left, -66)
	return number
end

local function Pick(key)
	-- Clicking the picked row again closes the side panel.
	picked[currentTab] = key ~= picked[currentTab] and key or nil
	ns.Refresh()
end

local function BuildPanel()
	local panel = UI.Pane(window)
	panel:SetWidth(PANEL_WIDTH)
	panel:SetPoint("TOPRIGHT", -SIDE, -PANE_TOP)
	panel:SetPoint("BOTTOMRIGHT", -SIDE, FOOTER)
	panel.title = UI.Text(panel, "GameFontNormal")
	panel.title:SetPoint("LEFT", panel, "TOPLEFT", 10, -PANEL_TITLE / 2)
	ns.WithAccent(function(r, g, b)
		panel.title:SetTextColor(r, g, b)
	end)
	local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
	close:SetSize(22, 22)
	close:SetPoint("TOPRIGHT", -5, -5)
	close:SetScript("OnClick", function()
		Pick(nil)
	end)
	ns.Style("closeButtons", close)
	panel.list = CreateTable(panel, {
		{ label = "", left = 10 },
		{ label = "Value", right = 10, space = 80 },
	}, PANEL_TITLE, PANEL_NOTE)
	panel.note = UI.Text(panel)
	panel.note:SetWidth(PANEL_WIDTH - 20)
	panel.note:SetWordWrap(true)
	panel.note:SetTextColor(unpack(GRAY))
	panel.waypoint = UI.Button(panel, "Set waypoint", PANEL_WIDTH - 20, function()
		local place = panel.place
		ns.ToggleWaypoint(place.mapID, place.x, place.y)
		ns.Refresh()
	end)
	panel.waypoint:SetPoint("BOTTOM", 0, 8)
	UI.Tooltip(panel.waypoint, "Waypoint", "Marks this spot on the map and in the world, and shows how far away it is. The game has one waypoint, so this replaces yours.")
	return panel
end

local isEnlarged = false

-- Enlarged, it is in the middle of the screen. After that, it goes back to its place.
local function PlaceWindow()
	window:ClearAllPoints()
	if not isEnlarged and ns.db.left and ns.db.top then
		window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", ns.db.left, ns.db.top)
	else
		window:SetPoint("CENTER")
	end
end

-- The numbers at the top. They run on between two pieces of loot.
local function PaintNumbers()
	local session = LatestSession()
	local gathered = 0
	for _, item in ipairs(session and session.items or {}) do
		gathered = gathered + item.count
	end
	window.rate:SetText(ns.Money(session and session.goldPerHour or 0))
	window.value:SetText(ns.Money(session and session.value or 0))
	window.time:SetText(ns.Duration(session and session.seconds or 0))
	window.gathered:SetText(BreakUpLargeNumbers(gathered))
	window.knowledge:SetText(session and session.knowledge or 0)
end

local function Build()
	window = UI.Window("FarmScoutWindow", "FarmScout", "HIGH", 260)
	window:Hide()
	window:SetSize(WIDTH, HEIGHT)
	PlaceWindow()
	window:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if self:GetLeft() and not isEnlarged then
			ns.db.left, ns.db.top = self:GetLeft(), self:GetTop()
			PlaceWindow()
		end
	end)

	local options = CreateFrame("Button", nil, window)
	options:SetSize(16, 16)
	options:SetPoint("TOPRIGHT", -32, -4)
	options:SetFrameLevel(window.CloseButton:GetFrameLevel() + 1)
	local cog = options:CreateTexture(nil, "ARTWORK")
	cog:SetTexture(ns.MEDIA .. "options.png")
	cog:SetVertexColor(0.65, 0.65, 0.65)
	cog:SetAllPoints()
	options:SetScript("OnClick", ns.ToggleOptions)
	UI.Tooltip(options, "Options")

	window.rate = CreateNumber(14, "Gold per hour", "GameFontNormalHuge")
	ns.WithAccent(function(r, g, b)
		window.rate:SetTextColor(r, g, b)
	end)
	window.value = CreateNumber(184, "Session value", "GameFontHighlightLarge")
	window.time = CreateNumber(334, "Time", "GameFontHighlightLarge")
	window.gathered = CreateNumber(444, "Gathered", "GameFontHighlightLarge")
	window.knowledge = CreateNumber(544, "Knowledge items", "GameFontHighlightLarge")
	window.state = UI.Text(window, "GameFontHighlight", "RIGHT")
	window.state:SetPoint("TOPRIGHT", -14, -34)
	window.state:SetTextColor(unpack(GRAY))

	for i, key in ipairs(ORDER) do
		local tab = tabs[key]
		tab.button = CreateTab(window, tab.label, function()
			ns.Open(key)
		end)
		tab.button:SetPoint("TOPLEFT", SIDE + 4 + (i - 1) * 114, -94)
		tab.pane = tab.Build and CreateFrame("Frame", nil, window) or UI.Pane(window)
		tab.pane:SetPoint("TOPLEFT", SIDE, -PANE_TOP)
		if tab.Build then
			tab.pane:SetPoint("BOTTOMRIGHT", -SIDE, FOOTER)
			tab:Build(tab.pane)
		else
			tab.list = CreateTable(tab.pane, tab.columns, 0, 0)
			tab.list.onPick = Pick
		end
	end
	window.panel = BuildPanel()
	window.hud = UI.Button(window, "Map HUD", 90, ns.ToggleHud)
	window.hud:SetPoint("TOPRIGHT", -SIDE, -94)
	UI.Tooltip(window.hud, "Map HUD", "A map around your character with herbs, ore and your route. Click again to close it.")
	window.share = UI.Button(window, "Share my spots", 130, ns.ToggleShare)
	window.share:SetPoint("RIGHT", window.hud, "LEFT", -6, 0)
	window.share:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Share my spots", 1, 1, 1)
		GameTooltip:AddLine("Send where you found herbs and ore, for the map that comes with FarmScout. " .. ns.UnsharedText(), nil, nil, nil, true)
		GameTooltip:Show()
	end)
	window.share:SetScript("OnLeave", GameTooltip_Hide)

	window.new = UI.Button(window, "New session", 110, function()
		if ns.IsRunning() then
			ns.FinishSession()
		end
		ns.StartSession()
		ns.Open("session")
	end)
	window.new:SetPoint("BOTTOMRIGHT", -SIDE, 8)
	window.stop = UI.Button(window, "Stop", 80, ns.FinishSession)
	window.stop:SetPoint("RIGHT", window.new, "LEFT", -6, 0)
	window.pause = UI.Button(window, "Pause", 80, ns.TogglePause)
	window.pause:SetPoint("RIGHT", window.stop, "LEFT", -6, 0)
	window.prices = UI.Text(window)
	window.prices:SetPoint("BOTTOMLEFT", 14, 13)
	window.prices:SetTextColor(unpack(GRAY))

	local wait = 1
	window:SetScript("OnUpdate", function(_, elapsed)
		wait = wait - elapsed
		if wait <= 0 then
			wait = 1
			if ns.IsCounting() then
				PaintNumbers()
			end
		end
	end)
	window:SetScript("OnShow", ns.Refresh)
end

local function PricesText(session, isRunning)
	if session and session.hasMarketPrices then
		return session.hasVendorPrices and "Prices from MarketKeeper, or what a vendor pays where it has none"
			or "Prices from MarketKeeper"
	end
	if session and not isRunning then
		return "This session counted its items at what a vendor pays"
	end
	return "Items count at what a vendor pays, as there are no Auction House prices yet"
end

-- Draws everything again. Does nothing while the window is closed.
function ns.Refresh()
	if not window or not window:IsShown() then
		return
	end
	local session, isRunning = LatestSession()
	PaintNumbers()
	window.state:SetText(isRunning and (session.paused == "instance" and "Paused in the instance"
		or session.paused and "Paused" or "Session running")
		or session and "Last session" or "")
	window.pause:SetShown(isRunning)
	window.pause:SetText(isRunning and session.paused and "Resume" or "Pause")
	window.stop:SetShown(isRunning)
	window.new:SetText(isRunning and "New session" or "Start session")
	window.prices:SetText(PricesText(session, isRunning))
	tabs.session.button:SetText((isRunning or not session) and "This session" or "Last session")

	for key, tab in pairs(tabs) do
		tab.button:SetOpen(key == currentTab)
		tab.pane:SetShown(key == currentTab)
	end
	window.share:SetShown(currentTab == "route")
	local tab, panel = tabs[currentTab], window.panel
	local width, height = WIDTH, HEIGHT
	if tab.GetWindowSize then
		width, height = tab:GetWindowSize()
	end
	window:SetSize(width, height)
	if (width > WIDTH) ~= isEnlarged then
		isEnlarged = width > WIDTH
		PlaceWindow()
	end
	if tab.Paint then
		panel:Hide()
		tab:Paint()
		return
	end
	local entries = tab:GetEntries()
	local key = picked[currentTab]
	local details = key and tab:GetDetails(key)
	if not details then
		picked[currentTab] = nil
	end

	local width = WIDTH - 2 * SIDE - (details and PANEL_WIDTH + SIDE or 0)
	tab.pane:SetPoint("BOTTOMRIGHT", window, "BOTTOMLEFT", SIDE + width, FOOTER)
	tab.list:Show(entries, width, picked[currentTab], tab.emptyText or tab.GetEmptyText())
	panel:SetShown(details ~= nil)
	if details then
		panel.title:SetText(details.title)
		Fit(panel.title, PANEL_WIDTH - 50)
		panel.list.labels[1]:SetText(details.header)
		local place = details.place
		panel.place = place
		panel.waypoint:SetShown(place ~= nil)
		if place then
			panel.waypoint:SetText(ns.IsWaypointAt(place.mapID, place.x, place.y) and "Remove waypoint" or "Set waypoint")
		end
		local space = place and PANEL_BUTTON or 0
		panel.list:SetBottom(PANEL_NOTE + space)
		panel.note:SetPoint("LEFT", panel, "BOTTOMLEFT", 10, PANEL_NOTE / 2 + space)
		panel.list:Show(details.entries, PANEL_WIDTH, nil, "Nothing here.")
		panel.note:SetText(details.note)
	end
end

function ns.Open(tab)
	if not window then
		Build()
	end
	currentTab = tab or currentTab
	if window:IsShown() then
		ns.Refresh()
	else
		window:Show() -- Refreshes
	end
	window:Raise()
end

function ns.Toggle()
	if window and window:IsShown() then
		window:Hide()
	else
		ns.Open()
	end
end

-- Stops the session and says in the chat what became of it.
function ns.FinishSession()
	local session, isKept = ns.StopSession()
	if not session then
		ns.Print("No session is running.")
	elseif isKept then
		local summary = ns.Summarize(session)
		ns.Print(("Session saved: %s in %s, %s per hour."):format(ns.Money(summary.value),
			ns.Duration(summary.seconds), ns.Money(summary.goldPerHour)))
	else
		ns.Print("Session stopped. Nothing was looted, so it isn't saved.")
	end
end

-- Loot and item names arrive one at a time; draw once per burst.
local function RefreshSoon()
	if isRefreshing or not window or not window:IsShown() then
		return
	end
	isRefreshing = true
	C_Timer.After(0.1, function()
		isRefreshing = false
		ns.Refresh()
	end)
end

ns.OnChange(RefreshSoon)
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
eventFrame:RegisterEvent("USER_WAYPOINT_UPDATED")
eventFrame:SetScript("OnEvent", RefreshSoon)
