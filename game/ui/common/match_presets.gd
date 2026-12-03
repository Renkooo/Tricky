class_name MatchPresets
extends RefCounted
## The host's saved match setups in user://match_presets.cfg (one section per name).
## A preset = {settings: LobbyState.settings, bots: {count, skill}}. Pure file I/O, no UI.

const PATH := "user://match_presets.cfg"
const MAX_NAME_LEN := 24


static func names(path: String = PATH) -> Array[String]:
	var cf := ConfigFile.new()
	var out: Array[String] = []
	if cf.load(path) == OK:
		out.assign(cf.get_sections())
	out.sort()
	return out


static func clean_name(raw: String) -> String:
	return raw.strip_edges().left(MAX_NAME_LEN)


## False for an empty name.
static func save_preset(preset_name: String, settings: Dictionary, bots: Dictionary, path: String = PATH) -> bool:
	preset_name = clean_name(preset_name)
	if preset_name.is_empty():
		return false
	var cf := ConfigFile.new()
	cf.load(path)  # a missing file is fine
	cf.set_value(preset_name, "settings", settings.duplicate(true))
	cf.set_value(preset_name, "bots", bots.duplicate())
	return cf.save(path) == OK


## {settings, bots} or {} if missing.
static func load_preset(preset_name: String, path: String = PATH) -> Dictionary:
	var cf := ConfigFile.new()
	if cf.load(path) != OK or not cf.has_section(preset_name):
		return {}
	return {"settings": cf.get_value(preset_name, "settings", {}), "bots": cf.get_value(preset_name, "bots", {})}


static func delete_preset(preset_name: String, path: String = PATH) -> void:
	var cf := ConfigFile.new()
	if cf.load(path) == OK and cf.has_section(preset_name):
		cf.erase_section(preset_name)
		cf.save(path)
