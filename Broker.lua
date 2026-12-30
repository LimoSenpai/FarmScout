-- The entry for data broker displays, such as the plugins of EllesmereUI DataBars.
local ADDON, ns = ...

function ns.CreateBroker()
	LibStub("LibDataBroker-1.1"):NewDataObject(ADDON, {
		type = "launcher",
		label = "FarmScout",
		icon = "Interface\\AddOns\\" .. ADDON .. "\\icon.tga",
		OnClick = ns.LauncherClick,
		OnTooltipShow = function(tooltip)
			tooltip:AddLine("FarmScout", 1, 1, 1)
			ns.AddLauncherTooltip(tooltip)
		end,
	})
end
