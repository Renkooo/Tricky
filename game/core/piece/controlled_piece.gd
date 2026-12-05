class_name ControlledPiece
extends Node2D
## The falling, player-controlled piece. Kinematic: it never pushes anything; moves and
## rotations are rejected if they would overlap a body (PieceProbe shape queries).
## Origin = top-left of the piece's bounding box (see PieceDefs).

signal landed  ## lock delay elapsed on contact, or hard drop
signal nudged(dir: int)  ## a full-cell nudge was made (visual effects; the piece itself leans)

const MAX_DROP_CELLS := 100
const BISECT_STEPS := 12

var id: int = 0
var kind: int = 0
var rot_index: int = 0
var variant: int = PieceDefs.Variant.NORMAL
## Horizontal speed (px/s) handed to the SettledPiece when a side bump releases this piece
## (it bounces back from what it hit; Tuning.piece_kickback_self).
var side_velocity: float = 0.0
## Co-op: physics layer value of this piece's FallingProxy (0 = none) and the layers it collides with.
var proxy_layer: int = 0
var probe_mask: int = 1

var _rules: RuleSet
var _fall_cells: float = 0.0
var _drop_cells: float = 0.0  # current fall speed (cells/s): eases up while soft drop is held
var _soft: bool = false
var _lock: float = 0.0
var _lock_resets: int = 0
var _done: bool = false
var fall_multiplier: float = 1.0
var paused: bool = false  ## finish-line hold (#28): frozen in place, no fall / moves / drop
var _ghost_y: float = INF  # absolute y (parent space) of the hard-drop spot, INF = none
var _ghost_timer: float = 0.0
var _proxy: FallingProxy
var spawn_x: float = 0.0  ## x at setup(); sideways moves are limited around it (Tuning.controls_max_side_cells)
var _tilt: float = 0.0  # rad, visual lean after a nudge (Tuning.fx_nudge_tilt_*)


## Configure before adding to the tree. `origin` is the top-left of the bounding box.
## `fall_cells` < 0 = RuleSet.fall_speed (cells/s; the Tower passes the ramped speed).
func setup(p_id: int, p_kind: int, rules: RuleSet, origin: Vector2, fall_cells: float = -1.0,
		p_variant: int = PieceDefs.Variant.NORMAL) -> void:
	id = p_id
	variant = p_variant
	_fall_cells = rules.fall_speed if fall_cells < 0.0 else fall_cells
	_drop_cells = _fall_cells
	kind = p_kind
	_rules = rules
	position = origin
	spawn_x = origin.x


func _ready() -> void:
	PieceSkin.apply(self)
	if proxy_layer > 0:
		_proxy = FallingProxy.new()
		_proxy.collision_layer = proxy_layer
		add_child(_proxy)
		_proxy.set_cells(PieceDefs.cells(kind, rot_index, variant))


## Current fall speed in px/s.
func fall_speed_px() -> float:
	return _drop_cells * fall_multiplier * Grid.CELL


## Soft drop accelerates the fall up to Tuning.piece_soft_drop_max; releasing eases it back.
func _update_drop_speed(delta: float) -> void:
	if _soft:
		_drop_cells = minf(_drop_cells + Tuning.piece_soft_drop_accel * delta, maxf(Tuning.piece_soft_drop_max, _fall_cells))
	else:
		_drop_cells = maxf(_drop_cells - Tuning.piece_soft_drop_decel * delta, _fall_cells)


## Apply a PlayerInput.Cmd (other commands are ignored here).
func apply_command(cmd: int) -> void:
	if _done or paused:
		return
	match cmd:
		PlayerInput.Cmd.MOVE_L_HALF: _try_move(-Grid.HALF_CELL)
		PlayerInput.Cmd.MOVE_R_HALF: _try_move(Grid.HALF_CELL)
		PlayerInput.Cmd.MOVE_L_FULL: _try_move(-Grid.CELL, true)
		PlayerInput.Cmd.MOVE_R_FULL: _try_move(Grid.CELL, true)
		PlayerInput.Cmd.ROTATE_CW: _try_rotate(1)
		PlayerInput.Cmd.ROTATE_CCW: _try_rotate(-1)
		PlayerInput.Cmd.SOFT_DROP_ON: _soft = _rules.soft_drop
		PlayerInput.Cmd.SOFT_DROP_OFF: _soft = false
		PlayerInput.Cmd.HARD_DROP: hard_drop()


## Move instantly to contact and land (no-op if the RuleSet forbids hard drop).
func hard_drop() -> void:
	if _done or paused or not _rules.hard_drop:
		return
	_fall(MAX_DROP_CELLS * Grid.CELL)
	_land()


func _physics_process(delta: float) -> void:
	if _done or paused or is_queued_for_deletion():  # removed this frame (drop line, spell): never land
		return
	_update_drop_speed(delta)
	_tilt = move_toward(_tilt, 0.0, deg_to_rad(Tuning.fx_nudge_tilt_deg) / maxf(Tuning.fx_nudge_tilt_time, 0.001) * delta)
	var dy: float = fall_speed_px() * delta
	var left: float = _fall(dy)
	_lock = _lock + delta if left > 0.0 else 0.0
	if left > 0.0 and _lock >= Tuning.piece_lock_delay:
		_land()
		return
	_ghost_timer -= delta
	if _ghost_timer <= 0.0:
		_refresh_ghost()
	queue_redraw()


