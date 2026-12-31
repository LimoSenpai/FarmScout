-- What happens when the player opens a bank, if they want it: gathered items go into the
-- warband bank, and what this character needs comes out of it (the list is in WarbankTab.lua).
-- The items are picked up and put down one by one, as a player would, because it is often
-- only a part of a stack. The next one waits until the game has moved the last.
local _, ns = ...

local LAST_BAG, REAGENT_BAG = 5, 5 -- 0 is the backpack
local STEP = 0.2 -- Seconds from one move to the next
local MAX_WAITS = 25 -- Steps in a row without a move, before giving up
local MOVE_WAITS = 10 -- Steps until a move that didn't show up counts as failed
local MAX_TRIES = 3 -- For one item
local MAX_NAMES = 5 -- In a chat line
local OTHER_KINDS = { [5] = true, [6] = true, [8] = true, [10] = true } -- Cloth, leather, food and fish, elements

local isOpen = false
local lastShort -- What the chat said last about items that are missing
-- What is being moved: store and take (amounts by item), short (what the bank has too little
-- of), before (what was in the bags), waits, isBankFull and
-- areBagsFull. move: the one that the game is working on, avoid: places where one failed,
-- tries: failed ones by item, hasFailed: gave up on an item, splitsHere: see MoveOne
local run

-------------------------------------------------------------------------------
-- What to store
-------------------------------------------------------------------------------

local function IsMaterial(itemID)
	if ns.GetGatherKind(itemID) then
		return true
	end
	local _, _, _, _, _, class, subclass = C_Item.GetItemInfoInstant(itemID)
	return class == Enum.ItemClass.Tradegoods and OTHER_KINDS[subclass] == true
end

-- What has "Crafting Reagent" in its tooltip
local function IsReagent(itemID)
	local name = C_Item.GetItemInfo(itemID)
	if name then
		return select(17, C_Item.GetItemInfo(itemID)) == true
	end
	-- Not loaded yet, but its class is always known
	return select(6, C_Item.GetItemInfoInstant(itemID)) == Enum.ItemClass.Tradegoods
end

-- What professions need
function ns.IsReagent(itemID)
	return ns.GetGatherKind(itemID) ~= nil or IsReagent(itemID)
end

local function IsWanted(itemID)
	local wanted, kind = ns.GetSetting("warbankKind"), ns.GetGatherKind(itemID)
	if wanted == "all" then
		return IsMaterial(itemID)
	elseif wanted == "reagents" then
		return ns.IsReagent(itemID)
	end
	return kind ~= nil and (wanted == "both" or wanted == kind)
end

-- What this character looted and hasn't stored yet, by item. It also counts without a session.
local function Looted()
	local me = UnitGUID("player")
	ns.db.looted[me] = ns.db.looted[me] or {}
	return ns.db.looted[me]
end

function ns.AddLooted(itemID, count)
	if itemID and (IsMaterial(itemID) or IsReagent(itemID)) then
		local looted = Looted()
		looted[itemID] = (looted[itemID] or 0) + count
	end
end

local function EachStackIn(bag, callback)
	for slot = 1, C_Container.GetContainerNumSlots(bag) do
		local info = C_Container.GetContainerItemInfo(bag, slot)
		if info and info.itemID then
			callback(bag, slot, info)
		end
	end
end

-- These call callback(bag, slot, info) for each stack.
local function EachInBags(callback)
	for bag = 0, LAST_BAG do
		EachStackIn(bag, callback)
	end
end

local function EachInBank(callback)
	for _, tab in ipairs(C_Bank.FetchPurchasedBankTabIDs(Enum.BankType.Account)) do
		EachStackIn(tab, callback)
	end
end

-- Only what the warband bank takes
local function EachToStore(callback)
	EachInBags(function(bag, slot, info)
		local place = ItemLocation:CreateFromBagAndSlot(bag, slot)
		-- What can still be refunded would lose that
		if C_Bank.IsItemAllowedInBankType(Enum.BankType.Account, place) and not C_Item.CanBeRefunded(place) then
			callback(bag, slot, info)
		end
	end)
end

local function Count(Each)
	local counts = {}
	Each(function(_, _, info)
		counts[info.itemID] = (counts[info.itemID] or 0) + info.stackCount
	end)
	return counts
