-- The lists of what crafters take out of the warband bank, one for each profession. At the
-- left is what is in the bank, or was at the last visit, and at the right the list. It is
-- for every character that has the profession at the highest level.
local _, ns = ...

local UI = ns.UI
local WIDTH, HEIGHT, MARGIN, GAP = 720, 440, 10, 12
local PANE_TOP, FOOTER = 74, 42
local PANE_WIDTH = (WIDTH - 2 * MARGIN - GAP) / 2
local PANE_HEIGHT = HEIGHT - PANE_TOP - FOOTER
local MAX_AMOUNT = 9999
local DEFAULT_AMOUNT = 100
local GRAY = { 0.63, 0.63, 0.63 }

local window -- Made when it is first opened
local search = ""
local picked -- The profession whose list is shown

-- An item is on the picked list with the amount to have in the bags. Nil takes it off.
function ns.SetTakeOut(itemID, amount)
	ns.GetTakeOut(picked)[itemID] = amount and math.min(math.max(math.floor(amount), 1), MAX_AMOUNT) or nil
	ns.RefreshTakeOut()
end

-- One stack to start with, but not more than the usual amount
local function Add(itemID)
	if not ns.GetTakeOut(picked)[itemID] then
		ns.SetTakeOut(itemID, math.min(C_Item.GetItemMaxStackSizeByID(itemID) or 1, DEFAULT_AMOUNT))
	end
end

local function AddBox(parent, width)
	local pane = UI.Pane(parent)
	pane:SetSize(width, 22)
	local box = CreateFrame("EditBox", nil, pane)
	box:SetPoint("TOPLEFT", 7, 0)
	box:SetPoint("BOTTOMRIGHT", -7, 0)
	box:SetFontObject("GameFontHighlight")
	box:SetAutoFocus(false)
	box:SetScript("OnEscapePressed", box.ClearFocus)
	box:SetScript("OnEnterPressed", box.ClearFocus)
	pane.box = box
	return pane
end

local function AddHeading(x, line)
	local title = UI.Text(window, "GameFontHighlight")
	title:SetPoint("TOPLEFT", x, -34)
	local note = UI.Text(window)
	note:SetPoint("TOPLEFT", x, -52)
	note:SetText(line)
	note:SetTextColor(unpack(GRAY))
	return title, note
end

-- Things from the bags or the bank can be dropped on the list.
local function OnDrop()
	local kind, itemID = GetCursorInfo()
	if kind == "item" then
		ClearCursor()
		Add(itemID)
	end
end

-- The amount and the button to take an item off, in a row of the right list
local function AddControls(row)
	row.amount = AddBox(row, 54)
	row.amount:SetPoint("RIGHT", -34, 0)
	local box = row.amount.box
	box:SetNumeric(true)
	box:SetMaxLetters(4)
	box:SetJustifyH("RIGHT")
	box:SetScript("OnEditFocusGained", function(self)
		self:HighlightText()
	end)
	box:SetScript("OnEditFocusLost", function(self)
		self:HighlightText(0, 0)
		-- Emptied or 0: as it was. The cross takes an item off.
		local amount = tonumber(self:GetText()) or 0
		if row.itemID and ns.GetTakeOut(picked)[row.itemID] then
			ns.SetTakeOut(row.itemID, amount > 0 and amount or ns.GetTakeOut(picked)[row.itemID])
		end
	end)
	UI.Tooltip(box, "Up to", "How many of this item to have in the bags. When a crafter opens a bank, FarmScout takes out what is missing.")
	row.remove = CreateFrame("Button", nil, row, "UIPanelCloseButton")
	row.remove:SetSize(20, 20)
	row.remove:SetPoint("RIGHT", -8, 0)
	row.remove:SetScript("OnClick", function()
		box:ClearFocus()
		ns.SetTakeOut(row.itemID, nil)
	end)
	ns.Style("closeButtons", row.remove)
	row:SetScript("OnReceiveDrag", OnDrop)
end

