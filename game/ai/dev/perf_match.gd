extends Node
## Dev perf probe: a full match with bots, per-frame timings.
## `godot --path game res://ai/dev/perf_match.tscn -- mode=race bots=5 skill=hard secs=60 warmup=3 [stub=1] [views=0] [solver=16] [vsync=1]`
## Prints avg fps / min / 1% low, slow frames (>20 ms) and how many coincide with a bot search.

var _o: Dictionary = {"mode": "race", "bots": 5, "skill": "hard", "secs": 60.0, "warmup": 3.0,
		"stub": 0, "views": 1, "solver": 0, "vsync": 0, "difficulty": "medium"}
var _t0: float = 0.0
var _last: int = 0
var _frames: Array[float] = []  # ms
var _slow: Array[Dictionary] = []
var _prev_usec: int = 0
var _prev_dec: int = 0
var _prev_phys: int = 0
var _sum_proc := 0.0
var _sum_phys := 0.0
var _sum_calls := 0.0
var _n_search_frames := 0
var _n_search_usec := 0
var _scene: MatchScene


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv: PackedStringArray = arg.split("=", true, 1)
		if kv.size() == 2:
			_o[kv[0]] = kv[1]
	if int(_o.vsync) == 0:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
	BotInput.dev_stub = int(_o.stub) == 1
	var n: int = int(_o.bots)
	var cfg: Dictionary = SoloSetupCfg.build_training(str(_o.mode), "random", str(_o.difficulty), 1, n, str(_o.skill)) \
			if n > 0 else {"mode_id": _o.mode, "map_id": "random", "difficulty_id": _o.difficulty, "rounds": 1, "player_ids": [0]}
	if not Match.configure(cfg):
		get_tree().quit(1)
		return
	_scene = (load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate()
	add_child(_scene)
	Match.start_match()
	if int(_o.solver) > 0:
		PhysicsServer2D.space_set_param(get_viewport().world_2d.space, PhysicsServer2D.SPACE_PARAM_SOLVER_ITERATIONS, int(_o.solver))
	_t0 = Time.get_ticks_usec() / 1e6
	_last = Time.get_ticks_usec()


func _process(_d: float) -> void:
	var now: int = Time.get_ticks_usec()
	var ms: float = (now - _last) / 1000.0
	_last = now
	var el: float = now / 1e6 - _t0
	if int(_o.views) == 0:
		_set_views(SubViewport.UPDATE_DISABLED)
	var usec: int = 0
	var dec: int = 0
	for b: BotInput in _scene.bots.values():
		usec += b.decide_usec
		dec += b.decisions
	var d_usec: int = usec - _prev_usec
	var d_dec: int = dec - _prev_dec
	_prev_usec = usec
	_prev_dec = dec
	var phys: int = Engine.get_physics_frames()
	var ticks: int = phys - _prev_phys
	_prev_phys = phys
	if el >= float(_o.warmup):
		_frames.append(ms)
		_sum_proc += Performance.get_monitor(Performance.TIME_PROCESS)
		_sum_phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		_sum_calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		if d_dec > 0:
			_n_search_frames += 1
			_n_search_usec += d_usec
		if ms > 20.0:
			_slow.append({"t": el, "ms": ms, "searches": d_dec, "search_ms": d_usec / 1000.0, "ticks": ticks})
	if el >= float(_o.secs):
		_report()
		get_tree().quit()


func _set_views(mode: int) -> void:
	for n: Node in find_children("*", "SubViewport", true, false):
		(n as SubViewport).render_target_update_mode = mode


func _report() -> void:
	var s: Array[float] = _frames.duplicate()
	s.sort()
	var tot: float = 0.0
	for f: float in s:
		tot += f
	var n: int = s.size()
	var worst: Array[float] = s.slice(maxi(n - maxi(n / 100, 1), 0))
	var w: float = 0.0
	for f: float in worst:
		w += f
	var with_search := 0
	var multi_tick := 0
	var slow_search_ms := 0.0
	for e: Dictionary in _slow:
		if int(e.searches) > 0:
			with_search += 1
		if int(e.ticks) > 2:
			multi_tick += 1
		slow_search_ms += float(e.search_ms)
	print("PERF ", JSON.stringify(_o))
	print("PERF frames=%d avg_fps=%.1f min_fps=%.1f low1_fps=%.1f avg_ms=%.2f proc_ms=%.2f phys_ms=%.2f calls=%.0f" % [
			n, 1000.0 * n / tot, 1000.0 / s[n - 1], 1000.0 / (w / worst.size()), tot / n,
			_sum_proc * 1000.0 / n, _sum_phys * 1000.0 / n, _sum_calls / n])
	print("PERF slow(>20ms)=%d with_search=%d multi_tick(>2)=%d search_frames=%d avg_search_ms=%.2f" % [
			_slow.size(), with_search, multi_tick, _n_search_frames, _n_search_usec / 1000.0 / maxf(_n_search_frames, 1)])
	for e: Dictionary in _slow.slice(0, 12):
		print("  t=%.1f %.0fms searches=%d (%.1fms) ticks=%d" % [e.t, e.ms, e.searches, e.search_ms, e.ticks])