end

function ns.CountBags()
	return Count(EachInBags)
end

-------------------------------------------------------------------------------
-- What a crafter takes out
-------------------------------------------------------------------------------

-- The professions that make things, by the number of their skill line. line: the part of it
-- that belongs to Midnight. A newer expansion has a higher number, see NewestLine.
ns.CRAFTS = {
	{ id = 171, name = "Alchemy", line = 2906 },
	{ id = 164, name = "Blacksmithing", line = 2907 },
	{ id = 333, name = "Enchanting", line = 2909 },
	{ id = 202, name = "Engineering", line = 2910 },
	{ id = 773, name = "Inscription", line = 2913 },
	{ id = 755, name = "Jewelcrafting", line = 2914 },
	{ id = 165, name = "Leatherworking", line = 2915 },
	{ id = 197, name = "Tailoring", line = 2918 },
	{ id = 185, name = "Cooking", line = 2908 },
}

-- The list of a profession, for all characters: amounts by item, to have in the bags.
function ns.GetTakeOut(craftID)
	ns.db.takeOut[craftID] = ns.db.takeOut[craftID] or {}
	return ns.db.takeOut[craftID]
end

local newestLines -- By profession, once the game has told them

-- Each expansion has its own part of a profession, with its own level. This is the number of
-- the newest one, whether this character has learned it or not.
local function NewestLine(craft)
	if not newestLines then
		local all = C_TradeSkillUI.GetAllProfessionTradeSkillLines()
		if not all or #all == 0 then
			return craft.line
		end
		newestLines = {}
		for _, line in ipairs(all) do
			local info = C_TradeSkillUI.GetProfessionInfoBySkillLineID(line)
			local parent = info and info.parentProfessionID
			if parent then
				newestLines[parent] = math.max(newestLines[parent] or 0, line)
			end
		end
	end
	return math.max(newestLines[craft.id] or 0, craft.line)
end

-- Returns whether this character has a profession, the name of its part for the current
-- expansion ("Midnight Alchemy"), and the level and the highest level in that part. Without
-- the levels, that part isn't learned, or the game doesn't tell.
function ns.GetCraftLevel(craft)
	local first, second, _, _, cooking = GetProfessions()
	local hasCraft, level, highest, learnedName = false, nil, nil, nil
	for _, index in pairs({ first or false, second or false, cooking or false }) do
		if index then
			local _, _, itsLevel, itsHighest, _, _, id, _, _, _, name = GetProfessionInfo(index)
			if id == craft.id then
				hasCraft, level, highest, learnedName = true, itsLevel, itsHighest, name
			end
		end
	end

	local line = NewestLine(craft)
	local name = C_TradeSkillUI.GetTradeSkillDisplayName(line)
	local info = C_TradeSkillUI.GetProfessionInfoBySkillLineID(line)
	if not name or name == "" then
		name = info and info.professionName or craft.name
	end
	if not hasCraft then
		return false, name
	end
	-- The professions book has the level of the newest part that this character has learned,
	-- which can be one of an older expansion. So it only counts if the name is the same.
	local otherName = info and info.professionName ~= C_TradeSkillUI.GetTradeSkillDisplayName(craft.id) and info.professionName
	if learnedName and (learnedName == name or learnedName == otherName) then
		return true, name, level, highest
	elseif info and (info.skillLevel or 0) > 0 and (info.maxSkillLevel or 0) > 0 then
		return true, name, info.skillLevel, info.maxSkillLevel
	end
	return true, name
end

function ns.IsMaxCraft(craft)
	local _, _, level, highest = ns.GetCraftLevel(craft)
	return level ~= nil and highest > 0 and level >= highest
end

-- What this character should have in the bags: the lists of the professions that it has at
-- the highest level of the current expansion. If two of them have the same item, the larger
-- amount counts.
function ns.GetNeeded()
	local needed = {}
	for _, craft in ipairs(ns.CRAFTS) do
		if ns.IsMaxCraft(craft) then
			for itemID, amount in pairs(ns.GetTakeOut(craft.id)) do
				needed[itemID] = math.max(needed[itemID] or 0, amount)
			end
		end
	end
	return needed
end

