-- FarmHud also moves the game's only minimap. If both addons are on, FarmScout asks once
-- whether to turn FarmHud off.
local _, ns = ...

local OTHER = "FarmHud"

StaticPopupDialogs.FARMSCOUT_FARMHUD = {
	text = "FarmScout and FarmHud are both on. Both move the game's minimap, so they can get in each other's way.\n\n"
		.. "Turn FarmHud off? This reloads the game's interface. If you keep both, close one map before you open the other.",
	button1 = "Turn FarmHud off",
	button2 = "Keep both",
	OnAccept = function()
		ns.db.askedFarmHud = true
		C_AddOns.DisableAddOn(OTHER)
		ReloadUI()
	end,
	OnCancel = function()
		ns.db.askedFarmHud = true
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", function()
	if not ns.db.askedFarmHud and C_AddOns.IsAddOnLoaded(OTHER) then
		StaticPopup_Show("FARMSCOUT_FARMHUD")
	end
end)
