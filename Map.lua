-- Borrows the game's minimap for the HUD and gives it back.
--
-- There is only one minimap, and the game draws the herbs, the ore and the player's
-- arrow on it. It can't be copied, so the HUD needs the real one.
local _, ns = ...

local SQUARE_MASK, ROUND_MASK = 130937, 186178
-- They hang on the minimap but aren't always its children.
local ATTACHED = { "MinimapBackdrop", "ExpansionLandingPageMinimapButton" }

local parking = CreateFrame("Frame")
parking:Hide()

local before -- How the minimap was. Nil while it isn't borrowed
local parked = {} -- By frame: how it was
local hiddenRegions = {}
local home, mapSize, mapAlpha, isRotating, iconSize
local isPlacing, isPlacementDue = false, false
local lastMask, lastIconScale

local function ReadPoints(region)
	local points = {}
	for index = 1, region:GetNumPoints() do
		points[index] = { region:GetPoint(index) }
	end
	return points
end

local function WritePoints(region, points)
	region:ClearAllPoints()
	for _, point in ipairs(points) do
		region:SetPoint(unpack(point, 1, 5))
	end
end

local function Park(frame)
	if frame == home or frame:GetParent() == parking or frame:IsForbidden() then
		return
	elseif parked[frame] then
		-- It put itself back.
		frame:SetParent(parking)
		return
	elseif not frame:IsShown() then
		return
	end
	-- A new parent resets the layer.
	parked[frame] = {
		parent = frame:GetParent(),
		strata = frame:GetFrameStrata(),
		level = frame:GetFrameLevel(),
		points = ReadPoints(frame),
	}
	frame:SetParent(parking)
end

local function Unpark(frame, was)
	-- Someone else has taken it meanwhile.
	if frame:GetParent() ~= parking then
		return
	end
	frame:SetParent(was.parent)
	frame:SetFrameStrata(was.strata)
	frame:SetFrameLevel(was.level)
	-- After a change of parent an old anchor may no longer be followed until it is set again.
	WritePoints(frame, was.points)
end

-- Buttons, borders and texts of the minimap would sit in the middle of the screen
-- and catch the mouse. Some addons add theirs later, so this runs again.
local function ParkAll()
	for _, child in ipairs({ Minimap:GetChildren() }) do
		Park(child)
	end
	for _, name in ipairs(ATTACHED) do
		if _G[name] then
			Park(_G[name])
		end
	end
	for _, region in ipairs({ Minimap:GetRegions() }) do
		if region:IsShown() then
			region:Hide()
			table.insert(hiddenRegions, region)
		end
	end
	-- An addon that cuts the map to size does it with a frame around it.
	local holder = before.holder
	if holder then
		for _, child in ipairs({ holder:GetChildren() }) do
			if child ~= Minimap then
				Park(child)
			end
		end
	end
end

local function SetRotation(value)
	if C_CVar.GetCVar("rotateMinimap") ~= value then
		C_CVar.SetCVar("rotateMinimap", value)
	end
end

-- The size of the herbs, the ore and the arrow, as the player has it on the normal
-- minimap. It can't be read from the map itself.
local function NormalIconScale()
	if lastIconScale then
		return lastIconScale
	end
	local setting = Enum.EditModeMinimapSetting and Enum.EditModeMinimapSetting.IconScale
	local percent = setting and MinimapCluster and MinimapCluster.GetSettingValue
		and MinimapCluster:GetSettingValue(setting)
	return percent and percent > 0 and percent / 100 or 1
end

local function SetIconScale(scale)
	if Minimap.SetIconScale then
		Minimap:SetIconScale(scale)
	end
end

local function Place()
	isPlacing = true
	local scale = home:GetEffectiveScale()
	Minimap:SetScale(1)
	local size = mapSize * scale / Minimap:GetEffectiveScale()
	if before.holder then
		before.holder:SetSize(mapSize * scale / before.holder:GetEffectiveScale(),
			mapSize * scale / before.holder:GetEffectiveScale())
	end
	Minimap:SetSize(size, size)
	Minimap:ClearAllPoints()
	Minimap:SetPoint("CENTER", home, "CENTER")
	Minimap:SetFrameStrata(home:GetFrameStrata())
	Minimap:SetFrameLevel(home:GetFrameLevel() + 1)
	Minimap:SetMaskTexture(SQUARE_MASK)
	Minimap:SetZoom(0) -- The widest view
	Minimap:SetAlpha(mapAlpha) -- Fades the ground. The herbs and ore stay bright
	SetIconScale(NormalIconScale() * iconSize)
	Minimap:EnableMouse(false)
	Minimap:EnableMouseWheel(false)
	Minimap:Show()
	SetRotation(isRotating and "1" or "0")
	isPlacing = false
