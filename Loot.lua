-- Notices what the player loots. The loot chat messages say what and how much,
-- the loot window says what it came from.
local _, ns = ...

local kind = "other"
local windowOpen = false
local isNewVisit = true
local closedAt = 0
local openedNode -- When a herb, ore or chest was opened and what the game calls it, until it is saved

-- In some instances the game hides chat from addons. Such text can't be read.
local function IsSecret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- Turns one of the game's message formats into a pattern, in any language.
-- %s and %1$s become text, %d and %2$d become a number.
local function ToPattern(message)
	local pattern = message:gsub("%%%d%$", "%%")
	pattern = pattern:gsub("%%s", "\1"):gsub("%%d", "\2")
	pattern = pattern:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
	return (pattern:gsub("\1", "(.+)"):gsub("\2", "(%%d+)"))
end

-- The one with a number first, as the other matches its messages too
local MANY = "^" .. ToPattern(LOOT_ITEM_SELF_MULTIPLE) .. "$"
local ONE = "^" .. ToPattern(LOOT_ITEM_SELF) .. "$"
local COINS = {
	{ pattern = ToPattern(GOLD_AMOUNT), copper = 10000 },
	{ pattern = ToPattern(SILVER_AMOUNT), copper = 100 },
	{ pattern = ToPattern(COPPER_AMOUNT), copper = 1 },
}

function ns.ReadLoot(text)
	local link, count = text:match(MANY)
	if not link then
		link, count = text:match(ONE), 1
	end
	if link and link:find("|H", 1, true) then
		return link, tonumber(count)
	end
end

function ns.ReadMoney(text)
	-- 1,234,567 or 1.234.567 to 1234567
	text = text:gsub("(%d)[%.,]%f[%d]", "%1")
	local total = 0
	for _, coin in ipairs(COINS) do
		total = total + (tonumber(text:match(coin.pattern)) or 0) * coin.copper
	end
	return total
end

local function ReadSource()
	if IsFishingLoot() then
		return "fishing"
	end
	local guid = GetLootSourceInfo(1)
	if not guid or IsSecret(guid) then
		return "other"
	end
	local guidType = guid:match("^(%a+)")
	if guidType == "GameObject" then
		return "node" -- Herbs, ore and also chests
	elseif guidType == "Creature" or guidType == "Vehicle" then
		return "creature"
	end
	return "other"
end

-- The map, and where on it. Inside instances the game gives no position, only the map.
function ns.GetPosition()
	local mapID = C_Map.GetBestMapForUnit("player")
	if not mapID or IsSecret(mapID) then
		return nil
	end
	local position = C_Map.GetPlayerMapPosition(mapID, "player")
	if not position then
		return mapID
	end
	local x, y = position:GetXY()
	if not x or IsSecret(x) or (x == 0 and y == 0) then
		return mapID
	end
	return mapID, x, y
end

-- The ID of a node says which copy of the zone it is in and what sort of node it is.
local function RecordGather(mapID, x, y, itemID)
	local gathered = openedNode and itemID and ns.GetGatherKind(itemID)
	if gathered then
		local shard, node = openedNode.guid:match("^%a+%-%d+%-%d+%-%d+%-(%d+)%-(%d+)%-")
		ns.AddGather(mapID, x, y, gathered, openedNode.time, tonumber(node), tonumber(shard))
		openedNode = nil
	end
end

-- gear: the link of a weapon or a piece of armor, otherwise nil
local function RecordSpot(itemID, count, gear)
	-- Messages may arrive a moment after the window has closed.
	if not windowOpen and GetTime() - closedAt > 3 then
		kind = "other"
		isNewVisit = true
		openedNode = nil
	end
	local mapID, x, y = ns.GetPosition()
	if x then
		local spot = ns.AddSpot(mapID, x, y, kind, itemID, count, isNewVisit)
		if spot and gear and itemID then
			ns.AddGearValue(spot, itemID, gear, count)
		end
		RecordGather(mapID, x, y, itemID)
	end
	isNewVisit = false
end

local function OnLoot(text)
	local link, count = ns.ReadLoot(text)
	if not link then
		return
	end
	local itemID, _, _, _, _, classID = C_Item.GetItemInfoInstant(link)
	-- Weapons and armor of the same ID can differ in value, and battle pets have no ID.
	local key = itemID
	local isGear = classID == Enum.ItemClass.Weapon or classID == Enum.ItemClass.Armor
	if not itemID or isGear then
		key = link:match("|H(.-)|h")
	end
	RecordSpot(itemID, count, isGear and link or nil)
	ns.AddItem(key, itemID, link, count)
	ns.AddLooted(itemID, count)
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("LOOT_READY")
eventFrame:RegisterEvent("LOOT_CLOSED")
eventFrame:RegisterEvent("CHAT_MSG_LOOT")
eventFrame:RegisterEvent("CHAT_MSG_MONEY")
eventFrame:SetScript("OnEvent", function(_, event, text)
	if event == "LOOT_READY" then
		-- Can fire more than once for one window
		if not windowOpen then
			windowOpen = true
			isNewVisit = true
			kind = ReadSource()
			openedNode = nil
			if kind == "node" then
				openedNode = { time = GetServerTime(), guid = GetLootSourceInfo(1) }
				ns.OnGather()
			end
		end
	elseif event == "LOOT_CLOSED" then
		windowOpen = false
		closedAt = GetTime()
	elseif IsSecret(text) then
		return
	elseif event == "CHAT_MSG_LOOT" then
		OnLoot(text)
	elseif event == "CHAT_MSG_MONEY" then
		local copper = ns.ReadMoney(text)
		if copper > 0 then
			ns.AddAreaMoney(copper)
			ns.AddMoney(copper)
		end
	end
end)
