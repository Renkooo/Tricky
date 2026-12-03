extends Node
## OS-specific paths. The ONLY place in the game that knows about OS differences.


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

