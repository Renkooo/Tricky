class_name Tower
extends Node2D
## One player's platform, falling piece and settled pieces. Local space: origin = bottom-left
## corner of map cell (0,0), y up is negative (see Grid.map_cell_to_px).
## It only talks to the outside through signals and its public methods.

signal piece_settled(piece_id: int)
signal piece_dropped(piece_id: int)
signal piece_removed(piece_id: int)  ## remove_piece() finished (not a drop)
signal height_changed(height_cells: float)

const _CONTROLLED := preload("res://core/piece/controlled_piece.tscn")
const _SETTLED := preload("res://core/piece/settled_piece.tscn")

const HEIGHT_EPSILON := 0.01
const PLAY_MARGIN_CELLS := 2  ## play rect margin left/right/above (tilt area)
const DEFAULT_GRID := Vector2i(10, 40)

var player_id: int = 0
var rules: RuleSet
## Material of pieces that land from now on (already settled pieces keep theirs).
var material_id: String = "wood"
var spell_state := TowerSpellState.new()
## False = no new piece spawns after the current one resolves (a mode ended this player's round).
var spawning_enabled: bool = true
var shift_cells: int = 0  ## cells the whole tower was moved up by shift_up()

## Modifiers (null when strength is 0 for these rules + map). Connect to their signals for warnings.
var wind: WindModifier
var tilt: GravityTiltModifier
var wind_visual: WindVisual

var _map: Dictionary
var _grid: Vector2i = DEFAULT_GRID
var _queue: PieceQueue
var _current_material: String = "wood"
var _current: ControlledPiece
var _settled: Array[SettledPiece] = []
var _next_id: int = 0
var _landed_total: int = 0  ## pieces landed so far (drives fall_speed_ramp)
var _forces: Array[Dictionary] = []  ## active continuous forces {force, left, per_mass}
var _soft_drop: bool = false
var _height: float = 0.0
var _height_timer: float = 0.0
var _drop_line_y: float = 0.0
var _base_y: float = 0.0
var _spawn_top_y: float = 0.0


## Build the platform and spawn the first piece. Call after add_child. `piece_seed` < 0 = random.
## ponytail: `map` is the raw Registry dictionary; a typed MapData comes with the editor (M7).
func setup(p_player_id: int, map: Dictionary, p_rules: RuleSet, piece_seed: int = -1) -> void:
	player_id = p_player_id
	rules = p_rules
	_map = map
	var g: Dictionary = map.get("grid", {})
	_grid = Vector2i(int(g.get("w", DEFAULT_GRID.x)), int(g.get("h", DEFAULT_GRID.y)))
	_queue = PieceQueue.new(piece_seed if piece_seed >= 0 else randi())
	add_child(PlatformBuilder.build(map))
	var lowest: int = 0
	for cell: Dictionary in map.get("platform", []):
		lowest = mini(lowest, int(cell["y"]))
	_base_y = -lowest * Grid.CELL
	_drop_line_y = _base_y + Tuning.tower_drop_line_cells * Grid.CELL
	_setup_modifiers(piece_seed if piece_seed >= 0 else randi())
	_spawn_next()


## Put a specific kind at the front of the queue (debug / spells).
func inject_next(kind: int) -> void:
	_queue.inject_front(kind)


## Forward a command (from PlayerInput, a bot or the network) to the falling piece.
func handle_command(cmd: int, _arg: int = 0) -> void:
	_handle_command(spell_state.map_command(cmd))


## Physics modifiers use commands without passing through Mirror's player-control mapping.
func handle_external_command(cmd: int) -> void:
	_handle_command(cmd)


func _handle_command(cmd: int) -> void:
	if cmd == PlayerInput.Cmd.SOFT_DROP_ON:
		_soft_drop = true
	elif cmd == PlayerInput.Cmd.SOFT_DROP_OFF:
		_soft_drop = false
	if _current != null:
		_current.apply_command(cmd)


## Highest settled-piece edge in cells above the platform's row 0 (0 = empty tower).
func get_top_height_cells() -> float:
	return _height


## Local y (px, up = negative) of the top of the most recently spawned piece.
func get_spawn_top_y() -> float:
	return _spawn_top_y


## Local y (px) of the bottom of the platform's lowest cell (camera range base).
func get_base_y() -> float:
	return _base_y


## Width of the map grid in local pixels.
func grid_width_px() -> float:
	return _grid.x * Grid.CELL


## The tower's platform body, for temporary shaking effects.
func platform_body() -> StaticBody2D:
	return get_node("Platform") as StaticBody2D


## Number of settled pieces (debug panel, tests).
func settled_count() -> int:
	return _settled.size()


## Live settled pieces (not the falling one, none queued for deletion).
func get_settled_pieces() -> Array[SettledPiece]:
	return _settled.duplicate()


## The falling piece, or null between pieces.
func current_piece() -> ControlledPiece:
	return _current


## Most recently landed piece still in the tower.
func last_settled_piece() -> SettledPiece:
	return _settled[-1] if not _settled.is_empty() else null


## Set fall speed of the current piece and future pieces while an effect lasts.
func set_fall_multiplier(value: float) -> void:
	spell_state.fall_multiplier = value
	if _current != null:
		_current.fall_multiplier = value


## Moves the whole tower (platform, pieces, spawn) up `cells`; bodies keep velocity, all woken.
func shift_up(cells: int) -> void:
	TowerShift.shift_up(self, _settled, cells)
	shift_cells += cells
	wake_all()


