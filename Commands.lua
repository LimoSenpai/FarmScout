-- The slash commands, until there is a window.
local _, ns = ...

local MAX_ITEMS = 10

local function Coins(copper)
	return C_CurrencyInfo.GetCoinTextureString(math.floor(copper))
end

local function Duration(seconds)
	local minutes = math.floor(seconds / 60)
	if minutes < 60 then
		return format("%d min %d s", minutes, seconds % 60)
	end
	return format("%d h %d min", math.floor(minutes / 60), minutes % 60)
end

local function Show(summary, title)
	ns.Print(format("%s: %s, %s, %s per hour.", title, Duration(summary.seconds),
		Coins(summary.value), Coins(summary.goldPerHour)))
	for index, item in ipairs(summary.items) do
		if index > MAX_ITEMS then
			print(format("  and %d more", #summary.items - MAX_ITEMS))
			break
		end
		local note = item.source == "vendor" and " (vendor price)" or not item.price and " (no price yet)" or ""
		print(format("  %s x%d: %s%s", item.link, item.count, Coins(item.value), note))
	end
	if summary.money > 0 then
		print("  Looted gold: " .. Coins(summary.money))
	end
end

local function ShowLatest()
	local running = ns.GetSession()
	local history = ns.GetHistory()
	if running then
		Show(running, "This session")
	elseif #history > 0 then
		Show(ns.Summarize(history[#history]), "Last session")
	else
		ns.Print("No session yet. Start one with /farmscout start.")
	end
end

SLASH_FARMSCOUT1 = "/farmscout"
SlashCmdList.FARMSCOUT = function(message)
	local command = strtrim(message or ""):lower()
	if command == "start" then
		if ns.StartSession() then
			ns.Print("Session started. Happy farming!")
		else
			ns.Print("A session is already running.")
		end
	elseif command == "stop" then
		local session, isKept = ns.StopSession()
		if not session then
			ns.Print("No session is running.")
		elseif isKept then
			Show(ns.Summarize(session), "Session saved")
		else
			ns.Print("Session stopped. Nothing was looted, so it isn't saved.")
		end
	elseif command == "show" then
		ShowLatest()
	else
		ns.Print("/farmscout start, /farmscout stop or /farmscout show")
	end
end
