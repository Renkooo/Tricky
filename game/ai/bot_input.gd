class_name BotInput
extends Node
## Plays one host-owned tower through the same commands as a human (never teleports a piece).
## Per piece: think delay -> PlacementSearch picks a target -> rotate / half-cell moves while the
## piece is still high above the tower -> hard or soft drop once aligned. The position is
## re-read every step, so wind drift and rotation kicks are corrected on the fly. If the piece
## gets too close to the tower before it is aligned, it stops moving sideways (a side bump
## lands a piece at once) and re-plans for where it is.

signal command(cmd: int, arg: int)

## Dev/tuning only (bot_eval.gd): {"w.<weight>": v, "p.<profile key>": v} overrides of bot_profiles.json.
static var overrides: Dictionary = {}
static var dev_stub: bool = false  ## perf measurement only: skip the search, aim at the platform origin

static var _search_frame: int = -1  ## frame of the last searches: `search_per_frame` per frame across all bots
static var _searches_this_frame: int = 0


var tower: Tower
var slot: int = 0  ## co-op: the tower slot (own falling piece) this bot drives
var mode: GameMode
var skill: String = "medium"
var enabled: bool = false
var spell_system: SpellSystem
## Chosen placement of the current piece ({rot, half_x, x, ...}), empty while thinking.
var plan: Dictionary = {}
## Instrumentation for ai/dev/bot_eval.gd.
var decide_usec: int = 0
var decisions: int = 0

var _profile: Dictionary
var _mods: Dictionary
var _map: Dictionary  ## live map: crumbled platform cells removed
var _weights: Dictionary
var _rng := RandomNumberGenerator.new()
var _piece_id: int = -1
var _surface: Array[float] = []
var _locked: bool = false  ## re-planned in place: no more sideways moves for this piece
var _delay: float = 0.0
var _action: float = 0.0
var _cast_delay: float = 2.0
var _common: Dictionary  ## config common.* (bot_profiles.json)
var _piece_count: int = 0  ## pieces seen this round (hard_drop_every)
var _pending: Dictionary = {}  ## lookahead re-scoring in progress: {options, next_kind, hints, from}


func setup(p_tower: Tower, p_mode: GameMode, p_skill: String, seed_value: int) -> void:
	tower = p_tower
	mode = p_mode
	skill = p_skill if p_skill in ["easy", "medium", "hard"] else "medium"
	var data: Dictionary = BotProfiles.load_data()
	_profile = data[skill].duplicate()
	_common = data.get("common", {})
	_cast_delay = float(_common.get("cast_interval_s", 2.0))
	_weights = data.get("weights", {}).duplicate(true)
	for objective: String in _profile.get("weights", {}):
		_weights[objective].merge(_profile.weights[objective], true)
	for key: String in overrides:
		if key.begins_with("p."):
			_profile[key.substr(2)] = overrides[key]
		else:
			for objective: String in _weights:
				_weights[objective][key.substr(2)] = overrides[key]
	_mods = {} if bool(_profile.get("no_modifiers", false)) else data.get("modifiers", {})  # no_modifiers: dev A/B
	if tower != null and tower.has_signal("platform_crumbled"):
		tower.platform_crumbled.connect(func(x: int, y: int) -> void: _map = BotHeightmap.without_cell(_map if not _map.is_empty() else mode.ctx.map, x, y))
	_rng.seed = seed_value


func _process(delta: float) -> void:
	if not enabled or tower == null or Match.phase != Match.Phase.PLAYING:
		return
	if _map.is_empty():
		_map = mode.ctx.map
	_cast_delay -= delta
	if _cast_delay <= 0.0:
		BotCaster.cast(self, _rng, _profile)
		_cast_delay = float(_common.cast_interval_s) + _rng.randf() * float(_common.cast_jitter_s)
	var piece: ControlledPiece = tower.current_piece(slot)
	if piece == null or tower.hold_paused:  # finish-line hold: no moves
		return
	if piece.id != _piece_id:
		_piece_id = piece.id
		_piece_count += 1
		plan = {}
		_pending = {}
		_locked = false
		command.emit(PlayerInput.Cmd.SOFT_DROP_OFF, 0)
		_delay = float(_profile.think_s)
		_action = 0.0
	_delay -= delta
	if _delay > 0.0:
		return
	if not _pending.is_empty() and _budget_ok():
		_advance_lookahead(piece)
	if plan.is_empty() and not _pending.is_empty():
		return
	if plan.is_empty() and (not _budget_ok() or not _plan(piece)):
		return
	if tower.slot_count() > 1 and plan.has("half_x"):  # co-op: tell the teammate which columns are taken
		tower.set_meta(BotHints.target_key(slot), [int(plan.half_x), int(plan.half_x) + 2 * PieceDefs.box_size(piece.kind, piece.variant), piece.id])
	_action -= delta
	if _action <= 0.0:
		_action = float(_profile.action_s)
		if not _locked and _pending.is_empty() and _surface_changed() and _budget_ok():
			_plan(piece)  # the tower moved (settling / toppling pieces): aim again
		_step(piece)


