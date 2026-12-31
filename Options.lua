-- The options, in a small window of their own, or in LimoUI if that is installed.
local _, ns = ...

local UI = ns.UI
local MARGIN, TOP, GAP = 10, 34, 10 -- Around and between the boxes
local COLUMN_WIDTH, TITLE_HEIGHT, ROW_HEIGHT = 330, 32, 30
local options -- Made when it is first opened
local NEWS = {
	label = "What's new",
	explanation = "The release notes.",
	button = "Release notes",
	onClick = function()
		ns.ToggleNews()
	end,
}
local atLogin = {} -- The values that needsReload settings started with

StaticPopupDialogs.FARMSCOUT_RELOAD = {
	text = "FarmScout changes its look after a reload.",
	button1 = "Reload now",
	button2 = "Later",
	OnAccept = function()
		ReloadUI()
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

-- The settings of a group that are not hidden.
local function Visible(group)
	local list = {}
	for _, setting in ipairs(ns.settings) do
		if setting.group == group.key and not (setting.isHidden and setting.isHidden()) then
			table.insert(list, setting)
		end
	end
	return list
end

local function Set(setting, value)
	ns.SetSetting(setting.key, value)
	if setting.needsReload then
		if value ~= atLogin[setting.key] then
			StaticPopup_Show("FARMSCOUT_RELOAD")
		else
			StaticPopup_Hide("FARMSCOUT_RELOAD")
		end
	end
end

-- An on/off switch: gray, or in the accent color when it is on
local function CreateSwitch(parent, setting)
	local switch = CreateFrame("Button", nil, parent)
	switch:SetSize(32, 16)
	local track = switch:CreateTexture(nil, "ARTWORK")
	track:SetTexture(ns.MEDIA .. "switch-track.png")
	track:SetAllPoints()
	local knob = switch:CreateTexture(nil, "OVERLAY")
	knob:SetTexture(ns.MEDIA .. "switch-knob.png")
	knob:SetSize(12, 12)

	local function Paint()
		knob:ClearAllPoints()
		local shade = 1
		if ns.GetSetting(setting.key) then
			knob:SetPoint("RIGHT", -2, 0)
			local r, g, b = ns.Accent()
			track:SetVertexColor(r, g, b)
			-- A white knob disappears on a very light color, such as Priest's or Rogue's
			if 0.2126 * r + 0.7152 * g + 0.0722 * b > 0.85 then
				shade = 0.15
			end
		else
			knob:SetPoint("LEFT", 2, 0)
			track:SetVertexColor(0.35, 0.35, 0.35)
		end
		knob:SetVertexColor(shade, shade, shade)
	end
	switch:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		Set(setting, not ns.GetSetting(setting.key))
		Paint()
	end)
	switch:SetScript("OnShow", Paint)
	switch.Paint = Paint
	ns.WithAccent(Paint)
	return switch
end
UI.Switch = CreateSwitch

-- Each click takes the next value.
local function CreateChoice(parent, setting, width)
	local button
	local function Paint()
		local value = ns.GetSetting(setting.key)
		button:SetText(setting.names and setting.names[value] or value)
	end
	button = UI.Button(parent, "", width or setting.names and 104 or 60, function()
		local index = 0
		for i, value in ipairs(setting.choices) do
			if value == ns.GetSetting(setting.key) then
				index = i
			end
		end
		Set(setting, setting.choices[index % #setting.choices + 1])
		Paint()
	end)
	button:SetScript("OnShow", Paint)
	button.Paint = Paint
	Paint()
	return button
end
UI.Choice = CreateChoice

local function AddRow(box, index, setting)
	local row = CreateFrame("Frame", nil, box)
	row:SetPoint("TOPLEFT", 1, -TITLE_HEIGHT - (index - 1) * ROW_HEIGHT)
	row:SetPoint("TOPRIGHT", -1, -TITLE_HEIGHT - (index - 1) * ROW_HEIGHT)
	row:SetHeight(ROW_HEIGHT)
	row:EnableMouse(true)
	local name = UI.Text(row, "GameFontHighlight")
	name:SetPoint("LEFT", 10, 0)
	name:SetText(setting.label)
	UI.Tooltip(row, setting.label, setting.explanation)
	local control
	if setting.button then
		control = UI.Button(row, setting.button, 110, setting.onClick)
	else
		control = (setting.choices and CreateChoice or CreateSwitch)(row, setting)
	end
	control:SetPoint("RIGHT", -10, 0)
end

-- Returns the height of the box.
local function AddGroup(group, x, y)
	local list = Visible(group)
	if ns.hasNews and group == ns.settingGroups[#ns.settingGroups] then
		table.insert(list, NEWS) -- Not on the LimoUI page, which has its own button for all addons
	end
	local height = TITLE_HEIGHT + #list * ROW_HEIGHT + 6
	local box = UI.Pane(options)
	box:SetPoint("TOPLEFT", x, -y)
	box:SetSize(COLUMN_WIDTH, height)
	local title = UI.Text(box, "GameFontNormal")
	title:SetPoint("LEFT", box, "TOPLEFT", 11, -TITLE_HEIGHT / 2)
	title:SetText(group.title)
	ns.WithAccent(function(r, g, b)
		title:SetTextColor(r, g, b)
	end)
	for index, setting in ipairs(list) do
		AddRow(box, index, setting)
	end
	return height
end

local function Build()
	options = UI.Window("FarmScoutOptions", "FarmScout options", "DIALOG", 200)
	options:Hide()
	options:SetPoint("CENTER")
	local bottoms = { TOP, TOP } -- Of each column
	for _, group in ipairs(ns.settingGroups) do
		local column = group.column
		local x = MARGIN + (column - 1) * (COLUMN_WIDTH + GAP)
		bottoms[column] = bottoms[column] + AddGroup(group, x, bottoms[column]) + GAP
	end
	options:SetSize(2 * COLUMN_WIDTH + GAP + 2 * MARGIN, math.max(bottoms[1], bottoms[2]) - GAP + MARGIN)
end

function ns.ToggleOptions()
	if LimoUI_TogglePage then
		LimoUI_TogglePage("FarmScout")
		return
	end
	if not options then
		Build()
	end
	options:SetShown(not options:IsShown())
	if options:IsShown() then
		options:Raise()
	end
end

function ns.StartOptions()
	for _, setting in ipairs(ns.settings) do
		atLogin[setting.key] = ns.GetSetting(setting.key)
	end
end

-- LimoUI reads this table, if it is installed.
local function DescribeForLimoUI(group)
	local list = {}
	for _, setting in ipairs(Visible(group)) do
		local entry = { name = setting.label, tooltip = setting.explanation }
		if setting.button then
			entry.type, entry.text, entry.onClick = "button", setting.button, setting.onClick
		else
			entry.type = setting.choices and "choice" or "switch"
			entry.reload = setting.needsReload
			entry.get = function()
				return ns.GetSetting(setting.key)
			end
			entry.set = function(value)
				ns.SetSetting(setting.key, value)
			end
		end
		if setting.choices then
			entry.choices = {}
			for _, value in ipairs(setting.choices) do
				table.insert(entry.choices, { value, setting.names and setting.names[value] or tostring(value) })
			end
		end
		table.insert(list, entry)
	end
	return list
end

local pageGroups = {}
for i, group in ipairs(ns.settingGroups) do
	pageGroups[i] = { title = group.title, options = DescribeForLimoUI(group) }
end

LimoUIPages = LimoUIPages or {}
LimoUIPages.FarmScout = {
	open = function()
		ns.Toggle()
	end,
	groups = pageGroups,
}