-- How many of each item to store. What this character needs for crafting stays in the bags.
local function PlanStore()
	local plan, looted, needed = {}, Looted(), ns.GetNeeded()
	if not ns.GetSetting("warbankStore") then
		return plan
	end
	for itemID, count in pairs(Count(EachToStore)) do
		if IsWanted(itemID) then
			local amount = count - math.max(ns.GetSetting("warbankKeep"), needed[itemID] or 0)
			if ns.GetSetting("warbankSource") == "looted" then
				amount = math.min(amount, looted[itemID] or 0)
			end
			if amount > 0 then
				plan[itemID] = amount
			end
		end
	end
	return plan
end

-- How many of each item to take out, and how many are missing for that.
local function PlanTake(inBags, inBank)
	local plan, short = {}, {}
	for itemID, wanted in pairs(ns.GetNeeded()) do
		local missing = wanted - (inBags[itemID] or 0)
		local amount = math.min(missing, inBank[itemID] or 0)
		if amount > 0 then
			plan[itemID] = amount
		end
		if missing > amount and missing > 0 then
			short[itemID] = missing - math.max(amount, 0)
		end
	end
	return plan, short
end

-------------------------------------------------------------------------------
-- Where to put it
-------------------------------------------------------------------------------

-- The tabs of the warband bank: first those that the player set to reagents, then those
-- for anything, then the others.
local function GetTabs()
	local reagents = bit.bor(Enum.BagSlotFlags.ClassReagents, Enum.BagSlotFlags.ClassProfessionGoods)
	local others = bit.bor(Enum.BagSlotFlags.ClassEquipment, Enum.BagSlotFlags.ClassConsumables,
		Enum.BagSlotFlags.ClassJunk, Enum.BagSlotFlags.ClassQuestItems)
	local tabs = {}
	for i, tab in ipairs(C_Bank.FetchPurchasedBankTabData(Enum.BankType.Account)) do
		local rank = bit.band(tab.depositFlags, reagents) > 0 and 1 or bit.band(tab.depositFlags, others) == 0 and 2 or 3
		tabs[i] = { ID = tab.ID, order = rank * 100 + i }
	end
	table.sort(tabs, function(a, b)
		return a.order < b.order
	end)
	return tabs
end

-- Returns tab, slot and how many fit there: a stack that isn't full, or else an empty slot.
local function IsAvoided(bag, slot)
	return run.avoid[bag * 1000 + slot]
end

local function FindInBank(itemID, isOnlyEmpty)
	local size = C_Item.GetItemMaxStackSizeByID(itemID) or 1
	local emptyTab, emptySlot
	for _, tab in ipairs(GetTabs()) do
		for slot = 1, C_Container.GetContainerNumSlots(tab.ID) do
			local info = C_Container.GetContainerItemInfo(tab.ID, slot)
			if IsAvoided(tab.ID, slot) then
				info = nil -- A move to this place failed
			elseif not info then
				if not emptyTab then
					emptyTab, emptySlot = tab.ID, slot
				end
			elseif not isOnlyEmpty and info.itemID == itemID and info.stackCount < size and not info.isLocked then
				return tab.ID, slot, size - info.stackCount
			end
		end
	end
	return emptyTab, emptySlot, size
end

-- The same in the bags. The reagent bag comes first, and only takes reagents. Bags for one
-- profession are left alone.
local function FindInBags(itemID, isOnlyEmpty)
	local size = C_Item.GetItemMaxStackSizeByID(itemID) or 1
	local isReagent = IsReagent(itemID)
	local emptyBag, emptySlot
	for i = 0, LAST_BAG do
		local bag = (i + REAGENT_BAG) % (LAST_BAG + 1)
		local _, family = C_Container.GetContainerNumFreeSlots(bag)
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if IsAvoided(bag, slot) then
				info = nil -- A move to this place failed
			elseif not info then
				local fits = bag == REAGENT_BAG and isReagent or bag ~= REAGENT_BAG and (family or 0) == 0
				if fits and not emptyBag then
					emptyBag, emptySlot = bag, slot
				end
			elseif not isOnlyEmpty and info.itemID == itemID and info.stackCount < size and not info.isLocked then
				return bag, slot, size - info.stackCount
			end
		end
	end
	return emptyBag, emptySlot, size
