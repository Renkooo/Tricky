class_name ChaosScheduler
extends Node
## Host/offline picks, announces (warning_s ahead) and starts a random enabled chaos event every
## interval_min_s..interval_max_s. Every peer applies the event to ITS OWN towers on the start
## message and reverts it on the end message. Messages go through Net.match_sync (docs/03).

signal warning(event_id: String, in_s: float, params: Dictionary)  ## HUD: "Meteor in 3..."

var towers: Dictionary = {}  ## player_id -> Tower simulated here
var runtimes: Dictionary = {}  ## player_id -> SpellRuntime
var events: Dictionary[String, Dictionary] = {}
var interval_min: float = 10.0
var interval_max: float = 15.0
var warning_s: float = 3.0

var _player_ids: Array[int] = []
var _rng := RandomNumberGenerator.new()
var _scripts: Dictionary[String, ChaosEvent] = {}
var _next_id: String = ""
var _next_params: Dictionary = {}
var _countdown: float = 0.0  ## s until the planned event starts
var _warned: bool = false
var _active: Dictionary[String, Dictionary] = {}  ## id -> {left, ctxs}
var _sync: Object = null


## Configure for one round, after MatchScene has added towers and runtimes.
func setup(p_scene: MatchScene, ctx: MatchContext) -> void:
	if p_scene != null:
		towers = p_scene.towers
		runtimes = p_scene.runtimes
	_player_ids = ctx.player_ids
	_rng.seed = ctx.seed_value ^ 0xC4A05
	events = ChaosCatalog.load_events()
	var data: Dictionary = Registry.load_json(ChaosCatalog.PATH)
	interval_min = float(ctx.mode_values.get("chaos_interval_min_s", data.get("interval_min_s", 10.0)))
	interval_max = float(ctx.mode_values.get("chaos_interval_max_s", data.get("interval_max_s", 15.0)))
	warning_s = float(data.get("warning_s", 3.0))
	_sync = Net.match_sync
	if _sync != null and _sync.has_signal("chaos_started"):
		_sync.chaos_warning.connect(_on_warning)
		_sync.chaos_started.connect(_on_started)
		_sync.chaos_ended.connect(_on_ended)
	_plan_next()


## Disconnect before a new round is built in the same frame.
func teardown() -> void:
	set_process(false)
	if _sync != null and is_instance_valid(_sync) and _sync.has_signal("chaos_started"):
		_sync.chaos_warning.disconnect(_on_warning)
		_sync.chaos_started.disconnect(_on_started)
		_sync.chaos_ended.disconnect(_on_ended)
	for id: String in _active.keys():
		_on_ended(id)


func _process(delta: float) -> void:
	if Match.phase == Match.Phase.PLAYING:
		tick(delta)


## Advance time by `delta` seconds (also called directly by tests).
func tick(delta: float) -> void:
	for id: String in _active.keys():
		_active[id].left -= delta
		if _active[id].left <= 0.0 and Match.is_authority():
			_send("send_chaos_end", [id], "chaos_ended", [id])
	if not Match.is_authority() or _next_id == "":
		return
	_countdown -= delta
	if not _warned and _countdown <= warning_s:
		_warned = true
		_send("send_chaos_warning", [_next_id, maxf(_countdown, 0.0), _next_params],
				"chaos_warning", [_next_id, maxf(_countdown, 0.0), _next_params])
	if _countdown <= 0.0:
		_send("send_chaos_start", [_next_id, _next_params], "chaos_started", [_next_id, _next_params])
		_plan_next()


## {next_event: String ("" = none announced), countdown: float, active: Array[String]}.
func get_hud_state() -> Dictionary:
	return {"next_event": _next_id if _warned else "", "countdown": maxf(_countdown, 0.0),
			"active": _active.keys()}


func _plan_next() -> void:
	_next_id = _pick()
	_next_params = {}
	if _next_id != "":
		_next_params = _script(_next_id).make_params(_rng, _player_ids)
	_countdown = _rng.randf_range(interval_min, maxf(interval_min, interval_max))
	_warned = false


## Weighted random enabled event the lobby can use, "" if none.
func _pick() -> String:
	var ids: Array[String] = []
	var total: float = 0.0
	for id: String in events:
		var e: Dictionary = events[id]
		if e.enabled and float(e.weight) > 0.0 and _script(id).can_run(_player_ids):
			ids.append(id)
			total += float(e.weight)
	ids.sort()
	var roll: float = _rng.randf() * total
	for id in ids:
		roll -= float(events[id].weight)
		if roll <= 0.0:
			return id
	return ids.back() if not ids.is_empty() else ""


func _script(id: String) -> ChaosEvent:
	if not _scripts.has(id):
		_scripts[id] = (load(events[id].script) as GDScript).new()
		_scripts[id].id = id
	return _scripts[id]


## Host message through MatchSync; local fallback while that method does not exist yet.
func _send(method: String, args: Array, local_signal: String, local_args: Array) -> void:
	if _sync != null and _sync.has_method(method):
		_sync.callv(method, args)
	else:
		callv("_on_" + local_signal.trim_prefix("chaos_"), local_args)  # e.g. _on_started


func _on_warning(event_id: String, in_s: float, params: Dictionary) -> void:
	warning.emit(event_id, in_s, params)


func _on_started(event_id: String, params: Dictionary) -> void:
	if not events.has(event_id):
		return
	if _active.has(event_id):
		_on_ended(event_id)
	var e: Dictionary = events[event_id]
	var ctxs: Array[ChaosContext] = []
	var ids: Array = towers.keys()
	ids.sort()
	for pid: int in ids:
		var c := ChaosContext.new()
		c.tower = towers[pid]
		c.runtime = runtimes.get(pid)
		c.player_id = pid
		c.params = params
		c.config = e.params
		c.strength = float(e.strength_by_difficulty.get(Match.difficulty_id, 1.0))
		c.duration = float(e.duration_s)
		c.primary = ctxs.is_empty()
		ctxs.append(c)
		_script(event_id).apply(c)
	if float(e.duration_s) > 0.0:
		_active[event_id] = {"left": float(e.duration_s), "ctxs": ctxs}


func _on_ended(event_id: String) -> void:
	if not _active.has(event_id):
		return
	for c: ChaosContext in _active[event_id].ctxs:
		if is_instance_valid(c.tower):
			_script(event_id).revert(c)
	_active.erase(event_id)
