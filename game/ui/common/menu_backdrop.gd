class_name MenuBackdrop
extends Control
## Painterly meadow behind the menus: sky gradient, sun, soft rolling hills. Pure _draw, no assets.

const SKY_TOP := Color("8fc6d8")
const SKY_BOTTOM := Color("f6e7c1")
const HILLS: Array[Color] = [Color("9cc27a"), Color("78a863"), Color("558c4e")]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.fill(self)
	resized.connect(queue_redraw)


func _draw() -> void:
	var s: Vector2 = size
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
			PackedColorArray([SKY_TOP, SKY_TOP, SKY_BOTTOM, SKY_BOTTOM]))
	draw_circle(Vector2(s.x * 0.82, s.y * 0.22), s.y * 0.11, Color(1, 0.95, 0.7, 0.9))
	for i in HILLS.size():
		var y: float = s.y * (0.74 + 0.09 * i)
		var pts := PackedVector2Array()
		for k in 41:
			var x: float = s.x * k / 40.0
			pts.append(Vector2(x, y + sin(x / s.x * TAU * (1.0 + 0.5 * i) + i * 2.0) * s.y * 0.035))
		pts.append(Vector2(s.x, s.y))
		pts.append(Vector2(0, s.y))
		draw_colored_polygon(pts, HILLS[i])
