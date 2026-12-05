class_name TowerLines
extends Node2D
## World overlay of one tower (child of the Tower): finish line (Race), laser lines (Puzzle) at the
## map `lines` row, plus a subtle drop-zone line under the platform. Heights are in cells like
## Tower.get_top_height_cells(): a line at height h is the top edge of a piece of that height.

var _finish_y: float = INF
var _laser_y: float = INF
var _laser_gaps: Array[float] = [0.0]  ## extra horizontal lasers: px above the lowest one
var _laser_xs: Array[float] = []  ## vertical lasers (px, tower space)
var _grid_h_px: float = 0.0
var _x0: float = 0.0
var _x1: float = 0.0
var _drop_y: float = 0.0
## Set by MatchScene once the mode exists; its `laser_row` hud state (per player) moves the laser line.
var mode: GameMode
var _player_id: int = 0


func setup(ctx: MatchContext, tower: Tower) -> void:
	_player_id = tower.player_id
	_finish_y = _y_of(ctx.line("finish"))
	var lasers: Array[Dictionary] = ctx.lasers()
	var rows: Array[float] = MapLasers.values(lasers, MapLasers.H)
	var low: float = rows.min() if not rows.is_empty() else INF
	_laser_y = _y_of(low)
	_laser_gaps.clear()
	for row: float in rows:
		_laser_gaps.append((row - low) * Grid.CELL)
	for x: float in MapLasers.values(lasers, MapLasers.V):
		_laser_xs.append(x * Grid.CELL)
	_grid_h_px = float(int((ctx.map.get("grid", {}) as Dictionary).get("h", 40))) * Grid.CELL
	var r: Rect2 = tower.get_play_rect()
	_x0 = r.position.x
	_x1 = r.end.x
	_drop_y = r.end.y
	z_index = 5


func _process(_delta: float) -> void:
	if mode == null:
		return
	var row: Variant = mode.get_hud_state(_player_id).get("laser_row")
	if row is float and not is_equal_approx(_y_of(row), _laser_y):
		_laser_y = _y_of(row)
		queue_redraw()


func _y_of(height: float) -> float:
	return -(height + 1.0) * Grid.CELL if is_finite(height) else INF


func _draw() -> void:
	if is_finite(_finish_y):
		draw_line(Vector2(_x0, _finish_y), Vector2(_x1, _finish_y), Color(0.3, 1.0, 0.4, 0.9), 3.0)
	if is_finite(_laser_y):
		for gap: float in _laser_gaps:
			draw_line(Vector2(_x0, _laser_y - gap), Vector2(_x1, _laser_y - gap), Color(1.0, 0.2, 0.2, 0.9), 3.0)
	for x: float in _laser_xs:
		draw_line(Vector2(x, -_grid_h_px), Vector2(x, 0.0), Color(1.0, 0.2, 0.2, 0.9), 3.0)
	draw_line(Vector2(_x0, _drop_y), Vector2(_x1, _drop_y), Color(1, 1, 1, 0.15), 1.0)
