-- The look. With EllesmereUI (EUI), its public skinning API (SKINNING_API.md)
-- paints the window, and the accent follows EUI's. Without it, or with the skin
-- turned off in our options or in EUI's, the window keeps the game's standard look
-- and the accent is the color of your class.
local _, ns = ...

local MEDIA = "Interface\\AddOns\\FarmScout\\Media\\"
ns.MEDIA = MEDIA

ns.COLORS = {
	white = { 1, 1, 1 },
	header = { 0.74, 0.74, 0.74 },
	gray = { 0.63, 0.63, 0.63 },
	dim = { 0.4, 0.4, 0.4 },
	warning = { 1, 0.76, 0.28 },
}
local GLOW_TOP, GLOW_CORNER = 0.12, 0.22 -- Opacity
local TITLE_HEIGHT = 25

local S = nil -- EUI's functions, once it hands them to us
local painters = {} -- Run now, and again when the accent changes
local parts = { text = {}, buttons = {}, panes = {}, windows = {}, scrollBars = {}, closeButtons = {} }
local paint = {}

function ns.Accent()
	if S then
		return S.GetAccentColor()
	end
	-- UnitClass also returns a number, and GetClassColor fails if it gets that too
	local _, class = UnitClass("player")
	return C_ClassColor.GetClassColor(class):GetRGB()
end

-- Whether the window has EllesmereUI's look. It does not have it at first: EUI
-- hands it over later, and then everything given to WithAccent runs again.
function ns.IsSkinned()
	return S ~= nil
end

function ns.WithAccent(painter)
	table.insert(painters, painter)
	painter(ns.Accent())
end

local function PaintAccents()
	for _, painter in ipairs(painters) do
		painter(ns.Accent())
	end
end

-- EUI keeps clearing the art on frames it has painted, so ours sits on its own frame.
local function Layer(parent)
	local layer = CreateFrame("Frame", nil, parent)
	layer:SetFrameLevel(parent:GetFrameLevel())
	layer:SetAllPoints(parent)
	return layer
end

-- glowSize: how far the light reaches into the window
local function Backdrop(frame, glowSize)
	local layer = Layer(frame)
	local stone = layer:CreateTexture(nil, "BACKGROUND", nil, -5)
	stone:SetTexture(MEDIA .. "stone.png", "REPEAT", "REPEAT")
	stone:SetHorizTile(true)
	stone:SetVertTile(true)
	stone:SetPoint("TOPLEFT", 2, -TITLE_HEIGHT)
	stone:SetPoint("BOTTOMRIGHT", -2, 2)

	local top = layer:CreateTexture(nil, "BACKGROUND", nil, -4)
	top:SetColorTexture(1, 1, 1, 1)
	top:SetPoint("TOPLEFT", stone)
	top:SetPoint("TOPRIGHT", stone)
	top:SetHeight(glowSize / 3)

	local corners = {}
	for i, point in ipairs({ "BOTTOMLEFT", "BOTTOMRIGHT" }) do
		local corner = layer:CreateTexture(nil, "BACKGROUND", nil, -4)
		corner:SetTexture(MEDIA .. "corner-glow.png")
		corner:SetPoint(point, stone)
		corner:SetSize(glowSize, glowSize)
		if i == 2 then
			corner:SetTexCoord(1, 0, 0, 1) -- Mirrored
		end
		corners[i] = corner
	end

	local line = layer:CreateTexture(nil, "BACKGROUND", nil, -3)
	line:SetPoint("TOPLEFT", stone)
	line:SetPoint("TOPRIGHT", stone)
	line:SetHeight(1)

	ns.WithAccent(function(r, g, b)
		top:SetGradient("VERTICAL", CreateColor(r, g, b, 0), CreateColor(r, g, b, GLOW_TOP))
		corners[1]:SetVertexColor(r, g, b, GLOW_CORNER)
		corners[2]:SetVertexColor(r, g, b, GLOW_CORNER)
		line:SetColorTexture(r, g, b, 0.4)
	end)
end

function paint.windows(frame)
	S.Shell(frame)
	Backdrop(frame, frame.glowSize)
	if frame.NineSlice then
		S.FadeNineSlice(frame.NineSlice)
	end
	if frame.Bg then
		frame.Bg:SetAlpha(0)
	end
	if frame.PortraitContainer then
		frame.PortraitContainer:SetAlpha(0)
	end
	if frame.TitleContainer then
		S.White(frame.TitleContainer.TitleText)
	end
	S.CloseButton(frame.CloseButton)
end

function paint.text(text)
	S.Font(text)
end

function paint.buttons(button)
	S.Button(button)
	S.StateButtonLabel(button)
end

function paint.panes(pane)
	S.Inset(pane)
	local border = Layer(pane)
	S.Panel(border, { noBg = true })
end

function paint.scrollBars(bar)
	S.ScrollBar(bar)
end

function paint.closeButtons(button)
	S.CloseButton(button)
end

-- The "What's new" window that the LimoUI addons share. Whichever addon is first paints
-- it, so this look is the same as theirs (CraftWright has the model).
local painted = setmetatable({}, { __mode = "k" })

local function Once(frame)
	if not frame or painted[frame] then
		return false
	end
	painted[frame] = true
	return true
end

local function NewsPane(parent)
	local pane = Layer(parent)
	S.Panel(pane, { noBg = true })
	local fill = Layer(pane):CreateTexture(nil, "BACKGROUND", nil, -3)
	fill:SetColorTexture(0, 0, 0, 0.28)
	fill:SetAllPoints()
end

local function NewsButton(button)
	if button then
		paint.buttons(button)
	end
end

-- Called each time the window is laid out. It keeps the standard look without EUI.
function ns.SkinNews(window)
	if not S then
		return
	end
	if Once(window) then
		window.glowSize = 260
		-- This window names its close button differently
		window.CloseButton = window.CloseButton or window.ClosePanelButton
		paint.windows(window)
	end
	local stage = window.Stage
	if Once(stage) then
		stage.Background:SetAlpha(0)
		S.FadeNineSlice(stage.NineSlice)
		NewsPane(stage)
		ns.WithAccent(function(r, g, b)
			stage.Title:SetTextColor(r, g, b)
		end)
		NewsButton(stage.Back)
		NewsButton(stage.Next)
		NewsButton(window.Older)
		NewsButton(window.Newer)
	end
	-- What is new stays yellow. The same header can be another group in the next release.
	for _, header in ipairs(window.headers) do
		if not header.isNew then
			header:SetTextColor(ns.Accent())
		end
	end
	for _, list in ipairs({ window.rows, window.addonRows }) do
		for _, row in ipairs(list) do
			if Once(row) then
				ns.WithAccent(function(r, g, b)
					row.Selected:SetColorTexture(r, g, b, 0.15)
				end)
			end
		end
	end
end

-- The window hands its parts over with this, before or after EUI is ready.
function ns.Style(kind, part)
	table.insert(parts[kind], part)
	if S then
		paint[kind](part)
	end
	return part
end

-- Called once the settings are loaded. EUI can't take its look off again, so a
-- change of the setting needs a reload.
function ns.StartSkin()
	if not (EllesmereUI and EllesmereUI.RegisterSkin and ns.GetSetting("matchEllesmereUI")) then
		return
	end
	EllesmereUI.RegisterSkin("FarmScout", function(functions)
		S = functions
		for kind, list in pairs(parts) do
			for _, part in ipairs(list) do
				paint[kind](part)
			end
		end
		PaintAccents()
		S.OnLooksChanged(function()
			PaintAccents()
			ns.Refresh()
		end)
		ns.Refresh()
	end)
end