end

-- Another addon, or the game, has just moved the minimap back. Waiting for the next
-- frame lets it finish, so that the two don't go on answering each other.
local function OnTouched()
	if not before or isPlacing or isPlacementDue then
		return
	end
	isPlacementDue = true
	C_Timer.After(0, function()
		isPlacementDue = false
		if before and not InCombatLockdown() then
			ns.RefreshMap()
		end
	end)
end

for _, method in ipairs({ "SetPoint", "SetParent", "SetSize", "SetScale", "SetZoom", "Hide" }) do
	hooksecurefunc(Minimap, method, OnTouched)
end
-- EllesmereUI sets the opacity again at every turn, such as the start of a fight. A frame
-- later is a flash, and in a fight the map would stay like that. Fading is always allowed.
hooksecurefunc(Minimap, "SetAlpha", function()
	if before and not isPlacing then
		isPlacing = true
		Minimap:SetAlpha(mapAlpha)
		isPlacing = false
	end
end)
if Minimap.SetIconScale then
	hooksecurefunc(Minimap, "SetIconScale", function(_, scale)
		if not isPlacing then
			lastIconScale = scale
			OnTouched()
		end
	end)
end
-- The game doesn't tell which mask the minimap has.
hooksecurefunc(Minimap, "SetMaskTexture", function(_, mask)
	if not isPlacing then
		lastMask = mask
		OnTouched()
	end
end)

function ns.IsMapBorrowed()
	return before ~= nil
end

-- frame is where the map goes: its center, layer and scale. icons is the size of the
-- herbs and ore, where 1 is their normal size.
function ns.BorrowMap(frame, size, alpha, rotates, icons)
	if before then
		return
	end
	home, mapSize, mapAlpha, isRotating, iconSize = frame, size, alpha, rotates, icons
	before = {
		parent = Minimap:GetParent(),
		points = ReadPoints(Minimap),
		scale = Minimap:GetScale(),
		width = Minimap:GetWidth(),
		height = Minimap:GetHeight(),
		strata = Minimap:GetFrameStrata(),
		level = Minimap:GetFrameLevel(),
		alpha = Minimap:GetAlpha(),
		zoom = Minimap:GetZoom(),
		mouse = Minimap:IsMouseEnabled(),
		wheel = Minimap:IsMouseWheelEnabled(),
		isShown = Minimap:IsShown(),
	}

	isPlacing = true
	Minimap:SetParent(frame)
	-- EllesmereUI insists on its own parent for the map. That is fine as long as the map
	-- can be moved. If that parent cuts the map to size, it has to grow with it.
	local parent = Minimap:GetParent()
	if parent ~= frame and parent ~= UIParent then
		before.holder = parent
		before.holderWidth, before.holderHeight = parent:GetSize()
	end
	isPlacing = false

	-- Saved, so that a crash doesn't leave the player with the wrong setting.
	ns.db.rotateBefore = C_CVar.GetCVar("rotateMinimap")
	ParkAll()
	Place()
end

function ns.ChangeMap(size, alpha, rotates, icons)
	mapSize, mapAlpha, isRotating, iconSize = size, alpha, rotates, icons
	ns.RefreshMap()
end

-- Takes the map back to its place in the HUD.
function ns.RefreshMap()
	ParkAll()
	Place()
end

function ns.RestoreRotation()
	if ns.db.rotateBefore then
		SetRotation(ns.db.rotateBefore)
		ns.db.rotateBefore = nil
	end
end

function ns.ReturnMap()
	if not before then
		return
	end
	local was = before
	before = nil
	isPlacing = true
	if was.holder then
		was.holder:SetSize(was.holderWidth, was.holderHeight)
	end
	Minimap:SetParent(was.parent)
	Minimap:SetScale(was.scale)
	Minimap:SetSize(was.width, was.height)
	WritePoints(Minimap, was.points)
	Minimap:SetFrameStrata(was.strata)
	Minimap:SetFrameLevel(was.level)
	Minimap:SetMaskTexture(lastMask
		or (GetMinimapShape and GetMinimapShape() == "SQUARE" and SQUARE_MASK)
		or ROUND_MASK)
	Minimap:SetZoom(was.zoom)
	Minimap:SetAlpha(was.alpha)
	SetIconScale(NormalIconScale())
	Minimap:EnableMouse(was.mouse)
	Minimap:EnableMouseWheel(was.wheel)
	Minimap:SetShown(was.isShown)
	for _, region in ipairs(hiddenRegions) do
		region:Show()
	end
	wipe(hiddenRegions)
	for frame, how in pairs(parked) do
		Unpark(frame, how)
	end
	wipe(parked)
	isPlacing = false
	ns.RestoreRotation()
end
