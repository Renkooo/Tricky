extends Node
## Crash / diagnostics log (issue #27). Godot's own file log (project.godot [debug] file_logging)
## holds every print, error and the native crash backtrace; this autoload adds:
## - a session header (version, OS, GPU, ...) printed into that log at startup,
## - breadcrumbs (screens, match phases, online events) printed as "[Tricky] ..." lines,
## - an ErrorRing logger (last errors / warnings),
## - a "session running" marker per process (user://sessions/<pid>.txt: header + breadcrumbs +
##   recent errors) that a clean quit deletes. A marker whose process is gone at the next start
##   -> crash report saved in user://crash_reports/ and `pending_report` set for the main-menu notice.
## Inactive under --headless (tests, dev smokes): no marker, no header, no breadcrumbs
## (user arg `crashlog=1` forces it on for a headless check).

const SESSIONS_DIR := "user://sessions"
const KEEP_REPORTS := 5
const MAX_BREADCRUMBS := 30
const FLUSH_INTERVAL_S := 1.0

## Global path of the crash report saved at this start ("" = previous session quit cleanly).
## The main menu shows its notice once and then clears this.
var pending_report: String = ""
var active: bool = false
var header: String = ""
var _crumbs: PackedStringArray = []
var _ring: ErrorRing
var _flush_left: float = 0.0
var _ended: bool = false


func _ready() -> void:
	active = DisplayServer.get_name() != "headless" or "crashlog=1" in OS.get_cmdline_user_args()
	set_process(active)
	if not active:
		return
	var logs: String = Paths.logs_dir()
	var log_file: String = str(ProjectSettings.get_setting("debug/file_logging/log_path", "user://logs/godot.log"))
	var stale: Array[String] = CrashReportStore.stale_markers(ProjectSettings.globalize_path(SESSIONS_DIR),
		OS.get_process_id(), OS.is_process_running)
	for i in stale.size():
		var stamp: String = CrashReportStore.stamp_now() + ("" if i == 0 else "_%d" % i)
		var report: String = CrashReportStore.collect_stale(stale[i], logs, log_file.get_file(),
			Paths.crash_reports_dir(), KEEP_REPORTS, stamp)
		if report != "":
			pending_report = report
			print("[Tricky] previous session did not quit normally; crash report: %s" % report)
	_ring = ErrorRing.new()
	OS.add_logger(_ring)
	_start.call_deferred()  # later autoloads (Net, Match) are ready by then; note() may start it sooner


func _start() -> void:
	if header != "":
		return  # already started (by an early note())
	header = CrashReportStore.session_header(collect_info())
	print(header)
	Match.phase_changed.connect(_on_phase)
	Net.connected.connect(func() -> void: note("Online: connected (%s)" % _net_role()))
	Net.connection_failed.connect(func(r: String) -> void: note("Online: connection failed: %s" % r))
	Net.peer_joined.connect(func(id: int) -> void: note("Online: peer %d joined" % id))
	Net.peer_left.connect(func(id: int) -> void: note("Online: peer %d left" % id))
	Net.server_lost.connect(func(r: String) -> void: note("Online: host lost: %s" % r))
	_write_marker()


## Logs one breadcrumb line (also kept in the marker so a crash report shows recent activity).
func note(text: String) -> void:
	if not active:
		return
	_start()  # header first, even when Main's first screen comes before the deferred start
	var line: String = "%s %s" % [Time.get_time_string_from_system(), text]
	print("[Tricky] ", line)
	_crumbs.append(line)
	if _crumbs.size() > MAX_BREADCRUMBS:
		_crumbs = _crumbs.slice(_crumbs.size() - MAX_BREADCRUMBS)
	_write_marker()


## Facts about this machine and build for the session header.
func collect_info() -> Dictionary:
	var size: Vector2i = DisplayServer.screen_get_size()
	var steam: String = Net.get_steam_unavailable_reason()
	return {
		"game_version": str(ProjectSettings.get_setting("application/config/version", "?")),
		"godot_version": "%s%s" % [Engine.get_version_info().get("string", "?"), " (debug)" if OS.is_debug_build() else " (release)"],
		"os": "%s %s" % [OS.get_name(), OS.get_version_alias()],
		"cpu": "%s, %d threads" % [OS.get_processor_name(), OS.get_processor_count()],
		"gpu": "%s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()],
		"renderer": "%s / %s %s" % [RenderingServer.get_current_rendering_method(),
			RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_api_version()],
		"screen": "%dx%d (scale %.2f)" % [size.x, size.y, DisplayServer.screen_get_scale()],
		"window_mode": _window_mode_name(DisplayServer.window_get_mode()),
		"locale": OS.get_locale(),
		"steam": "available" if steam == "" else "unavailable (%s)" % steam,
		"started": Time.get_datetime_string_from_system(false, true),
	}


## Opens the folder with Godot's logs (Settings > Profile).
func open_logs_folder() -> void:
	Paths.open_folder(Paths.logs_dir())


## Opens the crash report folder (main-menu notice).
func open_reports_folder() -> void:
	Paths.open_folder(Paths.crash_reports_dir())


## Clean quit: the marker goes away, so the next start finds no crash.
func end_session() -> void:
	if not active or _ended:
		return
	_ended = true
	print("[Tricky] session ended normally")
	CrashReportStore.clear_marker(_marker_path())


func _process(delta: float) -> void:
	_flush_left -= delta
	if _flush_left <= 0.0 and _ring != null and _ring.take_dirty():
		_flush_left = FLUSH_INTERVAL_S
		_write_marker()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		end_session()


func _exit_tree() -> void:
	end_session()
	if _ring != null:
		OS.remove_logger(_ring)


func _write_marker() -> void:
	if not active or _ended:
		return
	var parts: PackedStringArray = [header, "", "Breadcrumbs:"]
	parts.append_array(_crumbs)
	parts.append_array(["", "Recent errors / warnings:"])
	if _ring != null:
		parts.append_array(_ring.lines())
	CrashReportStore.write_marker(_marker_path(), "\n".join(parts))


func _on_phase(phase: int) -> void:
	var text: String = "Match: %s" % Match.Phase.keys()[phase]
	if phase != Match.Phase.LOBBY:
		text += " round %d/%d mode=%s map=%s difficulty=%s players=%d %s" % [Match.round_index, Match.rounds,
			Match.mode_id, Match.map_id, Match.difficulty_id, Match.player_ids.size(), _net_role()]
	note(text)


func _net_role() -> String:
	if not Net.is_online():
		return "offline"
	return "%s%s" % ["host" if Net.is_host() else "client", " steam" if Net.is_steam() else ""]


static func _window_mode_name(mode: int) -> String:
	match mode:
		DisplayServer.WINDOW_MODE_FULLSCREEN:
			return "fullscreen"
		DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
			return "exclusive fullscreen"
		DisplayServer.WINDOW_MODE_MAXIMIZED:
			return "maximized"
		DisplayServer.WINDOW_MODE_MINIMIZED:
			return "minimized"
	return "windowed"


func _marker_path() -> String:
	return ProjectSettings.globalize_path(SESSIONS_DIR).path_join("%d.txt" % OS.get_process_id())
