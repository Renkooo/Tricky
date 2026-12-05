class_name CrashReportStore
extends RefCounted
## Pure file logic of the crash log (issue #27): session marker, crash report copy + rotation,
## session header text. Paths are parameters so tests can use a temp folder.
## Marker file = plain text, rewritten while the game runs (header, breadcrumbs, recent errors);
## deleted on a normal quit. Found at the next start -> the last session crashed or was killed.

const REPORT_PREFIX := "crash_"
const REPORT_EXT := ".log"


## "2026-12-05T12.30.00" (file-name safe on every OS).
static func stamp_now() -> String:
	return Time.get_datetime_string_from_system(false, false).replace(":", ".")


## Plain-text session header; `info` keys are optional (missing -> "?").
static func session_header(info: Dictionary) -> String:
	var keys: Array[Array] = [
		["Game version", "game_version"], ["Godot", "godot_version"], ["OS", "os"],
		["CPU", "cpu"], ["GPU", "gpu"], ["Renderer", "renderer"], ["Screen", "screen"],
		["Window mode", "window_mode"], ["Locale", "locale"], ["Steam", "steam"],
		["Started", "started"],
	]
	var lines: PackedStringArray = ["=== Tricky session ==="]
	for k: Array in keys:
		lines.append("%s: %s" % [k[0], str(info.get(k[1], "?"))])
	return "\n".join(lines)


## Called at startup, BEFORE the new marker is written. If `marker` exists the previous session
## did not quit cleanly: writes `<reports_dir>/crash_<stamp>.log` (marker text + previous Godot
## log), keeps the newest `keep` reports and returns the report path; otherwise "".
static func collect_stale(marker: String, logs_dir: String, current_log: String, reports_dir: String, keep: int, stamp: String) -> String:
	if not FileAccess.file_exists(marker):
		return ""
	var parts: PackedStringArray = ["=== Tricky crash report (saved %s) ===" % stamp,
		"The previous session did not quit normally (crash, freeze or killed).", "",
		"--- Last known state ---", FileAccess.get_file_as_string(marker)]
	var prev: String = previous_log(logs_dir, current_log)
	if prev != "":
		parts.append_array(["", "--- Godot log of that session: %s ---" % prev.get_file(), FileAccess.get_file_as_string(prev)])
	else:
		parts.append_array(["", "--- No Godot log of that session was found ---"])
	DirAccess.make_dir_recursive_absolute(reports_dir)
	var path: String = reports_dir.path_join(REPORT_PREFIX + stamp + REPORT_EXT)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string("\n".join(parts))
	f.close()
	rotate(reports_dir, keep)
	DirAccess.remove_absolute(marker)
	return path


## Markers (`<sessions_dir>/<pid>.txt`, one per running game) whose process is gone: those
## sessions ended without a clean quit. `is_running(pid) -> bool` (OS.is_process_running in the game).
## Several local instances (LAN test on one PC) therefore never flag each other.
static func stale_markers(sessions_dir: String, own_pid: int, is_running: Callable) -> Array[String]:
	var out: Array[String] = []
	if not DirAccess.dir_exists_absolute(sessions_dir):
		return out
	for f: String in DirAccess.get_files_at(sessions_dir):
		if not f.ends_with(".txt"):
			continue
		var pid: int = f.get_basename().to_int()
		if pid != own_pid and (pid <= 0 or not bool(is_running.call(pid))):
			out.append(sessions_dir.path_join(f))
	out.sort()
	return out


## Newest `*.log` in `logs_dir` other than the log the current session writes to. Godot renames
## the old godot.log to godot<timestamp>.log at startup, so that is the previous session.
static func previous_log(logs_dir: String, current_log: String) -> String:
	var best: String = ""
	var best_t: int = -1
	if not DirAccess.dir_exists_absolute(logs_dir):
		return ""
	for f: String in DirAccess.get_files_at(logs_dir):
		if not f.ends_with(".log") or f == current_log.get_file():
			continue
		var p: String = logs_dir.path_join(f)
		var t: int = FileAccess.get_modified_time(p)
		if t > best_t or (t == best_t and f > best.get_file()):
			best = p
			best_t = t
	return best


## Deletes the oldest crash reports so at most `keep` stay (names sort by time).
static func rotate(reports_dir: String, keep: int) -> void:
	var names: Array[String] = []
	for f: String in DirAccess.get_files_at(reports_dir):
		if f.begins_with(REPORT_PREFIX) and f.ends_with(REPORT_EXT):
			names.append(f)
	names.sort()
	while names.size() > keep:
		DirAccess.remove_absolute(reports_dir.path_join(names.pop_front()))


## (Re)writes the "session running" marker. False if it cannot be written.
static func write_marker(marker: String, text: String) -> bool:
	DirAccess.make_dir_recursive_absolute(marker.get_base_dir())
	var f := FileAccess.open(marker, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	return true


static func clear_marker(marker: String) -> void:
	if FileAccess.file_exists(marker):
		DirAccess.remove_absolute(marker)
