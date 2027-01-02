extends RefCounted
## Device/browser-local preferences, independent of campaign autosaves.
const PATH := "user://turn-over-preferences.cfg"

static func powers_enabled(path: String = PATH) -> bool:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return true
	var value = config.get_value("gameplay","faction_powers",true)
	return value if value is bool else true

static func save_powers(enabled: bool,path: String = PATH) -> bool:
	var config := ConfigFile.new()
	config.load(path)
	config.set_value("gameplay","faction_powers",enabled)
	return config.save(path) == OK
