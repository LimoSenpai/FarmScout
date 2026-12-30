-- Which items teach profession knowledge.
local _, ns = ...

-- The Midnight drops from gathering, disenchanting and treasures
local KNOWN = {}
for _, itemID in ipairs({
	237496, 237506, -- Mining
	238465, 238466, -- Herbalism
	238625, 238626, 238627, -- Skinning
	267654, 267655, -- Enchanting
}) do
	KNOWN[itemID] = true
end
for itemID = 259188, 259203 do -- Two for each crafting profession
	KNOWN[itemID] = true
end

local isEnglish = GetLocale():sub(1, 2) == "en"

-- Others, such as books, say it in their tooltip: "Study to increase your ... Knowledge
-- by 3". Only the English text is known.
local function SaysSo(link)
	local data = C_TooltipInfo.GetHyperlink(link)
	if not data or not data.lines or #data.lines < 2 then
		return nil -- Not loaded yet
	end
	for _, line in ipairs(data.lines) do
		local text = line.leftText
		if text and not (issecretvalue and issecretvalue(text)) and text:find("Knowledge by %d") then
			return true
		end
	end
	return false
end

function ns.IsKnowledgeItem(itemID, link)
	if not itemID then
		return false -- Battle pets
	end
	if KNOWN[itemID] == nil and isEnglish then
		KNOWN[itemID] = SaysSo(link)
	end
	return KNOWN[itemID] == true
end
