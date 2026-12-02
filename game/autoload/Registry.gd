extends Node
## Loads data (maps, presets, campaign levels) from res:// and the user data folder.
## User files override res:// files with the same id. Modes/spells/chaos/materials are added
## here in the milestone that introduces them.

var maps: Dictionary[String, Dictionary] = {}
var presets: Dictionary[String, Dictionary] = {}
var campaign: Dictionary[String, Dictionary] = {}


func _ready() -> void:
	reload()
	load_tuning()
	print_summary()


## (Re)loads all data folders.
func reload() -> void:
	maps = load_json_dir_set(_dirs("maps"))
	presets = load_json_dir_set(_dirs("presets"))
	campaign = load_json_dir_set(_dirs("campaign"))


## Applies config/tuning.json from res:// and then the user data folder (user keys win),
## and pushes gravity into the default physics space.
func load_tuning() -> void:
	for dir: String in _dirs("config"):
		var path: String = dir.path_join("tuning.json")
		if FileAccess.file_exists(path):
			Tuning.apply(load_json(path))
	Tuning.apply_gravity(get_viewport().find_world_2d().space)


## Prints a one-line overview of everything loaded.
func print_summary() -> void:
	print("Registry: %d maps %s, %d presets %s, %d campaign levels" % [
		maps.size(), maps.keys(), presets.size(), presets.keys(), campaign.size()])


func _dirs(sub: String) -> Array[String]:
	return ["res://".path_join(sub), Paths.data_dir().path_join(sub)]


## Loads every *.json in the given dirs, keyed by "id". Later dirs override earlier ones.
## Invalid files are reported with push_error and skipped — never crashes.
static func load_json_dir_set(dirs: Array[String]) -> Dictionary[String, Dictionary]:
	var out: Dictionary[String, Dictionary] = {}
	for dir: String in dirs:
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for file: String in DirAccess.get_files_at(dir):
			if not file.ends_with(".json"):
				continue
			var data: Dictionary = load_json(dir.path_join(file))
			if not data.is_empty():
				out[data["id"]] = data
	return out


## Parses one data file. Returns {} (and reports why) if it is not valid.
static func load_json(path: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		push_error("Registry: %s line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	if not json.data is Dictionary:
		push_error("Registry: %s is not a JSON object" % path)
		return {}
	var data: Dictionary = json.data
	if not data.get("format_version") is float:
		push_error("Registry: %s: missing field 'format_version'" % path)
		return {}
	if not data.get("id") is String:
		push_error("Registry: %s: missing field 'id'" % path)
		return {}
	return data