end

-------------------------------------------------------------------------------
-- Moving it
-------------------------------------------------------------------------------

local function Names(counts)
	local parts, more = {}, 0
	for itemID, count in pairs(counts) do
		if #parts < MAX_NAMES then
			local _, link = C_Item.GetItemInfo(itemID)
			table.insert(parts, count .. " " .. (link or "of item " .. itemID))
		else
			more = more + 1
		end
	end
	table.sort(parts)
	return table.concat(parts, ", ") .. (more > 0 and " and " .. more .. " more" or "") .. "."
end

local function Report(stored, taken, ended)
	if ns.GetSetting("warbankChat") then
		if next(stored) then
			ns.Print("Stored in the warband bank: " .. Names(stored))
		end
		if next(taken) then
			ns.Print("Taken out of the warband bank: " .. Names(taken))
		end
		-- Not each time a bank opens, if it is still the same
		local short = next(ended.short) and Names(ended.short)
		if short and short ~= lastShort then
			ns.Print("The warband bank has too little. Still missing: " .. short)
		end
		lastShort = short
	end
	if ended.isBankFull then
		ns.Print("The warband bank has no room for the rest of your gathered items.")
	end
	if ended.hasFailed then
		ns.Print("Some items couldn't be moved. Close and open the bank to try again.")
	end
	if ended.areBagsFull then
		ns.Print("Your bags have no room for the rest of your list.")
	end
end

-- What was sold or used since must not make later ones count as looted.
local function TakeOff(looted, before, stored)
	for itemID, count in pairs(looted) do
		local left = math.min(count, before[itemID] or 0) - (stored[itemID] or 0)
		looted[itemID] = left > 0 and left or nil
	end
end

-- Remembers what is in the warband bank, for the list of items to take out.
local function Remember(inBank)
	ns.db.warbank = inBank or Count(EachInBank)
	ns.RefreshTakeOut()
end

-- isGone: the bank is closed, so that nothing can be read from it
local function Finish(isGone)
	local ended, stored, taken = run, {}, {}
	run = nil
	local after = ns.CountBags()
	for itemID in pairs(ended.wasStoring) do
		local gone = (ended.before[itemID] or 0) - (after[itemID] or 0)
		stored[itemID] = gone > 0 and gone or nil
	end
	for itemID in pairs(ended.wasTaking) do
		local new = (after[itemID] or 0) - (ended.before[itemID] or 0)
		taken[itemID] = new > 0 and new or nil
	end
	TakeOff(Looted(), ended.before, stored)
	Report(stored, taken, ended)
	if isGone then
		ns.RefreshTakeOut()
	else
		Remember()
	end
end

-- Whether the game is still busy with the last move
local function IsBusy()
	local isBusy = false
	local function Check(_, _, info)
		isBusy = isBusy or info.isLocked
	end
	EachInBags(Check)
	EachInBank(Check)
	return isBusy
end

-- Both sides of a move can show up at different times, the warband bank often later than the
-- bags. Until then its new place still looks empty, and the next item would be put there too.
-- Returns whether the last move is over, and takes it off the plan if it worked.
local function IsMoveOver()
	local move = run.move
	if not move then
		return true
	end
	local from = C_Container.GetContainerItemInfo(move.bag, move.slot)
	local to = C_Container.GetContainerItemInfo(move.toBag, move.toSlot)
	local hasLeft = not from or from.itemID ~= move.itemID or from.stackCount ~= move.amount
	local hasArrived = to ~= nil and to.itemID == move.itemID and to.stackCount >= move.goal
	move.waits = move.waits + 1
	if not (hasLeft and hasArrived) and move.waits <= MOVE_WAITS then
		return false
	end
	run.move = nil
	local plan, itemID = move.plan, move.itemID
	if hasLeft or hasArrived then
		if move.isHere then
			return true -- Now the new stack can go
		end
		plan[itemID] = plan[itemID] > move.count and plan[itemID] - move.count or nil
	else
		if move.isSplit then
			run.splitsHere = true
		end
		if not move.isSplit or move.isHere then
			run.avoid[move.toBag * 1000 + move.toSlot] = true
		end
		run.tries[itemID] = (run.tries[itemID] or 0) + 1
		if run.tries[itemID] >= MAX_TRIES then
			plan[itemID] = nil
			run.hasFailed = true
		end
	end
	return true
