class_name TrophyIcon
extends Control
## Row of `count` drawn gold cups.

const GOLD := Color(0.95, 0.72, 0.15)
const EDGE := Color(0.5, 0.33, 0.05)

var count: int = 1
var _px: float = 34.0


func _init(p_count: int, px: float = 34.0) -> void:
	count = p_count
	_px = px
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(maxi(count, 1) * px * 1.15, px)


func _draw() -> void:
	for i in count:
		_cup(Vector2(i * _px * 1.15 + _px * 0.5, 0.0), _px)


func _cup(o: Vector2, s: float) -> void:
	for side: float in [-1.0, 1.0]:  # handles
		draw_arc(o + Vector2(side * s * 0.3, s * 0.24), s * 0.15, 0.0, TAU, 16, EDGE, s * 0.07)
	var bowl: PackedVector2Array = [o + Vector2(-0.32, 0.06) * s, o + Vector2(0.32, 0.06) * s, o + Vector2(0.24, 0.42) * s,
			o + Vector2(0.07, 0.58) * s, o + Vector2(-0.07, 0.58) * s, o + Vector2(-0.24, 0.42) * s]
	draw_colored_polygon(bowl, GOLD)
	bowl.append(bowl[0])
	draw_polyline(bowl, EDGE, 2.0, true)
	draw_rect(Rect2(o + Vector2(-0.06, 0.56) * s, Vector2(0.12, 0.2) * s), EDGE)
	draw_rect(Rect2(o + Vector2(-0.24, 0.76) * s, Vector2(0.48, 0.16) * s), GOLD)
	draw_rect(Rect2(o + Vector2(-0.24, 0.76) * s, Vector2(0.48, 0.16) * s), EDGE, false, 2.0)