## One search per rendered frame over all bots (a search is a few ms; think_s delays hide the wait).
func _budget_ok() -> bool:
	var frame: int = Engine.get_process_frames()
	if _search_frame != frame:
		_search_frame = frame
		_searches_this_frame = 0
	if _searches_this_frame >= int(_common.search_per_frame):
		return false
	_searches_this_frame += 1
	return true


## Searches a target for the piece. False = nothing reachable (piece just falls).
func _plan(piece: ControlledPiece) -> bool:
	if dev_stub:
		plan = {"rot": piece.rot_index, "half_x": 0, "x": 0.0, "stable": true}
		return true
	var t0: int = Time.get_ticks_usec()
	_surface = BotHeightmap.build(_map, tower.get_settled_pieces())
	var hints: Dictionary = _hints()
	var next_kind: int = -1
	if bool(_profile.lookahead) and tower.rules.preview_count > 0:
		next_kind = tower.next_pieces(1, slot)[0]
	if bool(hints.get("clear", false)):
		plan = _away_plan(piece)
		return true
	var reach: int = Tuning.controls_max_side_cells * 2
	var c0: int = roundi(piece.spawn_x / Grid.HALF_CELL)
	hints["x_range"] = Vector2i(c0 - reach, c0 + reach)
	hints["ahead_top"] = int(_common.lookahead_top)
	hints = PlacementSearch.prepare(hints)
	var options: Array[Dictionary] = PlacementSearch.base_search(piece.kind, piece.variant, _surface, hints)
	decide_usec += Time.get_ticks_usec() - t0
	decisions += 1
	if options.is_empty():
		return false
	if next_kind >= 0:  # the lookahead is spread over the next frames
		_pending = {"options": options, "next_kind": next_kind, "hints": hints, "from": 0}
		return false
	return _choose(piece, options)


func _advance_lookahead(piece: ControlledPiece) -> void:
	var t0: int = Time.get_ticks_usec()
	var options: Array[Dictionary] = _pending.options
	var from: int = int(_pending.from)
	PlacementSearch.rescore_ahead(options, from, int(_common.lookahead_slice), int(_pending.next_kind), _pending.hints)
	_pending.from = from + int(_common.lookahead_slice)
	decide_usec += Time.get_ticks_usec() - t0
	if int(_pending.from) >= mini(PlacementSearch.lookahead_count(_pending.hints), options.size()):
		_pending = {}
		PlacementSearch.sort_results(options)
		_choose(piece, options)


func _choose(piece: ControlledPiece, options: Array[Dictionary]) -> bool:
	var dump: float = float(_profile.get("wheel_dump_score", -INF))  # Hard: a wheel that would ruin the tower rolls off
	if piece.kind == PieceDefs.Kind.WHEEL and float(options[0].score) < dump:
		plan = _away_plan(piece)
		return true
	var choice: int = 0
	if _rng.randf() < float(_profile.random_chance):
		var pool: Array[Dictionary] = options.slice(0, int(_profile.random_top)).filter(
				func(o: Dictionary) -> bool: return o.stable)
		if not pool.is_empty():
			plan = pool[_rng.randi_range(0, pool.size() - 1)]
			return true
	plan = options[choice]
	return true


## Target far left of the platform: the piece falls past the tower without touching it.
func _away_plan(piece: ControlledPiece) -> Dictionary:
	var span: Vector2 = BotHeightmap.platform_span(_map)
	var half_x: int = int(span.x) - 2 * PieceDefs.box_size(piece.kind, piece.variant) - int(_common.away_margin_cols)
	return {"rot": piece.rot_index, "half_x": half_x, "x": float(half_x * Grid.HALF_CELL), "stable": false}


