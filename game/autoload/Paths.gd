extends Node
## OS-specific paths. The ONLY place in the game that knows about OS differences.


## Folder with user-editable data (maps, presets, campaign) that overrides res:// defaults.
## Windows exports: <exe_dir>/data. macOS, Linux, and the Godot editor: user://data.
func data_dir() -> String:
	if OS.has_feature("windows") and not OS.has_feature("editor"):
		return OS.get_executable_path().get_base_dir().path_join("data")
	return ProjectSettings.globalize_path("user://data")


## Opens the user data folder in the OS file browser.
func open_data_dir() -> void:
	DirAccess.make_dir_recursive_absolute(data_dir())
	OS.shell_open(data_dir())


## Godot's log folder (project.godot debug/file_logging/log_path), as a global OS path.
## Windows: %APPDATA%\Tricky\logs, macOS: ~/Library/Application Support/Tricky/logs,
## Linux: ~/.local/share/Tricky/logs ($XDG_DATA_HOME).
func logs_dir() -> String:
	var log_path: String = str(ProjectSettings.get_setting("debug/file_logging/log_path", "user://logs/godot.log"))
	return ProjectSettings.globalize_path(log_path.get_base_dir())


## Crash reports saved after an unclean exit (CrashLog), next to the logs folder.
func crash_reports_dir() -> String:
	return ProjectSettings.globalize_path("user://crash_reports")


## Opens a folder in the OS file browser (created first so the browser never errors).
## shell_show_in_file_manager is Godot's cross-platform call (Explorer / Finder / xdg file manager);
## shell_open is the fallback if it fails (e.g. a Linux desktop without a FileManager1 service).
func open_folder(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path)
	if OS.shell_show_in_file_manager(path, true) != OK:
		OS.shell_open(path)
