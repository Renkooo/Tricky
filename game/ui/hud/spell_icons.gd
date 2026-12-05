class_name SpellIcons
extends RefCounted
## Procedurally drawn spell icons (original, no assets). `draw(ci, id, c, r)` paints into a CanvasItem
## inside the circle of radius `r` around `c`. Colours come from one table; unknown ids get a plain orb.

const INK := Color("3b2a1c")
const COLORS: Dictionary[String, Color] = {
	"anchor": Color("5aa0c8"), "scaffold": Color("c9a066"), "slow_time": Color("7fc7a0"),
	"glue": Color("e8d35a"), "shrink": Color("7fb2e8"), "ice": Color("a8e6ff"),
	"wind": Color("9cc4d8"), "earthquake": Color("b0793f"), "giant": Color("e8665d"),
	"darkness": Color("a592e0"), "mirror": Color("c9d6e8"), "lightning": Color("ffd35a"),
	"curse": Color("b06ad0"), "sab_bad_piece": Color("8ccf5a"), "sab_stone": Color("9a9a9a"),
	"sab_wheel": Color("d08a4a"), "sab_clock": Color("e8665d"),
}


static func color_of(id: String) -> Color:
	return COLORS.get(id, Color("cfc3a5"))


static func draw(ci: CanvasItem, id: String, c: Vector2, r: float) -> void:
	var col: Color = color_of(id)
	var w: float = maxf(2.0, r * 0.12)
	match id:
		"anchor":
			_ring(ci, c + Vector2(0, -0.7) * r, 0.2 * r, col, w)
			_line(ci, c + Vector2(0, -0.5) * r, c + Vector2(0, 0.75) * r, col, w)
			_line(ci, c + Vector2(-0.35, -0.25) * r, c + Vector2(0.35, -0.25) * r, col, w)
			ci.draw_arc(c + Vector2(0, 0.15) * r, 0.6 * r, 0.15, PI - 0.15, 16, col, w, true)
		"scaffold":
			for x: float in [-0.6, 0.6]:
				_line(ci, c + Vector2(x, -0.8) * r, c + Vector2(x, 0.8) * r, col, w)
			for y: float in [-0.8, 0.0, 0.8]:
				_line(ci, c + Vector2(-0.8, y) * r, c + Vector2(0.8, y) * r, col, w)
			_line(ci, c + Vector2(-0.6, 0.8) * r, c + Vector2(0.6, 0.0) * r, col, w * 0.7)
			_line(ci, c + Vector2(-0.6, 0.0) * r, c + Vector2(0.6, -0.8) * r, col, w * 0.7)
		"slow_time", "sab_clock":
			_disc(ci, c, 0.78 * r, col.darkened(0.2), INK, w * 0.8)
			_line(ci, c, c + Vector2(0, -0.5) * r, Color.WHITE, w)
			_line(ci, c, c + Vector2(0.35, 0.15) * r, Color.WHITE, w)
			if id == "sab_clock":
				_disc(ci, c + Vector2(-0.6, -0.7) * r, 0.2 * r, col, INK, w * 0.5)
				_disc(ci, c + Vector2(0.6, -0.7) * r, 0.2 * r, col, INK, w * 0.5)
		"glue":
			_poly(ci, [c + Vector2(0, -0.9) * r, c + Vector2(0.55, -0.1) * r, c + Vector2(0.6, 0.3) * r,
					c + Vector2(0.3, 0.75) * r, c + Vector2(-0.3, 0.75) * r, c + Vector2(-0.6, 0.3) * r,
					c + Vector2(-0.55, -0.1) * r], col)
			_line(ci, c + Vector2(-0.25, 0.1) * r, c + Vector2(-0.15, 0.4) * r, Color.WHITE, w * 0.8)
		"shrink", "giant":
			var big: bool = id == "giant"
			_poly(ci, _rect(c, (0.7 if big else 0.36) * r), col)
			for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var inner: float = 0.5 if big else 0.8
				var outer: float = 0.85 if big else 0.5
				_line(ci, c + d * inner * r * 0.75, c + d * outer * r * 0.75, col.lightened(0.3), w * 0.8)
		"ice":
			for i in 3:
				var d := Vector2.from_angle(i * PI / 3.0) * 0.85 * r
				_line(ci, c - d, c + d, col, w)
			_ring(ci, c, 0.25 * r, Color.WHITE, w * 0.6)
		"wind":
			for i in 3:
				var y: float = (-0.5 + i * 0.5) * r
				var pts := PackedVector2Array()
				for k in 13:
					pts.append(c + Vector2((-0.85 + k * 0.1417) * r, y + sin(k * 0.9 + i) * 0.14 * r))
				ci.draw_polyline(pts, INK, w + 3.0, true)
				ci.draw_polyline(pts, col, w, true)
		"earthquake":
			_line(ci, c + Vector2(-0.9, 0.55) * r, c + Vector2(0.9, 0.55) * r, col.darkened(0.3), w * 1.4)
			var crack := PackedVector2Array([c + Vector2(-0.1, -0.85) * r, c + Vector2(-0.3, -0.3) * r,
					c + Vector2(0.15, -0.05) * r, c + Vector2(-0.1, 0.55) * r])
			ci.draw_polyline(crack, INK, w + 3.0, true)
			ci.draw_polyline(crack, col.lightened(0.2), w, true)
		"darkness":
			var moon: Array = []
			for k in 13:  # outer arc through the left, inner arc back (crescent opening to the right)
				moon.append(c + Vector2.from_angle(0.93 + k * (TAU - 1.86) / 12.0) * 0.85 * r)
			for k in range(1, 12):  # skip the shared tips (duplicate points break triangulation)
				moon.append(c + Vector2(0.35, 0) * r + Vector2.from_angle(TAU - 1.34 - k * (TAU - 2.68) / 12.0) * 0.7 * r)
			_poly(ci, moon, col)
		"mirror":
			_poly(ci, [c + Vector2(-0.15, -0.7) * r, c + Vector2(-0.8, 0.7) * r, c + Vector2(-0.15, 0.7) * r], col)
			_poly(ci, [c + Vector2(0.15, -0.7) * r, c + Vector2(0.8, 0.7) * r, c + Vector2(0.15, 0.7) * r], col.darkened(0.25))
			ci.draw_dashed_line(c + Vector2(0, -0.9) * r, c + Vector2(0, 0.9) * r, INK, w * 0.7, w)
		"lightning":
			_poly(ci, [c + Vector2(0.2, -0.95) * r, c + Vector2(-0.55, 0.1) * r, c + Vector2(-0.05, 0.1) * r,
					c + Vector2(-0.25, 0.95) * r, c + Vector2(0.6, -0.15) * r, c + Vector2(0.1, -0.15) * r], col)
		"curse":
			_disc(ci, c + Vector2(0, -0.1) * r, 0.65 * r, col, INK, w * 0.7)
			_poly(ci, _rect(c + Vector2(0, 0.62) * r, 0.28 * r), col)
			_disc(ci, c + Vector2(-0.25, -0.1) * r, 0.17 * r, INK, INK, 1.0)
			_disc(ci, c + Vector2(0.25, -0.1) * r, 0.17 * r, INK, INK, 1.0)
		"sab_bad_piece":
			var s: float = 0.5 * r
			for o: Vector2 in [Vector2(0, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(0, 0)]:
				_poly(ci, _rect(c + o * s + Vector2(0, s * 0.5), s * 0.5), col)
			_line(ci, c + Vector2(-0.7, -0.7) * r, c + Vector2(0.7, 0.7) * r, Color("e8665d"), w)
		"sab_stone":
			_poly(ci, [c + Vector2(-0.8, 0.5) * r, c + Vector2(-0.6, -0.4) * r, c + Vector2(-0.1, -0.8) * r,
					c + Vector2(0.55, -0.5) * r, c + Vector2(0.85, 0.2) * r, c + Vector2(0.5, 0.7) * r], col)
			_line(ci, c + Vector2(-0.3, -0.3) * r, c + Vector2(0.1, 0.2) * r, col.darkened(0.4), w * 0.7)
		"sab_wheel":
			for i in 3:
				var d := Vector2.from_angle(i * PI / 3.0) * 0.8 * r
				_line(ci, c - d, c + d, col, w * 0.8)
			_ring(ci, c, 0.8 * r, col, w)
			_disc(ci, c, 0.18 * r, col, INK, 1.0)
		_:
			_disc(ci, c, 0.7 * r, col, INK, w * 0.6)


static func _rect(c: Vector2, h: float) -> Array:
	return [c + Vector2(-h, -h), c + Vector2(h, -h), c + Vector2(h, h), c + Vector2(-h, h)]


static func _poly(ci: CanvasItem, pts: Array, col: Color) -> void:
	var p := PackedVector2Array(pts)
	ci.draw_colored_polygon(p, col)
	p.append(p[0])
	ci.draw_polyline(p, INK, 2.0, true)


static func _line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float) -> void:
	ci.draw_line(a, b, INK, w + 3.0, true)
	ci.draw_line(a, b, col, w, true)


static func _ring(ci: CanvasItem, c: Vector2, rad: float, col: Color, w: float) -> void:
	ci.draw_arc(c, rad, 0.0, TAU, 24, INK, w + 3.0, true)
	ci.draw_arc(c, rad, 0.0, TAU, 24, col, w, true)


static func _disc(ci: CanvasItem, c: Vector2, rad: float, fill: Color, edge: Color, w: float) -> void:
	ci.draw_circle(c, rad, fill)
	ci.draw_arc(c, rad, 0.0, TAU, 24, edge, w, true)
