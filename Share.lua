-- Sends the player's herb and ore finds to the FarmScout website, if they want to. An addon
-- can't send anything itself: it shows a link with the finds in it, and the player opens it.
--
-- website/public/format.js describes the code in the link. The two have to match.
local _, ns = ...

local UI = ns.UI
local PAGE = "https://farmscout.pages.dev/"
local MAX_LINK = 32000 -- Characters. Browsers take more, but not all show or copy such a long address well
local MAX_CODE = 120000 -- As much as the website takes
local KINDS = { herb = 1, ore = 2 }

local WIDTH, MARGIN, TOP, BOX_HEIGHT = 440, 16, 38, 26
local window -- Made when it is first opened
local shown -- What the window shows, see Pack
local from = 0 -- What was gathered up to this time is left out of it

-------------------------------------------------------------------------------
-- The code
-------------------------------------------------------------------------------

-- The highest byte first
local function Bytes(number, count)
	local text = ""
	for _ = 1, count do
		text = string.char(number % 256) .. text
		number = math.floor(number / 256)
	end
	return text
end

local function SortedKeys(list)
	local keys = {}
	for key in pairs(list) do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end

-- When each find after a time was gathered, oldest first
local function TimesAfter(fromTime)
	local times = {}
	for _, gathers in pairs(ns.db.gathers) do
		for _, gather in ipairs(gathers) do
			if gather.node and gather.time > fromTime then
				table.insert(times, gather.time)
			end
		end
	end
	table.sort(times)
	return times
end

-- All finds after one time and up to another: by map, sort of node and place, how often.
local function Collect(fromTime, untilTime)
	local zones, places, zoneCount = {}, 0, 0
	for mapID, gathers in pairs(ns.db.gathers) do
		local sorts
		for _, gather in ipairs(gathers) do
			if gather.node and gather.time > fromTime and gather.time <= untilTime then
				sorts = sorts or {}
				local sort = sorts[gather.node] or { kind = gather.kind, places = {} }
				sorts[gather.node] = sort
				-- At the very edge of a map they can be 1000
				local place = math.min(gather.x, 999) * 1000 + math.min(gather.y, 999)
				if not sort.places[place] then
					places = places + 1
				end
				sort.places[place] = (sort.places[place] or 0) + 1
			end
		end
		if sorts then
			zones[mapID] = sorts
			zoneCount = zoneCount + 1
		end
	end
	return zones, places, zoneCount
end