func _surface_changed() -> bool:
	var now: Array[float] = BotHeightmap.build(_map, tower.get_settled_pieces())
	var lo: int = 0
	var hi: int = now.size()
	if tower.slot_count() > 1 and plan.has("half_x"):  # co-op: only changes under our own target matter
		lo = maxi(int(plan.half_x) - int(_common.coop_watch_cols), 0)
		hi = mini(int(plan.half_x) + 8 + int(_common.coop_watch_cols), now.size())
	for i in range(lo, hi):
		if absf(now[i] - _surface[i]) > float(_common.surface_eps) and (now[i] > -INF or _surface[i] > -INF):
			return true
	return false


func _hints() -> Dictionary:
	var hints: Dictionary = mode.get_ai_hints(tower.player_id)
	hints["weights"] = _weights.get(str(hints.get("objective", "survive")), {})
	hints["mass"] = BotHeightmap.mass(tower.get_settled_pieces())
	hints["span"] = BotHeightmap.platform_span(_map)
	BotHints.extend(hints, tower, mode, slot, _map, _mods)
	return hints


## One command towards the plan.
func _step(piece: ControlledPiece) -> void:
	var dx: float = float(plan.x) - piece.position.x
	var turn: int = posmod(int(plan.rot) - piece.rot_index, PieceDefs.ROTATIONS)
	if not _locked and (turn != 0 or absf(dx) > Grid.HALF_CELL * 0.5) and _too_low(piece, dx):
		_lock_in_place(piece)
		return
	if turn != 0:
		command.emit(PlayerInput.Cmd.ROTATE_CCW if turn == 3 else PlayerInput.Cmd.ROTATE_CW, 0)
	elif absf(dx) > Grid.HALF_CELL * 0.5:
		var full: bool = absf(dx) > Grid.CELL * 0.9
		var left: int = PlayerInput.Cmd.MOVE_L_FULL if full else PlayerInput.Cmd.MOVE_L_HALF
		var right: int = PlayerInput.Cmd.MOVE_R_FULL if full else PlayerInput.Cmd.MOVE_R_HALF
		command.emit(right if dx > 0.0 else left, 0)
	elif BotHints.should_pace(tower, mode, _mods):
		pass
	else:
		match BotProfiles.drop_action(_profile, _piece_count, bool(plan.stable)):
			2:
				command.emit(PlayerInput.Cmd.HARD_DROP, 0)
			1:
				command.emit(PlayerInput.Cmd.SOFT_DROP_ON, 0)


## True when moving sideways / turning now could bump into the tower: the piece bottom is less
## than `safe_margin_cells` above the highest surface it could touch while travelling.
func _too_low(piece: ControlledPiece, dx: float) -> bool:
	var box: int = PieceDefs.box_size(piece.kind, piece.variant)
	var left: int = floori(minf(piece.position.x, piece.position.x + dx) / Grid.HALF_CELL)
	var right: int = ceili((maxf(piece.position.x, piece.position.x + dx) + box * Grid.CELL) / Grid.HALF_CELL)
	var high: float = -INF
	for col in range(maxi(left, 0), mini(right, _surface.size())):
		high = maxf(high, _surface[col])
	var bottom: float = -piece.position.y / Grid.CELL - 1.0 - float(box)
	return bottom - high < float(_profile.safe_margin_cells)


## Too late to reach the target: aim at the best spot reachable with the current rotation/x.
func _lock_in_place(piece: ControlledPiece) -> void:
	_locked = true
	var cells: Array[Vector2i] = PieceDefs.cells(piece.kind, piece.rot_index, piece.variant)
	var half_x: int = roundi(piece.position.x / Grid.HALF_CELL)
	var here: Dictionary = {}
	if half_x >= 0 and half_x + 2 * PieceDefs.box_size(piece.kind, piece.variant) <= _surface.size():
		here = PlacementSearch.evaluate(cells, piece.rot_index, half_x, _surface, _hints())
	plan = here if not here.is_empty() else {"rot": piece.rot_index, "x": piece.position.x, "stable": false}
