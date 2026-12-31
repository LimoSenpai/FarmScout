-- Puts gathered items into the warband bank when the player opens a bank, if they want that.
-- The items are picked up and put down one by one, as a player would, because an amount can
-- have to stay in the bags. The next one waits until the game has moved the last.
local _, ns = ...

local LAST_BAG = 5 -- 0 is the backpack, 5 the reagent bag
local STEP = 0.2 -- Seconds from one move to the next
local MAX_WAITS = 25 -- Steps in a row without a move, before giving up
local MAX_NAMES = 5 -- In the chat line
local OTHER_KINDS = { [5] = true, [6] = true, [8] = true, [10] = true } -- Cloth, leather, food and fish, elements

local isOpen = false
local run -- What is being stored: plan and before (amounts by item), waits and isFull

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

local function IsWanted(itemID)
	local wanted, kind = ns.GetSetting("warbankKind"), ns.GetGatherKind(itemID)
	if wanted == "all" then
		return IsMaterial(itemID)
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
	if itemID and IsMaterial(itemID) then
		local looted = Looted()
		looted[itemID] = (looted[itemID] or 0) + count
	end
end

-- Calls callback(bag, slot, info) for each stack in the bags that the warband bank takes.
local function EachStack(callback)
	for bag = 0, LAST_BAG do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID then
				local place = ItemLocation:CreateFromBagAndSlot(bag, slot)
				-- What can still be refunded would lose that
				if C_Bank.IsItemAllowedInBankType(Enum.BankType.Account, place) and not C_Item.CanBeRefunded(place) then
					callback(bag, slot, info)
				end
			end
		end
	end
end

local function CountBags()
	local counts = {}
	EachStack(function(_, _, info)
		counts[info.itemID] = (counts[info.itemID] or 0) + info.stackCount
	end)
	return counts
end

-- How many of each item to store, or nil if there is nothing.
local function Plan(counts)
	local plan, keep, looted = {}, ns.GetSetting("warbankKeep"), Looted()
	for itemID, count in pairs(counts) do
		if IsWanted(itemID) then
			local amount = count - keep
			if ns.GetSetting("warbankSource") == "looted" then
				amount = math.min(amount, looted[itemID] or 0)
			end
			if amount > 0 then
				plan[itemID] = amount
			end
		end
	end
	return next(plan) and plan or nil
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
local function FindPlace(itemID)
	local size = C_Item.GetItemMaxStackSizeByID(itemID) or 1
	local emptyTab, emptySlot
	for _, tab in ipairs(GetTabs()) do
		for slot = 1, C_Container.GetContainerNumSlots(tab.ID) do
			local info = C_Container.GetContainerItemInfo(tab.ID, slot)
			if not info then
				if not emptyTab then
					emptyTab, emptySlot = tab.ID, slot
				end
			elseif info.itemID == itemID and info.stackCount < size and not info.isLocked then
				return tab.ID, slot, size - info.stackCount
			end
		end
	end
	return emptyTab, emptySlot, size
end

-------------------------------------------------------------------------------
-- Storing it
-------------------------------------------------------------------------------

local function Report(stored, isFull)
	local parts, more = {}, 0
	for itemID, count in pairs(stored) do
		if #parts < MAX_NAMES then
			local _, link = C_Item.GetItemInfo(itemID)
			table.insert(parts, count .. " " .. (link or "of item " .. itemID))
		else
			more = more + 1
		end
	end
	if #parts > 0 and ns.GetSetting("warbankChat") then
		ns.Print("Stored in the warband bank: " .. table.concat(parts, ", ")
			.. (more > 0 and " and " .. more .. " more." or "."))
	end
	if isFull then
		ns.Print("The warband bank has no room for the rest of your gathered items.")
	end
end

-- What was sold or used since must not make later ones count as looted.
local function TakeOff(looted, before, stored)
	for itemID, count in pairs(looted) do
		local left = math.min(count, before[itemID] or 0) - (stored[itemID] or 0)
		looted[itemID] = left > 0 and left or nil
	end
end

local function Finish()
	local before, isFull, stored = run.before, run.isFull, {}
	run = nil
	local after = CountBags()
	for itemID, count in pairs(before) do
		local left = after[itemID] or 0
		if left < count then
			stored[itemID] = count - left
		end
	end
	TakeOff(Looted(), before, stored)
	Report(stored, isFull)
end

-- Moves one stack or a part of it. Returns false while the game is still busy with the last
-- one, or while the player is holding something.
local function MoveOne()
	local bag, slot, itemID, amount
	local isBusy = GetCursorInfo() ~= nil
	EachStack(function(atBag, atSlot, info)
		if info.isLocked then
			isBusy = true
		elseif not bag and run.plan[info.itemID] then
			bag, slot, itemID, amount = atBag, atSlot, info.itemID, info.stackCount
		end
	end)
	if isBusy then
		return false
	elseif not bag then
		run.plan = {} -- The player took the rest away
		return true
	end
	local tab, tabSlot, room = FindPlace(itemID)
	if not tab then
		run.plan[itemID] = nil
		run.isFull = true
		return true
	end
	local count = math.min(amount, run.plan[itemID], room)
	if count == amount then
		C_Container.PickupContainerItem(bag, slot)
	else
		C_Container.SplitContainerItem(bag, slot, count)
	end
	C_Container.PickupContainerItem(tab, tabSlot)
	if GetCursorInfo() then
		ClearCursor() -- The bank didn't take it
	end
	run.plan[itemID] = run.plan[itemID] > count and run.plan[itemID] - count or nil
	return true
end

local function IsSettled()
	local isSettled = true
	EachStack(function(_, _, info)
		isSettled = isSettled and not info.isLocked
	end)
	return isSettled
end

local function Step(thisRun)
	if run ~= thisRun then
		return
	end
	local isDone = next(run.plan) == nil
	if isDone and IsSettled() or run.waits > MAX_WAITS or not C_Bank.CanUseBank(Enum.BankType.Account) then
		return Finish()
	end
	run.waits = not isDone and MoveOne() and 0 or run.waits + 1
	C_Timer.After(STEP, function()
		Step(thisRun)
	end)
end

local function Start()
	if run or not isOpen or not ns.GetSetting("warbankStore") or not C_Bank.CanUseBank(Enum.BankType.Account) then
		return
	end
	local before = CountBags()
	local plan = Plan(before)
	if plan then
		run = { plan = plan, before = before, waits = 0 }
		Step(run)
	else
		TakeOff(Looted(), before, {})
	end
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
		C_Timer.After(0.5, Start)
	elseif run then
		Finish()
	end
end)