local function Encode(zones)
	local parts = {}
	for _, mapID in ipairs(SortedKeys(zones)) do
		local nodes = SortedKeys(zones[mapID])
		table.insert(parts, Bytes(mapID, 2) .. Bytes(#nodes, 1))
		for _, node in ipairs(nodes) do
			local sort = zones[mapID][node]
			local places = SortedKeys(sort.places)
			table.insert(parts, Bytes(node, 3) .. Bytes(KINDS[sort.kind], 1) .. Bytes(#places, 2))
			for _, place in ipairs(places) do
				table.insert(parts, Bytes(place, 3) .. Bytes(math.min(sort.places[place], 255), 1))
			end
		end
	end
	local packed = C_EncodingUtil.CompressString(table.concat(parts), Enum.CompressionMethod.Deflate,
		Enum.CompressionLevel.OptimizeForSize)
	local code = C_EncodingUtil.EncodeBase64(packed, Enum.Base64Variant.StandardUrlSafe)
	return "FS1." .. code:gsub("=+$", "")
end

-- Everything after a time, or nil. It is only read, never changed. Fields: code, places, zones, untilTime, and hasMore
-- if it doesn't all fit. Then this holds the older ones, and the rest comes after it was sent.
local function Pack(fromTime)
	local times = TimesAfter(fromTime)
	local last = #times
	while last > 0 do
		local zones, places, zoneCount = Collect(fromTime, times[last])
		local code = Encode(zones)
		if #code <= MAX_CODE then
			return { code = code, places = places, zones = zoneCount, untilTime = times[last], hasMore = times[last] < times[#times] }
		end
		last = math.floor(last / 2)
	end
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------

local function Count(number, one, many)
	return BreakUpLargeNumbers(number) .. " " .. (number == 1 and one or many)
end

function ns.UnsharedText()
	local _, places = Collect(ns.db.sharedUntil, math.huge)
	return places == 0 and "You have no new places to share yet." or Count(places, "place", "places") .. " you haven't shared yet."
end

local function AddText(font, isGray)
	local text = UI.Text(window, font)
	text:SetWidth(WIDTH - 2 * MARGIN)
	text:SetWordWrap(true)
	text:SetSpacing(3)
	if isGray then
		text:SetTextColor(0.63, 0.63, 0.63)
	end
	return text
end

-- A box to copy from. Typing changes nothing, and a click marks all of it.
local function AddCopyBox()
	local pane = UI.Pane(window)
	pane:SetSize(WIDTH - 2 * MARGIN, BOX_HEIGHT)
	local box = CreateFrame("EditBox", nil, pane)
	box:SetPoint("TOPLEFT", 8, 0)
	box:SetPoint("BOTTOMRIGHT", -8, 0)
	box:SetFontObject("GameFontHighlight")
	box:SetAutoFocus(false)
	box:SetMaxLetters(0) -- No limit
	local content = ""
	local function MarkAll()
		box:SetCursorPosition(0)
		box:HighlightText()
	end
	box:SetScript("OnTextChanged", function(self, isTyped)
		if isTyped then
			self:SetText(content)
			MarkAll()
		end
	end)
	box:SetScript("OnEditFocusGained", MarkAll)
	box:SetScript("OnMouseUp", MarkAll)
	box:SetScript("OnEscapePressed", function()
		window:Hide()
	end)
	function pane:SetContent(text)
		content = text
		box:SetText(text)
		box:SetCursorPosition(0)
	end
	pane.box = box
	return pane
end

local function Build()
	window = UI.Window("FarmScoutShare", "Share my spots", "DIALOG", 100)
	window:Hide()
	window:SetPoint("CENTER")
	window.intro = AddText("GameFontHighlight")
	window.pageLabel = AddText(nil, true)
	window.pageLabel:SetText("The page")
	window.page = AddCopyBox()
	window.page:SetContent(PAGE)
	window.codeLabel = AddText(nil, true)
	window.code = AddCopyBox()
	window.steps = AddText("GameFontHighlight")
	window.content = AddText(nil, true)
	window.after = AddText(nil, true)
	window.sent = UI.Button(window, "I sent them", 110, function()
		-- Only the next link starts later. The finds themselves stay as they are.
		ns.db.sharedUntil = shown.untilTime
		window:Hide()
		ns.Print(shown.hasMore and "Thank you! There are more places to share: click Share my spots again."
			or "Thank you! Your next link holds only new places. All your own finds are still here.")
	end)
	window.sent:SetPoint("BOTTOMRIGHT", -MARGIN, 12)
	window.close = UI.Button(window, "Not now", 90, function()
		window:Hide()
	end)
	window.close:SetPoint("RIGHT", window.sent, "LEFT", -6, 0)
	window.again = UI.Button(window, "Share all again", 120, function()
		from = 0
		shown = Pack(from)
		ns.PaintShare()
	end)
	window.again:SetPoint("BOTTOMLEFT", MARGIN, 12)
	UI.Tooltip(window.again, "Share all again", "Makes a link with everything you have found, also what you marked as sent. Use it if sending didn't work.")
end

-- Puts the parts below each other and makes the window as tall as they need.
local function PlaceParts()
	local down = TOP
	for _, part in ipairs({
		{ window.intro, 12 },
		{ window.pageLabel, 5 },
		{ window.page, 10 },
		{ window.codeLabel, 5 },
		{ window.code, 12 },
		{ window.steps, 12 },
		{ window.content, 8 },
		{ window.after, 0 },
	}) do
		local region, gap = part[1], part[2]
		if region:IsShown() then
			region:SetPoint("TOPLEFT", MARGIN, -down)
			down = down + (region.box and BOX_HEIGHT or region:GetStringHeight()) + gap
		end
	end
	window:SetSize(WIDTH, down + 48)
end

function ns.PaintShare()
	local isLink = shown ~= nil and #PAGE + 1 + #shown.code <= MAX_LINK
	local isCode = shown ~= nil and not isLink
	window.pageLabel:SetShown(isCode)
	window.page:SetShown(isCode)
	for _, part in ipairs({ window.codeLabel, window.code, window.steps, window.content, window.after, window.sent }) do
		part:SetShown(shown ~= nil)
	end
	window.again:SetShown(from > 0)
	window.close:SetText(shown and "Not now" or "Close")
	if not shown then
		window.intro:SetText(from > 0 and "You have marked everything as sent. Your own finds are all still here. Gather more herbs or ore during a session, then come back."
			or "There is nothing to share yet. Gather herbs or ore during a session, then come back.")
		PlaceParts()
		return
	end
	local thing = isLink and "link" or "code"
	window.intro:SetText(("Help other players start with a good route. This %s holds %s in %s%s."):format(thing,
		Count(shown.places, "place", "places"), Count(shown.zones, "zone", "zones"),
		from > 0 and " that you found since you last shared" or ""))
	window.codeLabel:SetText("Your " .. thing)
	window.code:SetContent(isLink and PAGE .. "#" .. shown.code or shown.code)
	window.steps:SetText(isLink
		and "1. Press Ctrl+C to copy the link.\n2. Paste it into your browser and open it.\n3. Look at your spots there and press Send my spots."
		or "1. Press Ctrl+C to copy the page's address, and open it in your browser.\n2. Click your code above, copy it too, and paste it there.\n3. Look at your spots there and press Send my spots.")
	window.content:SetText(("In the %s: where you gathered, which herb or ore, and how often. Not in it: your name, realm, times, gold, or anything from GatherMate2."):format(thing))
	window.after:SetText(shown.hasMore and '"I sent them" gives you the next part, as not everything fits into one code. It deletes nothing.'
		or '"I sent them" only leaves these places out of your next link. It deletes nothing: your finds, route and best spots stay as they are.')
	PlaceParts()
	local first = isLink and window.code or window.page
	first.box:SetFocus()
end

function ns.ToggleShare()
	if not window then
		Build()
	end
	if window:IsShown() then
		window:Hide()
		return
	end
	-- Packed once, so that what is gathered meanwhile comes with the next link.
	from = ns.db.sharedUntil
	shown = Pack(from)
	window:Show()
	window:Raise()
	ns.PaintShare()
end
