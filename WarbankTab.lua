-- The Warband bank tab. At the left are the options for storing. In the middle is what is in
-- the bank, or was at the last visit. At the right are the lists of what crafters take out,
-- one for each profession, for every character that has it at the highest level of
-- the current expansion.
local _, ns = ...

local UI = ns.UI
local PANE_HEIGHT, GAP = 316, 8
local STORE_WIDTH, BANK_WIDTH, LIST_WIDTH = 240, 289, 299 -- 844 with the gaps
local HEADING, FOOTER = 68, 36 -- Room above the tables, and below the list
local ROW_HEIGHT = 28
local MAX_AMOUNT = 9999
local DEFAULT_AMOUNT = 100
local GRAY = { 0.63, 0.63, 0.63 }

local tab = { label = "Warband bank" }
ns.tabs.warbank = tab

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
	-- Darker than the pane around it, so that it looks like something to type in
	local fill = pane:CreateTexture(nil, "BORDER")
	fill:SetColorTexture(0, 0, 0, 0.45)
	fill:SetPoint("TOPLEFT", 1, -1)
	fill:SetPoint("BOTTOMRIGHT", -1, 1)
	for _, y in ipairs({ "TOP", "BOTTOM" }) do
		local line = pane:CreateTexture(nil, "ARTWORK")
		line:SetColorTexture(1, 1, 1, 0.2)
		line:SetPoint(y .. "LEFT")
		line:SetPoint(y .. "RIGHT")
		line:SetHeight(1)
	end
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

local function AddTitle(pane, y)
	local title = UI.Text(pane, "GameFontNormal")
	title:SetPoint("LEFT", pane, "TOPLEFT", 10, y)
	ns.WithAccent(function(r, g, b)
		title:SetTextColor(r, g, b)
	end)
	return title
end

local function AddNote(pane, y)
	local note = UI.Text(pane)
	note:SetPoint("LEFT", pane, "TOPLEFT", 10, y)
	note:SetTextColor(unpack(GRAY))
	return note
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

-- The picture that the game shows for a profession today, as in CraftWright
local function IconOf(craft)
	local GetTexture = C_TradeSkillUI.GetTradeSkillTexture
	return GetTexture and GetTexture(craft.id) or "Interface\\Icons\\UI_Profession_" .. craft.name
end

local function Pick(craftID)
	-- An amount that is being typed belongs to the list before
	for _, row in ipairs(tab.list.rows) do
		row.amount.box:ClearFocus()
	end
	picked = craftID
	ns.RefreshTakeOut()
end

-- One button for each profession, above the list
local function AddCrafts(pane)
	tab.crafts = {}
	for i, craft in ipairs(ns.CRAFTS) do
		local button = CreateFrame("Button", nil, pane)
		button:SetSize(22, 22)
		button:SetPoint("TOPLEFT", 10 + (i - 1) * 32, -7)
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetTexture(IconOf(craft))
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
		tab.crafts[i] = button
	end
end

-- The tab opens with a profession that this character has, best at the highest level.
local function FirstCraft()
	local learned
	for _, craft in ipairs(ns.CRAFTS) do
		if ns.IsMaxCraft(craft) then
			return craft.id
		elseif ns.GetCraftLevel(craft) then
			learned = learned or craft.id
		end
	end
	return learned or ns.CRAFTS[1].id
end

-- The options for storing. They are in the options window too.
local function BuildStore(pane)
	AddTitle(pane, -17):SetText("Store in the bank")
	tab.controls = {}
	for i, key in ipairs({ "warbankStore", "warbankKind", "warbankSource", "warbankKeep", "warbankChat" }) do
		local setting = ns.FindSetting(key)
		local row = CreateFrame("Frame", nil, pane)
		row:SetPoint("TOPLEFT", 1, -32 - (i - 1) * ROW_HEIGHT)
		row:SetPoint("TOPRIGHT", -1, -32 - (i - 1) * ROW_HEIGHT)
		row:SetHeight(ROW_HEIGHT)
		row:EnableMouse(true)
		local line = row:CreateTexture(nil, "BORDER")
		line:SetColorTexture(1, 1, 1, 0.07)
		line:SetPoint("BOTTOMLEFT")
		line:SetPoint("BOTTOMRIGHT")
		line:SetHeight(1)
		local name = UI.Text(row, "GameFontHighlight")
		name:SetPoint("LEFT", 9, 0)
		name:SetText(setting.label)
		UI.Tooltip(row, setting.label, setting.explanation)
		tab.controls[i] = (setting.choices and UI.Choice or UI.Switch)(row, setting)
		tab.controls[i]:SetPoint("RIGHT", -9, 0)
	end
	local note = UI.Text(pane)
	note:SetPoint("TOPLEFT", 10, -32 - 5 * ROW_HEIGHT - 10)
	note:SetPoint("RIGHT", -10, 0)
	note:SetWordWrap(true)
	note:SetSpacing(4)
	note:SetTextColor(unpack(GRAY))
	note:SetText("Happens when you open a bank. What is on a list at the right stays in the bags of its crafters.")
end

