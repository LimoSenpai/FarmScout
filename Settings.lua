-- The settings as plain data, so that any window can list and change them later.
local _, ns = ...

ns.settings = {
	{
		key = "countMoney",
		default = true,
		label = "Count looted gold",
		explanation = "Adds the money you loot to the value of a session.",
	},
	{
		key = "historySize",
		default = 200,
		label = "Sessions to keep",
		explanation = "The oldest finished sessions are removed beyond this number.",
	},
}

function ns.GetSetting(key)
	return ns.db.settings[key]
end

function ns.SetSetting(key, value)
	ns.db.settings[key] = value
	ns.Changed()
end

function ns.StartSettings()
	for _, setting in ipairs(ns.settings) do
		if ns.db.settings[setting.key] == nil then
			ns.db.settings[setting.key] = setting.default
		end
	end
end
