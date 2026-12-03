class_name StarRow
extends Control
## `max_stars` drawn stars, the first `filled` gold and the rest grey. Star `popping` is scaled by
## `pop` (0..1) for the pop-in animation (hidden at 0, overshoot in the middle).

const GOLD := Color(1.0, 0.82, 0.25)
const GREY := Color(0.38, 0.4, 0.46)
const GOLD_TEXT := Color(0.75, 0.5, 0.0)  ## gold readable on the cream cards
const OUTLINE := Color(0.12, 0.1, 0.06, 0.8)

var filled: int = 0:
	set(v):
		filled = v
		queue_redraw()
var max_stars: int = 3
var star_px: float = 26.0
var popping: int = -1  ## star index animating in (-1 none)
var pop: float = 1.0:
	set(v):
		pop = v
		queue_redraw()


func _init(px: float = 26.0, count: int = 3) -> void:
	max_stars = count
	star_px = px
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(count * px * 1.2, px)


static func star_points(center: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var a: float = -PI / 2.0 + i * PI / 5.0
		pts.append(center + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.42))
	return pts


func _draw() -> void:
	var step: float = size.x / max_stars
	for i in max_stars:
		var k: float = pop if i == popping else 1.0
		var scale_k: float = 1.0 + 0.45 * sin(k * PI) if i == popping else 1.0
		if i == popping and k <= 0.0:
			continue
		var pts := star_points(Vector2(step * (i + 0.5), size.y * 0.5), star_px * 0.5 * scale_k * minf(k * 3.0, 1.0))
		draw_colored_polygon(pts, GOLD if i < filled else GREY)
		pts.append(pts[0])
		draw_polyline(pts, OUTLINE, 1.5)
