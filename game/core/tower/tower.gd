class_name Tower
extends Node2D
## One player's platform, falling piece and settled pieces. Local space: origin = bottom-left
## corner of map cell (0,0), y up is negative (see Grid.map_cell_to_px).
## It only talks to the outside through signals and its public methods.
## Co-op: `setup(..., slots)` gives several players their own falling piece + queue on one shared
## tower (see TowerSlot). Every slot argument defaults to 0, so single-player code is unchanged.

signal piece_settled(piece_id: int)
signal piece_dropped(piece_id: int)
signal piece_removed(piece_id: int)  ## remove_piece() finished (not a drop)
signal height_changed(height_cells: float)
signal platform_crumbled(x: int, y: int)  ## a crumble cell vanished (map cell)

const HEIGHT_EPSILON := 0.01
const PLAY_MARGIN_CELLS := 2  ## play rect margin left/right/above (tilt area)
const DEFAULT_GRID := Vector2i(10, 40)

var player_id: int = 0
var rules: RuleSet
## Material of pieces that land from now on (already settled pieces keep theirs).
var material_id: String = "wood"
var spell_state := TowerSpellState.new()
## False = no new piece spawns in any slot after the current ones resolve (a mode ended the round).
var spawning_enabled: bool = true
var shift_cells: int = 0  ## cells the whole tower was moved up by shift_up()

## Modifiers (null when strength is 0 for these rules + map). Connect to their signals for warnings.
var wind: WindModifier
var tilt: GravityTiltModifier
var wind_visual: WindVisual

var _map: Dictionary
var _grid: Vector2i = DEFAULT_GRID
var _slots: Array[TowerSlot] = []
var _slot_targets: Dictionary = {}  ## slot -> Vector2i planned columns
var _slot_of: Dictionary = {}  ## piece id -> slot index
## Slot-0 views kept for tests and match_scene (single-player code reaches the piece through them).
var _queue: PieceQueue:
	get: return _slots[0].queue
	set(v): _slots[0].queue = v
var _current: ControlledPiece:
	get: return _slots[0].current
	set(v): _slots[0].current = v
var _settled: Array[SettledPiece] = []
var _next_id: int = 0
var _landed_total: int = 0  ## pieces landed so far (drives fall_speed_ramp)
var _forces := TowerForces.new()
var _chaos := TowerChaos.new()
var _platform: TowerPlatform
var _height: float = 0.0
var _height_timer: float = 0.0
var _drop_line_y: float = 0.0
var _base_y: float = 0.0


## Build the platform and spawn the first piece(s). Call after add_child. `piece_seed` < 0 = random.
## `slots` > 1 = co-op: slot i has its own queue (seed + i) and spawns at map spawn i (or evenly spread).
## ponytail: `map` is the raw Registry dictionary; a typed MapData comes with the editor (M7).
func setup(p_player_id: int, map: Dictionary, p_rules: RuleSet, piece_seed: int = -1, slots: int = 1) -> void:
	player_id = p_player_id
	rules = p_rules
	_map = map
	var g: Dictionary = map.get("grid", {})
	_grid = Vector2i(int(g.get("w", DEFAULT_GRID.x)), int(g.get("h", DEFAULT_GRID.y)))
	var base_seed: int = piece_seed if piece_seed >= 0 else randi()
	for i in maxi(slots, 1):
		_slots.append(TowerSlot.new(i, maxi(slots, 1), base_seed))
	_platform = TowerPlatform.new()
	_platform.build(self, map)
	_platform.crumbled.connect(func(c: Vector2i) -> void:
		wake_all()
		platform_crumbled.emit(c.x, c.y))
	_base_y = TowerSpawn.base_y(map)
	_drop_line_y = _base_y + Tuning.tower_drop_line_cells * Grid.CELL
	TowerModifiers.install(self, map, rules, piece_seed if piece_seed >= 0 else randi())
	_spawn_next()


func slot_count() -> int:
	return _slots.size()


## Slot a piece id belongs to (falling, settled or already gone); -1 = unknown id.
func slot_of(piece_id: int) -> int:
	return _slot_of.get(piece_id, -1)


## A player left (false) or came back (true): a disabled slot frees its falling piece and spawns nothing.
func set_slot_enabled(slot: int, on: bool) -> void:
	var sl: TowerSlot = _slots[slot]
	sl.enabled = on
	if not on and sl.current != null:
		sl.current.queue_free()
		sl.current = null
	elif on and sl.current == null:
		sl.spawn(self)


## Put a specific kind at the front of the queue (debug / spells). slot -1 = every slot.
func inject_next(kind: int, slot: int = -1) -> void:
	for sl in _slots:
		if slot < 0 or sl.index == slot:
			sl.queue.inject_front(kind)


## Forward a command (from PlayerInput, a bot or the network) to the slot's falling piece.
func handle_command(cmd: int, _arg: int = 0, slot: int = 0) -> void:
	_slots[slot].command(spell_state.map_command(cmd))


## Physics modifiers use commands without passing through Mirror's player-control mapping.
func handle_external_command(cmd: int, slot: int = 0) -> void:
	_slots[slot].command(cmd)


## Highest settled-piece edge in cells above the platform's row 0 (0 = empty tower).
func get_top_height_cells() -> float:
	return _height


## Local y (px, up = negative) of the top of the most recently spawned piece (highest over all slots).
func get_spawn_top_y() -> float:
	var y: float = _slots[0].spawn_top_y
	for sl in _slots:
		y = minf(y, sl.spawn_top_y)
	return y


