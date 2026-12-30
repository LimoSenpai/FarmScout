-- The options, in a small window of their own, or in LimoUI if that is installed.
local _, ns = ...

local UI = ns.UI
local ROW_HEIGHT = 30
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

local function Visible()
	local list = {}
	for _, setting in ipairs(ns.settings) do
		if not (setting.isHidden and setting.isHidden()) then
			table.insert(list, setting)
		end
	end
	if ns.hasNews then
		table.insert(list, NEWS)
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
local function CreateChoice(parent, setting)
	local button
	local function Paint()
		local value = ns.GetSetting(setting.key)
		button:SetText(setting.names and setting.names[value] or value)
	end
	button = UI.Button(parent, "", setting.names and 90 or 60, function()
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
	Paint()
	return button
end

local function Build()
	local list = Visible()
	options = UI.Window("FarmScoutOptions", "FarmScout options", "DIALOG", 100)
	options:Hide()
	options:SetSize(340, 60 + #list * ROW_HEIGHT)
	options:SetPoint("CENTER")
	local pane = UI.Pane(options)
	pane:SetPoint("TOPLEFT", 8, -34)
	pane:SetPoint("BOTTOMRIGHT", -8, 10)

	for index, setting in ipairs(list) do
		local row = CreateFrame("Frame", nil, pane)
		row:SetPoint("TOPLEFT", 1, -8 - (index - 1) * ROW_HEIGHT)
		row:SetPoint("TOPRIGHT", -1, -8 - (index - 1) * ROW_HEIGHT)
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
local function DescribeForLimoUI()
	local list = {}
	for _, setting in ipairs(Visible()) do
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

LimoUIPages = LimoUIPages or {}
LimoUIPages.FarmScout = {
	open = function()
		ns.Toggle()
	end,
	groups = { { title = "FarmScout", options = DescribeForLimoUI() } },
}
