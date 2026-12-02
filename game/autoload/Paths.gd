extends Node
## OS-specific paths. The ONLY place in the game that knows about OS differences.

const DATA_SUBDIRS: Array[String] = ["maps", "presets", "campaign", "config"]


func _ready() -> void:
	if OS.has_feature("macos") and not OS.has_feature("editor"):
		_copy_defaults_if_missing()


## Folder with user-editable data (maps, presets, campaign) that overrides res:// defaults.
## Windows: <exe_dir>/data. macOS & others: user://data (~/Library/Application Support/Tricky/data).
func data_dir() -> String:
	if OS.has_feature("windows") and not OS.has_feature("editor"):
		return OS.get_executable_path().get_base_dir().path_join("data")
	return ProjectSettings.globalize_path("user://data")


## Opens the user data folder in the OS file browser.
func open_data_dir() -> void:
	DirAccess.make_dir_recursive_absolute(data_dir())
	OS.shell_open(data_dir())


## macOS: an .app bundle must not be modified, so defaults are copied to user data on first launch.
func _copy_defaults_if_missing() -> void:
	for sub: String in DATA_SUBDIRS:
		if sub == "config":
			continue  # tuning.json defaults come from res://; a copy here would go stale and override updates
		var dst: String = data_dir().path_join(sub)
		if DirAccess.dir_exists_absolute(dst) or not DirAccess.dir_exists_absolute("res://".path_join(sub)):
			continue
		DirAccess.make_dir_recursive_absolute(dst)
		for file: String in DirAccess.get_files_at("res://".path_join(sub)):
			if file.ends_with(".json"):
				DirAccess.copy_absolute("res://".path_join(sub).path_join(file), dst.path_join(file))
