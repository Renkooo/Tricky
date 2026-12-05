extends GutTest
## Crash log (issue #27): marker lifecycle, stale marker -> crash report, rotation, header text.

var _root: String
var _marker: String
var _logs: String
var _reports: String


func before_each() -> void:
	_root = ProjectSettings.globalize_path("user://test_crash_log_%d" % Time.get_ticks_usec())
	_marker = _root.path_join("session_running.txt")
	_logs = _root.path_join("logs")
	_reports = _root.path_join("crash_reports")
	DirAccess.make_dir_recursive_absolute(_logs)


func after_each() -> void:
	_remove_tree(_root)


func _remove_tree(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for d: String in DirAccess.get_directories_at(dir):
		_remove_tree(dir.path_join(d))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_marker_created_and_removed() -> void:
	assert_true(CrashReportStore.write_marker(_marker, "header"))
	assert_true(FileAccess.file_exists(_marker))
	CrashReportStore.clear_marker(_marker)
	assert_false(FileAccess.file_exists(_marker))
	CrashReportStore.clear_marker(_marker)  # missing marker: no error


func test_stale_markers_skip_running_and_own_process() -> void:
	var sessions: String = _root.path_join("sessions")
	DirAccess.make_dir_recursive_absolute(sessions)
	for pid: int in [100, 200, 300]:
		CrashReportStore.write_marker(sessions.path_join("%d.txt" % pid), "x")
	var running := func(pid: int) -> bool: return pid == 200
	var stale: Array[String] = CrashReportStore.stale_markers(sessions, 300, running)
	assert_eq(stale.size(), 1, "200 still runs (second local instance), 300 is us")
	assert_eq(stale[0].get_file(), "100.txt")
	assert_eq(CrashReportStore.stale_markers(_root.path_join("none"), 1, running).size(), 0)


func test_no_marker_means_no_report() -> void:
	var path: String = CrashReportStore.collect_stale(_marker, _logs, "godot.log", _reports, 5, "2026-12-05T10.00.00")
	assert_eq(path, "")
	assert_false(DirAccess.dir_exists_absolute(_reports))


func test_stale_marker_copies_previous_log() -> void:
	CrashReportStore.write_marker(_marker, "Game version: 1.3.0\n10:00:00 Match: PLAYING")
	_write(_logs.path_join("godot2026-12-05T09.59.00.log"), "previous session output\nCRASH backtrace")
	_write(_logs.path_join("godot.log"), "current session")
	var path: String = CrashReportStore.collect_stale(_marker, _logs, "godot.log", _reports, 5, "2026-12-05T10.00.00")
	assert_eq(path.get_file(), "crash_2026-12-05T10.00.00.log")
	var text: String = FileAccess.get_file_as_string(path)
	assert_string_contains(text, "Match: PLAYING")
	assert_string_contains(text, "CRASH backtrace")
	assert_false(text.contains("current session"), "the running session's log is not the crashed one")
	assert_false(FileAccess.file_exists(_marker), "marker consumed")


func test_stale_marker_without_logs_still_reports() -> void:
	CrashReportStore.write_marker(_marker, "Game version: 1.3.0")
	var path: String = CrashReportStore.collect_stale(_marker, _root.path_join("missing"), "godot.log", _reports, 5, "s")
	assert_ne(path, "")
	assert_string_contains(FileAccess.get_file_as_string(path), "No Godot log")


func test_rotation_keeps_five() -> void:
	DirAccess.make_dir_recursive_absolute(_reports)
	for i in 7:
		_write(_reports.path_join("crash_2026-12-0%dT10.00.00.log" % (i + 1)), "x")
	_write(_reports.path_join("notes.txt"), "kept")
	CrashReportStore.rotate(_reports, 5)
	var left: PackedStringArray = DirAccess.get_files_at(_reports)
	assert_eq(left.size(), 6)
	assert_false(left.has("crash_2026-12-01T10.00.00.log"), "oldest removed")
	assert_true(left.has("crash_2026-12-07T10.00.00.log"))
	assert_true(left.has("notes.txt"))


func test_header_has_version_and_os() -> void:
	var h: String = CrashReportStore.session_header({"game_version": "1.3.0", "godot_version": "4.7.2", "os": "Windows 11"})
	assert_string_contains(h, "Game version: 1.3.0")
	assert_string_contains(h, "Godot: 4.7.2")
	assert_string_contains(h, "OS: Windows 11")
	assert_string_contains(h, "GPU: ?", "missing keys do not break the header")


func test_collect_info_has_real_values() -> void:
	var info: Dictionary = CrashLog.collect_info()
	assert_eq(info["game_version"], str(ProjectSettings.get_setting("application/config/version")))
	assert_string_contains(str(info["os"]), OS.get_name())


func test_error_ring_keeps_last_entries() -> void:
	var ring := ErrorRing.new()
	for i in ErrorRing.MAX_ENTRIES + 5:
		ring.add("e%d" % i)
	var lines: PackedStringArray = ring.lines()
	assert_eq(lines.size(), ErrorRing.MAX_ENTRIES)
	assert_eq(lines[-1], "e%d" % (ErrorRing.MAX_ENTRIES + 4))
	assert_true(ring.take_dirty())
	assert_false(ring.take_dirty())


func test_crash_notice_only_when_pending() -> void:
	CrashLog.pending_report = ""
	assert_null(CrashNotice.show_if_pending(self))
	CrashLog.pending_report = "x.log"
	var d: CrashNotice = CrashNotice.show_if_pending(self)
	assert_not_null(d)
	assert_eq(CrashLog.pending_report, "", "shown once")
	d.free()


func test_error_ring_captures_engine_warnings() -> void:
	var ring := ErrorRing.new()
	OS.add_logger(ring)
	push_warning("crash-log ring test warning")
	OS.remove_logger(ring)
	var joined: String = "\n".join(ring.lines())
	assert_string_contains(joined, "WARNING: crash-log ring test warning")