func _land() -> void:
	if probe_mask != 1 and not _world_support():  # co-op: resting only on a teammate's falling piece
		_lock = 0.0
		return
	_done = true
	landed.emit()


## True when the world (platform / settled pieces, layer 1) is directly below, not just a proxy.
func _world_support() -> bool:
	var saved: int = probe_mask
	probe_mask = 1
	var free: float = _free_drop(Grid.HALF_CELL)
	probe_mask = saved
	return free < 2.0


func _blocked(origin: Vector2, cells: Array[Vector2i], graze: float = 0.0) -> bool:
	var shift: Vector2 = origin - position
	return PieceProbe.blocked(get_world_2d().direct_space_state, cells, global_position + shift, graze, probe_mask)


## How far (px, <= max_px) the piece can move straight down before overlapping.
func _free_drop(max_px: float) -> float:
	var cells: Array[Vector2i] = PieceDefs.cells(kind, rot_index, variant)
	var lo: float = 0.0
	while lo < max_px:
		var hi: float = minf(lo + Grid.CELL, max_px)  # steps of one cell: nothing thin enough to skip
		if _blocked(position + Vector2(0.0, hi), cells, Tuning.piece_graze_overlap_max):
			for i in BISECT_STEPS:
				var mid: float = (lo + hi) * 0.5
				if _blocked(position + Vector2(0.0, mid), cells, Tuning.piece_graze_overlap_max):
					hi = mid
				else:
					lo = mid
			return lo
		lo = hi
	return max_px


## Falls up to `px`, ignoring grazes narrower than Tuning.piece_graze_overlap_max. Returns the
## distance NOT fallen (> 0 = real support below).
func _fall(px: float) -> float:
	var free: float = _free_drop(px)
	position.y += free
	return px - free


func _space() -> PhysicsDirectSpaceState2D:
	return get_world_2d().direct_space_state


## Half-cell move, or a full-cell nudge (`nudge`). A move that stops at least
## Tuning.piece_side_release_min short is a real bump: both pieces get a kick and this one is released.
func _try_move(dx: float, nudge: bool = false) -> void:
	var reach: float = float(Tuning.controls_max_side_cells) * Grid.CELL
	dx = clampf(position.x + dx, spawn_x - reach, spawn_x + reach) - position.x  # at most max_side_cells either side of the spawn
	if is_zero_approx(dx):
		return
	var cells: Array[Vector2i] = PieceDefs.cells(kind, rot_index, variant)
	var off: Vector2 = PieceMotion.move_offset(_space(), cells, global_position, dx, probe_mask)
	if off != Vector2.ZERO:
		position += off
		_after_adjust()
	if nudge:
		_tilt = signf(dx) * deg_to_rad(Tuning.fx_nudge_tilt_deg)
		nudged.emit(int(signf(dx)))
	if absf(dx) - absf(off.x) >= Tuning.piece_side_release_min:
		_kickback(cells, signf(dx), nudge)
		_land()


## Bump reaction: this piece bounces back, a bumped settled piece is pushed on.
func _kickback(cells: Array[Vector2i], dir: float, nudge: bool) -> void:
	side_velocity = -dir * (Tuning.piece_nudge_kickback if nudge else Tuning.piece_kickback_self) * Grid.CELL
	var other: float = Tuning.piece_nudge_kickback if nudge else Tuning.piece_kickback_other
	PieceMotion.push_bumped(_space(), cells, global_position, dir, other, probe_mask)


func _try_rotate(dir: int) -> void:
	var new_rot: int = posmod(rot_index + dir, PieceDefs.ROTATIONS)
	var cells: Array[Vector2i] = PieceDefs.cells(kind, new_rot, variant)
	var base: float = PieceProbe.depth(_space(), PieceDefs.cells(kind, rot_index, variant), global_position, probe_mask)
	for k: float in Tuning.piece_rotation_kicks:
		var shift := Vector2(k * Grid.CELL, 0.0)
		if PieceMotion.allowed(_space(), cells, global_position + shift, base, probe_mask):
			position += shift
			rot_index = new_rot
			if _proxy != null:
				_proxy.set_cells(cells)
			_after_adjust()
			return
	if Tuning.piece_blocked_rotation_release and probe_mask == 1:
		_swing_and_release(dir)


## Blocked rotation: turn as far as the tower allows, then release the piece there.
func _swing_and_release(dir: int) -> void:
	var cells: Array[Vector2i] = PieceDefs.cells(kind, rot_index, variant)
	var a: float = PieceMotion.partial_turn(_space(), cells, global_position, dir, probe_mask)
	var xf: Transform2D = PieceMotion.turned(position, PieceMotion.centroid(cells), a)
	rotation = a
	position = xf.origin
	_land()


## After a successful slide/rotation: restart the lock delay (limited) and refresh the ghost.
func _after_adjust() -> void:
	if _lock > 0.0 and _lock_resets < Tuning.piece_max_lock_resets:
		_lock = 0.0
		_lock_resets += 1
	_refresh_ghost()


func _refresh_ghost() -> void:
	_ghost_timer = Tuning.piece_ghost_refresh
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
	var cells: Array[Vector2i] = PieceDefs.cells(kind, rot_index, variant)
	if _ghost_y != INF:
		GhostBeam.draw(self, cells, _ghost_y - position.y, col)
	PieceDraw.draw(self, kind, cells, col, _tilt)
