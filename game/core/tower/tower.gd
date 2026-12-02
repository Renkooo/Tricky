class_name Tower
extends Node2D
## One player's platform, falling piece and settled pieces. Local space: origin = bottom-left
## corner of map cell (0,0), y up is negative (see Grid.map_cell_to_px).
## It only talks to the outside through signals and its public methods.

signal piece_settled(piece_id: int)
signal piece_dropped(piece_id: int)
signal height_changed(height_cells: float)

const _CONTROLLED := preload("res://core/piece/controlled_piece.tscn")
const _SETTLED := preload("res://core/piece/settled_piece.tscn")

const STABLE_SPEED := 20.0  # px/s: slower pieces count for the height
const DROP_MARGIN_CELLS := 3
const SPAWN_CLEARANCE_CELLS := 11  # spawn this far above the tower top (never above the map spawn row)
const HEIGHT_INTERVAL := 0.2
const HEIGHT_EPSILON := 0.01
const DEFAULT_GRID := Vector2i(10, 40)

var player_id: int = 0
var rules: RuleSet
## Material of pieces that land from now on (already settled pieces keep theirs).
var material_id: String = "wood"

var _map: Dictionary
var _grid: Vector2i = DEFAULT_GRID
var _queue: PieceQueue
var _current: ControlledPiece
var _settled: Array[SettledPiece] = []
var _next_id: int = 0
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
	_drop_line_y = _base_y + DROP_MARGIN_CELLS * Grid.CELL
	_spawn_next()


## Put a specific kind at the front of the queue (debug / spells).
func inject_next(kind: int) -> void:
	_queue.inject_front(kind)


## Forward a command (from PlayerInput, a bot or the network) to the falling piece.
func handle_command(cmd: int, _arg: int = 0) -> void:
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


## Number of settled pieces (debug panel, tests).
func settled_count() -> int:
	return _settled.size()


## The next `n` piece kinds (PieceDefs.Kind) for a preview.
func next_pieces(n: int) -> Array[int]:
	return _queue.peek(n)


## One-shot push of all settled pieces (impulse = force * duration).
## TODO(M2): real continuous force for `duration` seconds when wind/quake modifiers land.
func apply_force_all(force: Vector2, duration: float) -> void:
	for p in _settled:
		p.apply_central_impulse(force * duration)


func _physics_process(delta: float) -> void:
	if _queue == null:
		return
	_check_drops()
	_height_timer -= delta
	if _height_timer <= 0.0:
		_height_timer = HEIGHT_INTERVAL
		_update_height()


func _spawn_next() -> void:
	var kind: int = _queue.pop()
	var size: int = PieceDefs.box_size(kind)
	var spawn: Vector2i = Vector2i(_grid.x / 2, _grid.y - 2)
	var spawns: Array = _map.get("spawns", [])
	if not spawns.is_empty():
		spawn = Vector2i(int(spawns[0]["x"]), int(spawns[0]["y"]))
	var x: float = Grid.snap_half((spawn.x + 0.5 - size / 2.0) * Grid.CELL)
	x = clampf(x, 0.0, (_grid.x - size) * Grid.CELL)
	# Whichever is lower on screen: the map spawn row or a few cells above the tower top.
	var spawn_y: float = -(spawn.y + 1) * Grid.CELL
	var above_tower: float = -(_height + SPAWN_CLEARANCE_CELLS + size) * Grid.CELL
	_spawn_top_y = maxf(spawn_y, above_tower)
	_current = _CONTROLLED.instantiate()
	_current.setup(_next_id, kind, rules, Vector2(x, _spawn_top_y))
	_next_id += 1
	_current.landed.connect(_on_landed)
	add_child(_current)
	if _soft_drop:
		_current.apply_command(PlayerInput.Cmd.SOFT_DROP_ON)


func _on_landed() -> void:
	var p: ControlledPiece = _current
	var s: SettledPiece = _SETTLED.instantiate()
	s.setup(p.id, p.kind, p.rot_index, rules, p.transform, Vector2(0.0, p.fall_speed_px()), material_id)
	add_child(s)
	_settled.append(s)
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
		if p.linear_velocity.length() < STABLE_SPEED:
			top = maxf(top, -p.top_y() / Grid.CELL - 1.0)
	if absf(top - _height) > HEIGHT_EPSILON:
		_height = top
		height_changed.emit(_height)