end

-- Moves one stack or a part of it. plan: the amounts that are left, Each: goes through the
-- stacks to take from, Find: looks for a place, FindHere: the same at the side it comes from.
-- Returns false if there is no room.
local function MoveOne(plan, Each, Find, FindHere)
	local bag, slot, itemID, amount
	Each(function(atBag, atSlot, info)
		local left = plan[info.itemID]
		-- Best the largest stack that can go as a whole
		if left and (not bag or info.stackCount <= left and (amount > plan[itemID] or itemID == info.itemID and info.stackCount > amount)) then
			bag, slot, itemID, amount = atBag, atSlot, info.itemID, info.stackCount
		end
	end)
	if not bag then
		wipe(plan) -- The player moved the rest
		return true
	end
	local isSplit = amount > plan[itemID]
	-- If splitting into the other side failed, split here and move the new stack after that.
	local isHere = isSplit and run.splitsHere
	local toBag, toSlot, room = (isHere and FindHere or Find)(itemID, isHere)
	if not toBag then
		plan[itemID] = nil
		return false
	end
	local count = math.min(amount, plan[itemID], room)
	local there = C_Container.GetContainerItemInfo(toBag, toSlot)
	if isSplit then
		C_Container.SplitContainerItem(bag, slot, count)
	else
		C_Container.PickupContainerItem(bag, slot) -- What has no room there stays here
	end
	C_Container.PickupContainerItem(toBag, toSlot)
	if GetCursorInfo() then
		ClearCursor() -- The game didn't take it
	end
	run.move = { plan = plan, itemID = itemID, count = count, amount = amount, isSplit = isSplit, isHere = isHere,
		bag = bag, slot = slot, toBag = toBag, toSlot = toSlot, waits = 0,
		goal = there and there.stackCount + count or count }
	return true
end

local function Step(thisRun)
	if run ~= thisRun then
		return
	end
	if not C_Bank.CanUseBank(Enum.BankType.Account) then
		return Finish(true)
	end
	-- While the player is holding something, nothing can be moved.
	if IsBusy() or GetCursorInfo() then
		run.waits = run.waits + 1
		if run.waits > MAX_WAITS then
			run.hasFailed = next(run.store) ~= nil or next(run.take) ~= nil
			return Finish()
		end
	elseif IsMoveOver() then
		run.waits = 0
		if next(run.store) then
			run.isBankFull = not MoveOne(run.store, EachToStore, FindInBank, FindInBags) or run.isBankFull
		elseif next(run.take) then
			run.areBagsFull = not MoveOne(run.take, EachInBank, FindInBags, FindInBank) or run.areBagsFull
		else
			return Finish()
		end
	end
	C_Timer.After(STEP, function()
		Step(thisRun)
	end)
end

function ns.IsWarbankOpen()
	return isOpen and C_Bank.CanUseBank(Enum.BankType.Account)
end

local function Start(isOnlyTaking)
	if run or not ns.IsWarbankOpen() then
		return
	end
	local before, inBank = ns.CountBags(), Count(EachInBank)
	Remember(inBank)
	local store = isOnlyTaking and {} or PlanStore()
	local take, short = PlanTake(before, inBank)
	run = { store = store, take = take, short = short, before = before, waits = 0,
		avoid = {}, tries = {},
		wasStoring = CopyTable(store), wasTaking = CopyTable(take) }
	Step(run)
end

function ns.TakeOutNow()
	lastShort = nil -- Whoever clicks wants to know
	Start(true)
end

-- A banker, or something that only opens the warband bank
local BANKS = { [Enum.PlayerInteractionType.Banker] = true, [Enum.PlayerInteractionType.AccountBanker] = true }

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW")
eventFrame:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE")
eventFrame:SetScript("OnEvent", function(_, event, interaction)
	if not BANKS[interaction] then
		return
	end
	isOpen = event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW"
	if isOpen then
		-- The game first has to load what is in the bank
		C_Timer.After(0.5, function()
			Start()
		end)
	elseif run then
		Finish(true)
	else
		ns.RefreshTakeOut()
	end
end)
