class_name CharacterDrawer
extends RefCounted
## Base of the procedural character drawers (one drawer.gd per character folder). Subclasses override
## `_body()` and draw with the helpers; coordinates are px, feet at (0, 0), up is -y, facing right.
## `pal` = character.json palette (main/second/skin/extra), `accent` = the player's colour.

const INK := Color(0.24, 0.17, 0.14, 0.9)

var pal: Dictionary = {}
var accent: Color = Color.WHITE
var v: CanvasItem
var p: Dictionary = {}


func setup(palette: Dictionary, color: Color) -> void:
	pal = palette
	accent = color


func draw_character(canvas: CanvasItem, pose: Dictionary) -> void:
	v = canvas
	p = pose
	_body()


func _body() -> void:
	pass


func ell(c: Vector2, rx: float, ry: float, col: Color, rot: float = 0.0, line: bool = true) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a: float = TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	v.draw_colored_polygon(pts, col)
	if line:
		pts.append(pts[0])
		v.draw_polyline(pts, INK, 1.6, true)


func poly(pts: PackedVector2Array, col: Color, line: bool = true) -> void:
	v.draw_colored_polygon(pts, col)
	if line:
		var closed: PackedVector2Array = pts.duplicate()
		closed.append(pts[0])
		v.draw_polyline(closed, INK, 1.6, true)


func limb(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	v.draw_line(a, b, INK, w + 2.6, true)
	v.draw_circle(a, (w + 2.6) * 0.5, INK)
	v.draw_circle(b, (w + 2.6) * 0.5, INK)
	v.draw_line(a, b, col, w, true)
	v.draw_circle(a, w * 0.5, col)
	v.draw_circle(b, w * 0.5, col)


func eye(c: Vector2, r: float) -> void:
	var open: float = 1.0 - float(p.blink) * 0.92
	ell(c, r, r * 1.25 * open, Color(0.16, 0.11, 0.12), 0.0, false)
	if open > 0.4:
		v.draw_circle(c + Vector2(-r * 0.3, -r * 0.4), r * 0.35, Color(1, 1, 1, 0.9))


func cheek(c: Vector2, r: float = 3.0) -> void:
	ell(c, r, r * 0.65, Color(1.0, 0.55, 0.5, 0.45), 0.0, false)


func smile(c: Vector2, w: float) -> void:
	if float(p.slump) > 0.5:  # frown
		v.draw_arc(c + Vector2(0, w * 0.8), w, PI + 0.3, TAU - 0.3, 8, INK, 1.4, true)
	else:
		v.draw_arc(c, w, 0.2, PI - 0.2, 8, INK, 1.4, true)


func glow(c: Vector2, r: float, col: Color) -> void:
	for i in 4:
		var k: float = 1.0 - i / 4.0
		v.draw_circle(c, r * k, Color(col, 0.10 + 0.10 * (1.0 - k)))
	v.draw_circle(c, r * 0.22, Color(1, 1, 0.9, 0.95))


func star(canvas: CanvasItem, c: Vector2, size: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a: float = TAU * i / 8.0 - PI / 2.0
		pts.append(c + Vector2(cos(a), sin(a)) * (size if i % 2 == 0 else size * 0.3))
	canvas.draw_colored_polygon(pts, col)
