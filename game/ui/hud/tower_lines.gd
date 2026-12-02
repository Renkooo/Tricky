class_name TowerLines
extends Node2D
## World overlay of one tower (child of the Tower): finish line (Race), laser line (Puzzle) at the
## map `lines` row, plus a subtle drop-zone line under the platform. Heights are in cells like
## Tower.get_top_height_cells(): a line at height h is the top edge of a piece of that height.

var _finish_y: float = INF
var _laser_y: float = INF
var _x0: float = 0.0
var _x1: float = 0.0
var _drop_y: float = 0.0
## Set by MatchScene once the mode exists; its `laser_row` hud state (per player) moves the laser line.
var mode: GameMode
var _player_id: int = 0


func setup(ctx: MatchContext, tower: Tower) -> void:
	_player_id = tower.player_id
	_finish_y = _y_of(ctx.line("finish"))
	_laser_y = _y_of(ctx.line("laser"))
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
		draw_line(Vector2(_x0, _laser_y), Vector2(_x1, _laser_y), Color(1.0, 0.2, 0.2, 0.9), 3.0)
	draw_line(Vector2(_x0, _drop_y), Vector2(_x1, _drop_y), Color(1, 1, 1, 0.15), 1.0)
