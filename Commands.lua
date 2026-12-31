-- The /farmscout command.
local _, ns = ...

SLASH_FARMSCOUT1 = "/farmscout"
SlashCmdList.FARMSCOUT = function(message)
	local command = strtrim(message or ""):lower()
	if command == "" then
		ns.Toggle()
	elseif command == "show" then
		ns.Open()
	elseif command == "start" then
		if ns.StartSession() then
			ns.Print("Session started. Happy farming!")
		else
			ns.Print("A session is already running.")
		end
		ns.Open("session")
	elseif command == "stop" then
		ns.FinishSession()
	elseif command == "pause" then
		ns.TogglePause()
	elseif command == "hud" then
		ns.ToggleHud()
	elseif command == "route" then
		ns.Open("route")
	elseif command == "share" then
		ns.ToggleShare()
	elseif command == "bank" then
		ns.ToggleTakeOut()
	elseif command:find("option", 1, true) then
		ns.ToggleOptions()
	else
		ns.Print("/farmscout opens the window. Also: start, pause, stop, hud, route, share, bank and options.")
	end
end
