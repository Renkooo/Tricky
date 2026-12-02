class_name ControlledPiece
extends Node2D
## The falling, player-controlled piece. Kinematic: it never pushes anything; moves and
## rotations are rejected if they would overlap a body (PieceProbe shape queries).
## Origin = top-left of the piece's bounding box (see PieceDefs).

signal landed  ## lock delay elapsed on contact, or hard drop

const LOCK_DELAY := 0.15
const MAX_LOCK_RESETS := 8  ## successful slides/rotations that restart the lock delay
## Vertical "tuck" offsets tried when a horizontal move is blocked (px, up to half a cell).
const TUCK_STEP := 2.0
const TUCK_MAX := Grid.HALF_CELL
const SOFT_DROP_MULT := 4.0
const MAX_DROP_CELLS := 100
const BISECT_STEPS := 12
const GHOST_REFRESH := 0.1
const GHOST_FILL_ALPHA := 0.18
const OUTLINE_WIDTH := 2.0
## Horizontal rotation kicks, in cells, tried in order.
const KICKS: Array[float] = [0.0, 0.5, -0.5, 1.0, -1.0]

var id: int = 0
var kind: int = 0
var rot_index: int = 0

var _rules: RuleSet
var _soft: bool = false
var _lock: float = 0.0
var _lock_resets: int = 0
var _done: bool = false
var _ghost_y: float = INF  # absolute y (parent space) of the hard-drop spot, INF = none
var _ghost_timer: float = 0.0


## Configure before adding to the tree. `origin` is the top-left of the bounding box.
func setup(p_id: int, p_kind: int, rules: RuleSet, origin: Vector2) -> void:
	id = p_id
	kind = p_kind
	_rules = rules
	position = origin


## Current fall speed in px/s.
func fall_speed_px() -> float:
	return _rules.fall_speed * (SOFT_DROP_MULT if _soft else 1.0) * Grid.CELL


## Apply a PlayerInput.Cmd (other commands are ignored here).
func apply_command(cmd: int) -> void:
	if _done:
		return
	match cmd:
		PlayerInput.Cmd.MOVE_L_HALF: _try_move(-Grid.HALF_CELL)
		PlayerInput.Cmd.MOVE_R_HALF: _try_move(Grid.HALF_CELL)
		PlayerInput.Cmd.MOVE_L_FULL: _try_move(-Grid.CELL)
		PlayerInput.Cmd.MOVE_R_FULL: _try_move(Grid.CELL)
		PlayerInput.Cmd.ROTATE_CW: _try_rotate(1)
		PlayerInput.Cmd.ROTATE_CCW: _try_rotate(-1)
		PlayerInput.Cmd.SOFT_DROP_ON: _soft = _rules.soft_drop
		PlayerInput.Cmd.SOFT_DROP_OFF: _soft = false
		PlayerInput.Cmd.HARD_DROP: hard_drop()


## Move instantly to contact and land (no-op if the RuleSet forbids hard drop).
func hard_drop() -> void:
	if _done or not _rules.hard_drop:
		return
	position.y += _free_drop(MAX_DROP_CELLS * Grid.CELL)
	_land()


func _physics_process(delta: float) -> void:
	if _done:
		return
	var dy: float = fall_speed_px() * delta
	var free: float = _free_drop(dy)
	position.y += free
	_lock = _lock + delta if free < dy else 0.0
	if _lock >= LOCK_DELAY:
		_land()
		return
	_ghost_timer -= delta
	if _ghost_timer <= 0.0:
		_refresh_ghost()
	queue_redraw()


func _land() -> void:
	_done = true
	landed.emit()


func _blocked(origin: Vector2, cells: Array[Vector2i]) -> bool:
	var shift: Vector2 = origin - position
	return PieceProbe.blocked(get_world_2d().direct_space_state, cells, global_position + shift)


## How far (px, <= max_px) the piece can move straight down before overlapping.
func _free_drop(max_px: float) -> float:
	var cells: Array[Vector2i] = PieceDefs.cells(kind, rot_index)
	var lo: float = 0.0
	while lo < max_px:
		var hi: float = minf(lo + Grid.CELL, max_px)  # steps of one cell: nothing thin enough to skip
		if _blocked(position + Vector2(0.0, hi), cells):
			for i in BISECT_STEPS:
				var mid: float = (lo + hi) * 0.5
				if _blocked(position + Vector2(0.0, mid), cells):
					hi = mid
				else:
					lo = mid
			return lo
		lo = hi
	return max_px


func _try_move(dx: float) -> void:
	var cells: Array[Vector2i] = PieceDefs.cells(kind, rot_index)
	# Tuck: the piece falls continuously, so its y is rarely cell-aligned and a 1-cell gap
	# would reject it. Try the smallest vertical nudge (down before up) that makes it fit.
	var nudge: float = 0.0
	while nudge <= TUCK_MAX:
		for dy: float in [nudge, -nudge]:
			var target: Vector2 = position + Vector2(dx, dy)
			if not _blocked(target, cells):
				position = target
				_after_adjust()
				return
		nudge += TUCK_STEP


func _try_rotate(dir: int) -> void:
	var new_rot: int = posmod(rot_index + dir, PieceDefs.ROTATIONS)
	var cells: Array[Vector2i] = PieceDefs.cells(kind, new_rot)
	for k in KICKS:
		var target: Vector2 = position + Vector2(k * Grid.CELL, 0.0)
		if not _blocked(target, cells):
			position = target
			rot_index = new_rot
			_after_adjust()
			return


## After a successful slide/rotation: restart the lock delay (limited) and refresh the ghost.
func _after_adjust() -> void:
	if _lock > 0.0 and _lock_resets < MAX_LOCK_RESETS:
		_lock = 0.0
		_lock_resets += 1
	_refresh_ghost()


func _refresh_ghost() -> void:
	_ghost_timer = GHOST_REFRESH
	_ghost_y = INF
	if not _rules.ghost:
		return
	var max_px: float = MAX_DROP_CELLS * Grid.CELL
	var d: float = _free_drop(max_px)
	if d < max_px:
		_ghost_y = position.y + d


func _draw() -> void:
	if _rules == null:
		return
	var col: Color = PieceDefs.color(kind)
	var cell_size := Vector2.ONE * Grid.CELL
	for c in PieceDefs.cells(kind, rot_index):
		var r := Rect2(Vector2(c) * Grid.CELL, cell_size)
		if _ghost_y != INF:
			var g := Rect2(r.position + Vector2(0.0, _ghost_y - position.y), cell_size)
			draw_rect(g, Color(col, GHOST_FILL_ALPHA))
			draw_rect(g, col, false, OUTLINE_WIDTH)
		draw_rect(r, col)
		draw_rect(r, col.darkened(0.4), false, OUTLINE_WIDTH)