## Local y (px) of the bottom of the platform's lowest cell (camera range base).
func get_base_y() -> float:
	return _base_y


## Width of the map grid in local pixels.
func grid_width_px() -> float:
	return _grid.x * Grid.CELL


## The tower's static platform body, for temporary shaking effects.
func platform_body() -> StaticBody2D:
	return _platform.static_body


## Crumbles the next crumble cell (outermost first, alternating sides): it shakes for
## Tuning.platform_crumble_warning s, then leaves the collision. False when none is left.
func crumble_next() -> bool:
	return _platform.crumble_next()


## Map cells currently in their warning second (will vanish soon).
func crumbling_cells() -> Array[Vector2i]:
	return _platform.warning_cells()


## Co-op: columns (x = first, y = last, platform-cell columns) a teammate's slot plans to use;
## Vector2i(-1, -1) = none. Replaces the old meta `bot_target_<slot>` (still honoured as fallback).
func slot_target(slot: int) -> Vector2i:
	if _slot_targets.has(slot):
		return _slot_targets[slot]
	return get_meta("bot_target_%d" % slot, Vector2i(-1, -1))


func set_slot_target(slot: int, cols: Vector2i) -> void:
	_slot_targets[slot] = cols


## Crumble cells that have not started crumbling yet.
func crumble_cells_left() -> int:
	return _platform.cells_left()


## See-saw angle in radians (0 on maps without a pivot). Platform at rest = unchanged coordinates.
func platform_angle() -> float:
	return _platform.angle()


## Chaos: gravity factor for settled pieces and the falling piece's fall speed (1.0 = normal).
func set_gravity_scale(f: float) -> void:
	_chaos.set_gravity_scale(f, _settled)
	_apply_fall_multiplier()
	wake_all()


## Chaos: every settled piece (and pieces landing meanwhile) takes material `id` until restore_materials().
func set_material_all(id: String) -> void:
	_chaos.set_material_all(id, _settled, rules)
	wake_all()


func restore_materials() -> void:
	_chaos.restore_materials(_settled, rules)


## Chaos growth: settled pieces (incl. collision) scale by `f`; 1.0 reverts.
func set_piece_scale(f: float) -> void:
	_chaos.set_piece_scale(f, _settled)
	wake_all()


## Chaos: a heavy round body falls from above at `x_cells` (grid columns) and frees itself below the drop line.
func spawn_meteor(x_cells: float) -> Meteor:
	var m := Meteor.new()
	m.setup(Vector2(x_cells * Grid.CELL, minf(get_spawn_top_y(), -_height * Grid.CELL) - 4.0 * Grid.CELL), _drop_line_y + 4.0 * Grid.CELL)
	add_child(m)
	return m


## Number of settled pieces (debug panel, tests).
func settled_count() -> int:
	return _settled.size()


## Live settled pieces (not the falling one, none queued for deletion).
func get_settled_pieces() -> Array[SettledPiece]:
	return _settled.duplicate()


## The slot's falling piece, or null between pieces.
func current_piece(slot: int = 0) -> ControlledPiece:
	return _slots[slot].current


## Most recently landed piece still in the tower.
func last_settled_piece() -> SettledPiece:
	return _settled[-1] if not _settled.is_empty() else null


## Set fall speed of the current piece and future pieces while an effect lasts.
func set_fall_multiplier(value: float) -> void:
	spell_state.fall_multiplier = value
	_apply_fall_multiplier()


func _apply_fall_multiplier() -> void:
	for sl in _slots:
		if sl.current != null:
			sl.current.fall_multiplier = _fall_multiplier()


func _fall_multiplier() -> float:
	return spell_state.fall_multiplier * maxf(_chaos.gravity_scale, 0.0)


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


## The next `n` piece kinds (PieceDefs.Kind) of a slot's queue, for a preview.
func next_pieces(n: int, slot: int = 0) -> Array[int]:
	return _slots[slot].queue.peek(n)


## Continuous central force on all settled pieces for `duration` s (woken). Pieces landing during
## that time are pushed too. `per_mass` = `force` is an acceleration (px/s^2), scaled by each mass.
func apply_force_all(force: Vector2, duration: float, per_mass: bool = false) -> void:
	_forces.add(force, duration, per_mass)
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
	if _slots.is_empty():
		return
	_forces.step(delta, _settled, spell_state.wind_accel)
	_check_drops()
	_height_timer -= delta
	if _height_timer <= 0.0:
		_height_timer = Tuning.tower_height_interval
		_update_height()


## Spawns the next piece of every slot that has none (slot 0 only: tests and match_scene call it).
func _spawn_next() -> void:
	for sl in _slots:
		if sl.current == null or sl.current.is_queued_for_deletion():
			sl.spawn(self)


func _on_landed(slot: TowerSlot) -> void:
	var s: SettledPiece = slot.settle(self)
	_chaos.on_landed(s, rules)
	_settled.append(s)
	_landed_total += 1
	piece_settled.emit(s.id)
	slot.spawn(self)


func _check_drops() -> void:
	for i in range(_settled.size() - 1, -1, -1):
		if _settled[i].center_px().y > _drop_line_y:
			piece_dropped.emit(_settled[i].id)
			_settled[i].queue_free()
			_settled.remove_at(i)
	for sl in _slots:
		var id: int = sl.drop_if_below(_drop_line_y)
		if id >= 0:
			piece_dropped.emit(id)
			sl.spawn(self)


func _update_height() -> void:
	var top: float = TowerSpawn.stable_top_cells(_settled)
	if absf(top - _height) > HEIGHT_EPSILON:
		_height = top
		height_changed.emit(_height)
