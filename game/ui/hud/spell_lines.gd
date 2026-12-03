class_name SpellLineOverlay
extends Node2D
## Thin purple milestone lines inside one tower frame (child of a Tower or RemoteTowerView).
## Rows are heights in cells (like TowerLines). A claimed line dims and sparkles once.

const COLOR := Color(0.72, 0.45, 1.0)
const FLASH_S := 1.2

var _rows: Array[float] = []
var _width_px: float = 0.0
var _claimed: int = 0
var _flash: Dictionary[int, float] = {}  ## line index -> seconds left of its claim flash


func setup(rows: Array[float], width_px: float) -> void:
	_rows = rows
	_width_px = width_px
	z_index = 4
	queue_redraw()


## Mark lines `0..index` as claimed; `index` flashes.
func claim(index: int) -> void:
	_claimed = maxi(_claimed, index + 1)
	_flash[index] = FLASH_S
	queue_redraw()


func _process(delta: float) -> void:
	if _flash.is_empty():
		return
	for i: int in _flash.keys():
		_flash[i] -= delta
		if _flash[i] <= 0.0:
			_flash.erase(i)
	queue_redraw()


func _draw() -> void:
	for i in _rows.size():
		var y: float = -(_rows[i] + 1.0) * Grid.CELL
		var left: float = _flash.get(i, 0.0)
		var a: float = 0.16 if i < _claimed else 0.5
		var w: float = 1.5
		if left > 0.0:
			var t: float = left / FLASH_S
			a = lerpf(0.16, 1.0, t)
			w = lerpf(1.5, 5.0, t)
			for k in 6:  # sparkles drifting up along the line
				var x: float = fposmod(float(k) * 0.37 + float(i) * 0.11, 1.0) * _width_px
				draw_circle(Vector2(x, y - (1.0 - t) * 26.0 * (0.5 + 0.1 * k)), 2.5 * t, Color(COLOR, t))
		draw_dashed_line(Vector2(0.0, y), Vector2(_width_px, y), Color(COLOR, a), w, 10.0)