local function NameOf(craft)
	local name = C_TradeSkillUI.GetTradeSkillDisplayName(craft.id)
	return name and name ~= "" and name or craft.name
end

local function Pick(craftID)
	-- An amount that is being typed belongs to the list before
	for _, row in ipairs(window.list.rows) do
		row.amount.box:ClearFocus()
	end
	picked = craftID
	ns.RefreshTakeOut()
end

-- One button for each profession, above the list
local function AddCrafts(right)
	window.crafts = {}
	for i, craft in ipairs(ns.CRAFTS) do
		local button = CreateFrame("Button", nil, window)
		button:SetSize(20, 20)
		button:SetPoint("TOPRIGHT", right - (#ns.CRAFTS - i) * 24, -30)
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetTexture("Interface\\Icons\\" .. craft.icon)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		icon:SetAllPoints()
		button.icon = icon
		local line = button:CreateTexture(nil, "OVERLAY")
		line:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -1)
		line:SetPoint("TOPRIGHT", button, "BOTTOMRIGHT", 0, -1)
		line:SetHeight(2)
		ns.WithAccent(function(r, g, b)
			line:SetColorTexture(r, g, b)
		end)
		button.line = line
		button:SetScript("OnClick", function()
			Pick(craft.id)
		end)
		UI.Tooltip(button, NameOf(craft))
		window.crafts[i] = button
	end
end

-- Opens with a profession that this character has, best at the highest level.
local function FirstCraft()
	local learned
	for _, craft in ipairs(ns.CRAFTS) do
		if ns.IsMaxCraft(craft.id) then
			return craft.id
		elseif ns.GetCraftLevel(craft.id) then
			learned = learned or craft.id
		end
	end
	return learned or ns.CRAFTS[1].id
end

local function Build()
	window = UI.Window("FarmScoutTakeOut", "Take out of the warband bank", "DIALOG", 200)
	window:Hide()
	window:SetSize(WIDTH, HEIGHT)
	window:SetPoint("CENTER")
	local right = MARGIN + PANE_WIDTH + GAP

	AddHeading(MARGIN + 2, "Click an item to add it."):SetText("In the warband bank")
	window.name, window.level = AddHeading(right + 2, "")
	AddCrafts(-MARGIN)

	window.search = AddBox(window, 150)
	window.search:SetPoint("TOPRIGHT", window, "TOPLEFT", MARGIN + PANE_WIDTH, -40)
	local hint = UI.Text(window.search)
	hint:SetPoint("LEFT", 8, 0)
	hint:SetText("Search")
	hint:SetTextColor(unpack(GRAY))
	window.search.box:SetScript("OnTextChanged", function(self)
		search = self:GetText():lower()
		hint:SetShown(search == "")
		ns.RefreshTakeOut()
	end)

	local panes = {}
	for i, x in ipairs({ MARGIN, right }) do
		panes[i] = UI.Pane(window)
		panes[i]:SetPoint("TOPLEFT", x, -PANE_TOP)
		panes[i]:SetSize(PANE_WIDTH, PANE_HEIGHT)
	end
	window.bank = UI.Table(panes[1], {
		{ label = "Item", left = 10 },
		{ label = "Amount", right = 10, space = 60 },
	}, 0, 0, PANE_HEIGHT)
	window.bank.onPick = Add
	window.list = UI.Table(panes[2], {
		{ label = "Item", left = 10 },
		{ label = "In bags", right = 98, space = 50 },
		{ label = "Up to", right = 38, space = 0 },
	}, 0, 0, PANE_HEIGHT)
	window.list.onPick = OnDrop
	panes[2]:EnableMouse(true)
	panes[2]:SetScript("OnReceiveDrag", OnDrop)
	panes[2]:SetScript("OnMouseUp", OnDrop)

	window.note = UI.Text(window)
	window.note:SetPoint("BOTTOMLEFT", MARGIN + 2, 16)
	window.note:SetTextColor(unpack(GRAY))
	window.now = UI.Button(window, "Take out now", 120, function()
		ns.TakeOutNow()
	end)
	window.now:SetPoint("BOTTOMRIGHT", -MARGIN, 11)
	window:SetScript("OnShow", function()
		ns.RefreshTakeOut()
	end)
end

-- Entries for a table, by name. Items that the game still has to load come last.
local function Entries(counts, GetCells)
	local entries = {}
	for itemID, count in pairs(counts) do
		local name, icon, link = ns.DescribeItem(itemID)
		table.insert(entries, { key = itemID, name = name, icon = icon, link = link, cells = GetCells(name, itemID, count) })
	end
	table.sort(entries, function(a, b)
		if (a.link ~= nil) ~= (b.link ~= nil) then
			return a.link ~= nil
		elseif a.name ~= b.name then
			return a.name < b.name
		end
		return a.key < b.key
	end)
	return entries
end

function ns.RefreshTakeOut()
	if not window or not window:IsShown() then
		return
	end
	for i, craft in ipairs(ns.CRAFTS) do
		local button, isPicked = window.crafts[i], craft.id == picked
		button.line:SetShown(isPicked)
		button.icon:SetAlpha(isPicked and 1 or 0.5)
		if isPicked then
			window.name:SetText(NameOf(craft))
		end
	end
	local level, highest, line = ns.GetCraftLevel(picked)
	local isFor = ns.IsMaxCraft(picked)
	window.level:SetText(not level and "Not for this character, who doesn't have this profession."
		or ("%s this character: %s %d/%d."):format(isFor and "For" or "Not yet for", line, level, highest))

	local found = {}
	for itemID, count in pairs(ns.db.warbank or {}) do
		-- Gear and other single things are not what this is for
		if (C_Item.GetItemMaxStackSizeByID(itemID) or 2) > 1 and (search == "" or ns.DescribeItem(itemID):lower():find(search, 1, true)) then
			found[itemID] = count
		end
	end
	window.bank:Show(Entries(found, function(name, _, count)
		return { name, BreakUpLargeNumbers(count) }
	end), PANE_WIDTH, nil, not ns.db.warbank and "Open a bank once, so that FarmScout knows what is in it."
		or search ~= "" and "Nothing with this name." or "There is nothing in it that can be stacked.")

	local inBags = ns.CountBags()
	local entries = Entries(ns.GetTakeOut(picked), function(name, itemID)
		return { name, BreakUpLargeNumbers(inBags[itemID] or 0), "" }
	end)
	-- Rows are used again for other items, so an amount that is being typed is saved first.
	for _, row in ipairs(window.list.rows) do
		if row.amount.box:HasFocus() and (not entries[row.index] or entries[row.index].key ~= row.itemID) then
			row.amount.box:ClearFocus()
			return
		end
	end
	window.list:Show(entries, PANE_WIDTH, nil, "Nothing yet. Click an item at the left, or drop one from your bags here. Every character with this profession at the highest level then takes it out when opening a bank.")
	for i, entry in ipairs(entries) do
		local row = window.list.rows[i]
		if not row.amount then
			AddControls(row)
		end
		row.itemID, row.index = entry.key, i
		if not row.amount.box:HasFocus() then
			row.amount.box:SetText(ns.GetTakeOut(picked)[entry.key])
		end
	end

	local isOpen = ns.IsWarbankOpen()
	window.note:SetText(isOpen and "" or ns.db.warbank and "The warband bank as of your last visit." or "")
	window.now:SetEnabled(isOpen and next(ns.GetNeeded()) ~= nil)
end

function ns.ToggleTakeOut()
	if not window then
		Build()
	end
	if not window:IsShown() then
		picked = FirstCraft()
	end
	window:SetShown(not window:IsShown())
	if window:IsShown() then
		window:Raise()
	end
end

-- Names arrive one at a time, and what is in the bags changes in bursts; draw once for each.
local isWaiting = false
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
eventFrame:SetScript("OnEvent", function()
	if isWaiting or not window or not window:IsShown() then
		return
	end
	isWaiting = true
	C_Timer.After(0.1, function()
		isWaiting = false
		ns.RefreshTakeOut()
	end)
end)
