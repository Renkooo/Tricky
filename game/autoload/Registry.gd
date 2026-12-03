extends Node
## Loads data (modes, maps, presets, campaign levels) from res:// and the user data folder.
## User files override res:// files with the same id. Spells/chaos are added
## here in the milestone that introduces them.

const MODE_FIELDS: Dictionary[String, int] = {
	"name_key": TYPE_STRING, "script": TYPE_STRING, "needs": TYPE_ARRAY, "min_players": TYPE_FLOAT,
	"max_players": TYPE_FLOAT, "teams": TYPE_BOOL, "spells_default": TYPE_BOOL,
	"defaults": TYPE_DICTIONARY,
}

var modes: Dictionary[String, Dictionary] = {}
var maps: Dictionary[String, Dictionary] = {}
var presets: Dictionary[String, Dictionary] = {}
var campaign: Dictionary[String, Dictionary] = {}
var spells: Dictionary[String, Dictionary] = {}
var chaos: Dictionary[String, Dictionary] = {}


func _ready() -> void:
	reload()
	load_tuning()
	print_summary()


## (Re)loads all data folders.
func reload() -> void:
	modes = load_modes("res://modes")
	maps = load_json_dir_set(_dirs("maps"), _map_ok)
	presets = load_json_dir_set(_dirs("presets"))
	campaign = load_json_dir_set(_dirs("campaign"))
	spells = SpellCatalog.load_spells()
	chaos = ChaosCatalog.load_events()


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
	print("Registry: %d modes %s, %d maps %s, %d presets %s, %d campaign levels" % [
		modes.size(), modes.keys(), maps.size(), maps.keys(), presets.size(), presets.keys(),
		campaign.size()])


## Ids of the maps that list `mode_id` in their `modes`, sorted.
func maps_for_mode(mode_id: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in maps:
		if mode_id in (maps[id].get("modes", []) as Array):
			out.append(id)
	out.sort()
	return out


## Map filter: errors skip the map (push_warning), warnings are only printed.
func _map_ok(map: Dictionary, path: String) -> bool:
	var items: Array[Dictionary] = MapValidator.validate(map, modes)
	for i: Dictionary in items:
		print("Map %s: %s: %s" % [path, i["level"], i["msg"]])
	if MapValidator.has_errors(items):
		push_warning("Registry: map %s skipped (invalid)" % path)
		return false
	return true


func _dirs(sub: String) -> Array[String]:
	return ["res://".path_join(sub), Paths.data_dir().path_join(sub)]


## Loads every *.json in the given dirs, keyed by "id". Later dirs override earlier ones.
## Invalid files are reported with push_error and skipped — never crashes.
static func load_json_dir_set(dirs: Array[String], accept: Callable = Callable()) -> Dictionary[String, Dictionary]:
	var out: Dictionary[String, Dictionary] = {}
	for dir: String in dirs:
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for file: String in DirAccess.get_files_at(dir):
			if not file.ends_with(".json"):
				continue
			var data: Dictionary = load_json(dir.path_join(file))
			if not data.is_empty() and (accept.is_null() or accept.call(data, dir.path_join(file))):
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


## Loads `<dir>/*/mode.json`, validated (docs/05 §3); bad modes are reported and skipped.
static func load_modes(dir: String) -> Dictionary[String, Dictionary]:
	var out: Dictionary[String, Dictionary] = {}
	for sub: String in DirAccess.get_directories_at(dir):
		var path: String = dir.path_join(sub).path_join("mode.json")
		if not FileAccess.file_exists(path):
			continue
		var data: Dictionary = load_json(path)
		if not data.is_empty() and validate_mode(data, path):
			out[data["id"]] = data
	return out


## True if the mode dictionary has every field of docs/05 §3 with the right type.
static func validate_mode(d: Dictionary, path: String) -> bool:
	for field: String in MODE_FIELDS:
		var v: Variant = d.get(field)
		if typeof(v) != MODE_FIELDS[field] and not (MODE_FIELDS[field] == TYPE_FLOAT and v is int):
			push_error("Registry: %s: field '%s' missing or wrong type" % [path, field])
			return false
	if not ResourceLoader.exists(d["script"]):
		push_error("Registry: %s: script '%s' not found" % [path, d["script"]])
		return false
	return true
