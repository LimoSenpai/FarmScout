-- What one item is worth, in copper.
local _, ns = ...

-- MarketKeeper 1.0.0 has no prices. This is the function FarmScout asks for:
-- MarketKeeper.GetPrice(itemID) returns the price of one item in copper, or nil.
local function MarketPrice(itemID)
	local market = MarketKeeper
	if type(market) ~= "table" or type(market.GetPrice) ~= "function" then
		return nil
	end
	-- An error in another addon must not cost the player their loot record.
	local ok, price = pcall(market.GetPrice, itemID)
	if ok and type(price) == "number" and price > 0 then
		return price
	end
end

-- Returns the price and where it comes from: "market" or "vendor".
-- Returns nil while the game hasn't loaded the item yet.
function ns.GetPrice(itemID, link)
	local price = itemID and MarketPrice(itemID)
	if price then
		return price, "market"
	end
	local sellPrice = select(11, C_Item.GetItemInfo(link))
	if sellPrice then
		return sellPrice, "vendor"
	end
end