## Removes a settled piece (no piece_dropped), wakes the rest, emits piece_removed.
func remove_piece(id: int) -> void:
	for i in _settled.size():
		if _settled[i].id == id:
			_settled[i].queue_free()
			_settled.remove_at(i)
			wake_all()
			_height_timer = 0.0
			piece_removed.emit(id)
			return


## The next `n` piece kinds (PieceDefs.Kind) for a preview.
func next_pieces(n: int) -> Array[int]:
	return _queue.peek(n)


## Continuous central force on all settled pieces for `duration` s (woken). Pieces landing during
## that time are pushed too. `per_mass` = `force` is an acceleration (px/s^2), scaled by each mass.
func apply_force_all(force: Vector2, duration: float, per_mass: bool = false) -> void:
	_forces.append({"force": force, "left": duration, "per_mass": per_mass})
	wake_all()


## Wake every settled piece (sleeping bodies ignore changed forces / gravity).
func wake_all() -> void:
	for p in _settled:
		p.sleeping = false


## Local rect (px) a modifier area should cover: the grid plus a margin, down to the drop line.
func get_play_rect() -> Rect2:
	var margin: float = PLAY_MARGIN_CELLS * Grid.CELL
	var top: float = -_grid.y * Grid.CELL - margin
	return Rect2(-margin, top, _grid.x * Grid.CELL + 2.0 * margin, _drop_line_y - top)


func _physics_process(delta: float) -> void:
	if _queue == null:
		return
	_apply_forces(delta)
	if spell_state.wind_accel != 0.0:
		for p in _settled:
			p.apply_central_force(Vector2(spell_state.wind_accel * p.mass, 0.0))
	_check_drops()
	_height_timer -= delta
	if _height_timer <= 0.0:
		_height_timer = Tuning.tower_height_interval
		_update_height()


func _spawn_next() -> void:
	if not spawning_enabled:
		return
	var kind: int = _queue.pop()
	var variant: int = spell_state.next_variant()
	var size: int = PieceDefs.box_size(kind, variant)
	var spawn: Vector2i = Vector2i(_grid.x / 2, _grid.y - 2)
	var spawns: Array = _map.get("spawns", [])
	if not spawns.is_empty():
		spawn = Vector2i(int(spawns[0]["x"]), int(spawns[0]["y"]))
	var x: float = Grid.snap_half((spawn.x + 0.5 - size / 2.0) * Grid.CELL)
	x = clampf(x, 0.0, (_grid.x - size) * Grid.CELL)
	# Whichever is lower on screen: the map spawn row or a few cells above the tower top.
	var spawn_y: float = -(spawn.y + 1) * Grid.CELL
	var above_tower: float = -(_height + Tuning.spawn_clearance_cells + size) * Grid.CELL
	_spawn_top_y = maxf(spawn_y, above_tower)
	_current = _CONTROLLED.instantiate()
	_current_material = spell_state.next_material(material_id)
	_current.setup(_next_id, kind, rules, Vector2(x, _spawn_top_y), rules.fall_speed_at(_landed_total), variant)
	_current.fall_multiplier = spell_state.fall_multiplier
	_next_id += 1
	_current.landed.connect(_on_landed)
	add_child(_current)
	if _soft_drop:
		_current.apply_command(PlayerInput.Cmd.SOFT_DROP_ON)


func _on_landed() -> void:
	var p: ControlledPiece = _current
	var s: SettledPiece = _SETTLED.instantiate()
	s.setup(p.id, p.kind, p.rot_index, rules, p.transform, Vector2(p.side_velocity, p.fall_speed_px()), _current_material, p.variant)
	add_child(s)
	_settled.append(s)
	_landed_total += 1
	p.queue_free()
	_current = null
	piece_settled.emit(s.id)
	_spawn_next()


func _check_drops() -> void:
	for i in range(_settled.size() - 1, -1, -1):
		if _settled[i].center_px().y > _drop_line_y:
			_drop(_settled[i].id)
			_settled[i].queue_free()
			_settled.remove_at(i)
	if _current != null and _current.position.y > _drop_line_y:
		var id: int = _current.id
		_current.queue_free()
		_current = null
		piece_dropped.emit(id)
		_spawn_next()


func _drop(id: int) -> void:
	piece_dropped.emit(id)


func _update_height() -> void:
	var top: float = 0.0
	for p in _settled:
		if p.linear_velocity.length() < Tuning.tower_stable_speed:
			top = maxf(top, -p.top_y() / Grid.CELL - 1.0)
	if absf(top - _height) > HEIGHT_EPSILON:
		_height = top
		height_changed.emit(_height)


func _apply_forces(delta: float) -> void:
	for i in range(_forces.size() - 1, -1, -1):
		var f: Dictionary = _forces[i]
		for p in _settled:
			p.apply_central_force(f["force"] * (p.mass if f["per_mass"] else 1.0))
		f["left"] = float(f["left"]) - delta
		if float(f["left"]) <= 0.0:
			_forces.remove_at(i)


func _setup_modifiers(base_seed: int) -> void:
	var mods: Dictionary = _map.get("modifiers", {})
	var w: float = rules.wind + float(mods.get("wind", 0.0))
	if w > 0.0:
		wind = WindModifier.new()
		add_child(wind)
		wind.setup(self, w, hash("wind%d" % base_seed))
		wind_visual = WindVisual.new()
		add_child(wind_visual)
		wind_visual.setup(get_play_rect(), wind)
	var t: float = rules.gravity_tilt + float(mods.get("gravity_tilt", 0.0))
	if t > 0.0:
		tilt = GravityTiltModifier.new()
		add_child(tilt)
		tilt.setup(self, t, hash("tilt%d" % base_seed))
