-- The button at the edge of the minimap. It works like those of the other LimoUI addons.
-- The farm HUD borrows the minimap. The button stays where it is put as long as its parent
-- isn't the minimap; give it back and call ns.UpdateMinimapButton() to place it again.
local _, ns = ...

local BUTTON_SIZE = 31
local EDGE_GAP = 5 -- Between the edge of the minimap and the middle of the button

local button

-- EllesmereUI collects the buttons at the minimap and places them itself.
local function isPlacedByEllesmereUI()
	return _EBS_ManagesAddonButton ~= nil and _EBS_ManagesAddonButton(button)
end

local function updatePosition()
	-- Other addons may also have moved the button into a window of their own.
	if button:GetParent() ~= Minimap or isPlacedByEllesmereUI() then
		return
	end
	local angle = math.rad(ns.db.minimapAngle)
	local x, y = math.cos(angle), math.sin(angle)
	-- Addons that change the shape of the minimap provide this function.
	local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
	if shape ~= "ROUND" then
		-- Push it out from the circle to the edge of the square.
		local scale = 1 / math.max(math.abs(x), math.abs(y))
		x, y = x * scale, y * scale
	end
	button:ClearAllPoints()
	button:SetPoint(
		"CENTER",
		Minimap,
		"CENTER",
		x * (Minimap:GetWidth() / 2 + EDGE_GAP),
		y * (Minimap:GetHeight() / 2 + EDGE_GAP)
	)
end

local function followCursor()
	local centerX, centerY = Minimap:GetCenter()
	local cursorX, cursorY = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	ns.db.minimapAngle = math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX)) % 360
	updatePosition()
end

local function stopDragging(self)
	self:SetScript("OnUpdate", nil)
	self:UnlockHighlight()
end

local function onDragStart(self)
	if isPlacedByEllesmereUI() then
		return
	end
	GameTooltip:Hide()
	self:LockHighlight()
	self:SetScript("OnUpdate", followCursor)
end

-- Shared with the data broker entry in Broker.lua.
function ns.LauncherClick(_, mouseButton)
	GameTooltip:Hide()
	if mouseButton == "RightButton" then
		if ns.GetSetting("rightClick") == "options" then
			ns.ToggleOptions()
		else
			ns.ToggleHud()
		end
	else
		ns.Toggle()
	end
end

function ns.AddLauncherTooltip(tooltip)
	local session = ns.GetSession()
	if session then
		tooltip:AddLine(("%s, %s per hour"):format(ns.Duration(session.seconds), ns.Money(session.goldPerHour)), 1, 1, 1)
		if session.paused then
			tooltip:AddLine(session.paused == "instance" and "Paused in the instance" or "Paused", 1, 1, 1)
		end
	end
	tooltip:AddLine("Click: open or close the window")
	tooltip:AddLine(ns.GetSetting("rightClick") == "options" and "Right-click: open or close the options"
		or "Right-click: open or close the map HUD")
end

local function onEnter(self)
	if self:GetScript("OnUpdate") then
		return -- Being dragged
	end
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:SetText("FarmScout", 1, 1, 1)
	ns.AddLauncherTooltip(GameTooltip)
	if not isPlacedByEllesmereUI() then
		GameTooltip:AddLine("Drag: move this button")
	end
	GameTooltip:Show()
end

function ns.UpdateMinimapButton()
	local shown = ns.GetSetting("minimapButton")
	if shown then
		updatePosition()
	end
	button:SetShown(shown)
	if _EBS_RelayoutAddonButtons then
		_EBS_RelayoutAddonButtons()
	end
end

-- Also made while it is turned off, so that addons that look for minimap buttons
-- once after login already know it when it is turned on.
function ns.CreateMinimapButton()
	-- Those addons find it by its parent and name.
	button = CreateFrame("Button", "FarmScoutMinimapButton", Minimap)
	ns.minimapButton = button
	button:Hide()
	button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture(136477) -- UI-Minimap-ZoomButton-Highlight

	local background = button:CreateTexture(nil, "BACKGROUND")
	background:SetTexture(136467) -- UI-Minimap-Background
	background:SetSize(24, 24)
	background:SetPoint("CENTER")

	button.icon = button:CreateTexture(nil, "ARTWORK")
	-- The addon's icon without its frame, which doesn't fit in the round border. It is
	-- cropped in the file, because EllesmereUI sets its own SetTexCoord on this texture.
	button.icon:SetTexture(ns.MEDIA .. "minimap.tga")
	button.icon:SetSize(18, 18)
	button.icon:SetPoint("CENTER")

	local border = button:CreateTexture(nil, "OVERLAY")
	border:SetTexture(136430) -- MiniMap-TrackingBorder
	border:SetSize(50, 50)
	border:SetPoint("TOPLEFT")

	button:SetScript("OnClick", ns.LauncherClick)
	button:SetScript("OnEnter", onEnter)
	button:SetScript("OnLeave", GameTooltip_Hide)
	button:SetScript("OnDragStart", onDragStart)
	button:SetScript("OnDragStop", stopDragging)
	button:SetScript("OnHide", stopDragging)
	Minimap:HookScript("OnSizeChanged", updatePosition)
	ns.UpdateMinimapButton()
end