local function BuildBank(pane)
	AddTitle(pane, -18):SetText("In the bank")
	tab.note = AddNote(pane, -53)
	tab.search = AddBox(pane, 130)
	tab.search:SetPoint("TOPRIGHT", -8, -7)
	local hint = UI.Text(tab.search)
	hint:SetPoint("LEFT", 8, 0)
	hint:SetText("Search")
	hint:SetTextColor(unpack(GRAY))
	tab.search.box:SetScript("OnTextChanged", function(self)
		search = self:GetText():lower()
		hint:SetShown(search == "")
		ns.RefreshTakeOut()
	end)
	tab.bank = UI.Table(pane, {
		{ label = "Item", left = 10 },
		{ label = "Amount", right = 10, space = 60 },
	}, HEADING, 0, PANE_HEIGHT)
	tab.bank.onPick = Add
end

local function BuildList(pane)
	AddCrafts(pane)
	tab.name = AddTitle(pane, -42)
	tab.level = AddNote(pane, -57)
	tab.list = UI.Table(pane, {
		{ label = "Item", left = 10 },
		{ label = "In bags", right = 98, space = 50 },
		{ label = "Up to", right = 38, space = 0 },
	}, HEADING, FOOTER, PANE_HEIGHT)
	tab.list.onPick = OnDrop
	pane:EnableMouse(true)
	pane:SetScript("OnReceiveDrag", OnDrop)
	pane:SetScript("OnMouseUp", OnDrop)
	tab.now = UI.Button(pane, "Take out now", 110, function()
		ns.TakeOutNow()
	end)
	tab.now:SetPoint("BOTTOMRIGHT", -8, 7)
	UI.Tooltip(tab.now, "Take out now", "Fills your bags up to the amounts on the lists of this character's professions. This works while a bank is open.")
end

function tab:Build(pane)
	local x = 0
	for _, part in ipairs({ { STORE_WIDTH, BuildStore }, { BANK_WIDTH, BuildBank }, { LIST_WIDTH, BuildList } }) do
		local side = UI.Pane(pane)
		side:SetPoint("TOPLEFT", x, 0)
		side:SetSize(part[1], PANE_HEIGHT)
		part[2](side)
		x = x + part[1] + GAP
	end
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

function tab:Paint()
	picked = picked or FirstCraft()
	local pickedCraft
	for _, control in ipairs(self.controls) do
		control.Paint() -- The options window has the same ones
	end
	for i, craft in ipairs(ns.CRAFTS) do
		local button, isPicked = self.crafts[i], craft.id == picked
		button.line:SetShown(isPicked)
		button.icon:SetAlpha(isPicked and 1 or 0.5)
		if isPicked then
			pickedCraft = craft
			self.name:SetText(NameOf(craft))
		end
	end
	local hasCraft, name, level, highest = ns.GetCraftLevel(pickedCraft)
	self.level:SetText(not hasCraft and "This character doesn't have this profession."
		or not level and name .. " not learned: takes nothing out."
		or ("%s %d/%d: %s"):format(name, level, highest, level >= highest and "takes out here." or "not yet."))
	UI.Fit(self.level, LIST_WIDTH - 20)

	local found = {}
	for itemID, count in pairs(ns.db.warbank or {}) do
		if ns.IsReagent(itemID) and (search == "" or ns.DescribeItem(itemID):lower():find(search, 1, true)) then
			found[itemID] = count
		end
	end
	tab.bank:Show(Entries(found, function(name, _, count)
		return { name, BreakUpLargeNumbers(count) }
	end), BANK_WIDTH, nil, not ns.db.warbank and "Open a bank once, so that FarmScout knows what is in it."
		or search ~= "" and "Nothing with this name." or "There are no reagents in it.")

	local inBags = ns.CountBags()
	local entries = Entries(ns.GetTakeOut(picked), function(name, itemID)
		return { name, BreakUpLargeNumbers(inBags[itemID] or 0), "" }
	end)
	-- Rows are used again for other items, so an amount that is being typed is saved first.
	for _, row in ipairs(tab.list.rows) do
		if row.amount.box:HasFocus() and (not entries[row.index] or entries[row.index].key ~= row.itemID) then
			row.amount.box:ClearFocus()
			return
		end
	end
	tab.list:Show(entries, LIST_WIDTH, nil, "Nothing yet. Click an item in the bank, or drop one from your bags here. Every character with this profession at the highest level then takes it out when opening a bank.")
	for i, entry in ipairs(entries) do
		local row = tab.list.rows[i]
		if not row.amount then
			AddControls(row)
		end
		row.itemID, row.index = entry.key, i
		if not row.amount.box:HasFocus() then
			row.amount.box:SetText(ns.GetTakeOut(picked)[entry.key])
		end
	end

	local isOpen = ns.IsWarbankOpen()
	tab.note:SetText(isOpen and "Click an item to add it to the list." or "As of your last visit. Click an item to add it.")
	UI.Fit(tab.note, BANK_WIDTH - 20)
	tab.now:SetEnabled(isOpen and next(ns.GetNeeded()) ~= nil)
end

-- Draws the tab again, if it is in view.
function ns.RefreshTakeOut()
	if tab.pane and tab.pane:IsVisible() then
		tab:Paint()
	end
end

-- What is in the bags changes in bursts; draw once for each. Names of items refresh the whole
-- tab.
local isWaiting = false
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
eventFrame:SetScript("OnEvent", function()
	if isWaiting or not tab.pane or not tab.pane:IsVisible() then
		return
	end
	isWaiting = true
	C_Timer.After(0.1, function()
		isWaiting = false
		ns.RefreshTakeOut()
	end)
end)
