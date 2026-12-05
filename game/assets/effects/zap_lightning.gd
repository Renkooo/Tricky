class_name ZapLightning
extends Node2D
## Visual only: jagged cyan/white lightning crackling over the cells of a piece the laser zaps
## (Puzzle). A separate node in the tower's space, so it keeps playing after the piece is freed.
## Procedural (_draw, additive blend), bolts re-randomised every FLICKER_S. Frees itself.

const DURATION := 0.5
const FLICKER_S := 0.06
const SEGMENTS := 6
const JITTER_PX := 9.0
const CELL_HALF := Grid.CELL * 0.5

var _centers: PackedVector2Array = PackedVector2Array()
var _bolts: Array[PackedVector2Array] = []
var _t: float = 0.0
var _next_flicker: float = 0.0
var _rng := RandomNumberGenerator.new()


## Spawns the effect in `parent` space on the given cell centres (parent px). Returns the node.
static func play(parent: Node, centers: PackedVector2Array) -> ZapLightning:
	var fx := ZapLightning.new()
	fx.setup(centers)
	parent.add_child(fx)
	return fx


## Effect on a settled piece (anything with `cell_centers_px()` and a parent); once per piece.
static func play_on_piece(piece: Node) -> ZapLightning:
	if piece == null or piece.get_parent() == null or piece.has_meta(&"zap_fx") or not piece.has_method("cell_centers_px"):
		return null
	piece.set_meta(&"zap_fx", true)
	return play(piece.get_parent(), piece.cell_centers_px())


func setup(centers: PackedVector2Array) -> void:
	_centers = centers
	z_index = 6
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	_rng.randomize()
	_rebuild()


func _process(delta: float) -> void:
	_t += delta
	if _t >= DURATION:
		queue_free()
		return
	if _t >= _next_flicker:
		_next_flicker = _t + FLICKER_S
		_rebuild()


func _rebuild() -> void:
	_bolts.clear()
	for i in _centers.size():
		for k in 2:  # two bolts per cell: across the cell, random corners
			_bolts.append(_bolt(_centers[i] + _edge_point(), _centers[i] + _edge_point()))
		if i + 1 < _centers.size():  # arcs between neighbouring cells
			_bolts.append(_bolt(_centers[i], _centers[i + 1]))
	queue_redraw()


func _edge_point() -> Vector2:
	return Vector2(_rng.randf_range(-CELL_HALF, CELL_HALF), _rng.randf_range(-CELL_HALF, CELL_HALF))


func _bolt(a: Vector2, b: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array([a])
	var normal: Vector2 = (b - a).orthogonal().normalized()
	for s in range(1, SEGMENTS):
		var f: float = float(s) / SEGMENTS
		pts.append(a.lerp(b, f) + normal * _rng.randf_range(-JITTER_PX, JITTER_PX))
	pts.append(b)
	return pts


func _draw() -> void:
	var fade: float = clampf(1.0 - _t / DURATION, 0.0, 1.0)
	var flash: float = 0.6 + 0.4 * _rng.randf()
	for pts: PackedVector2Array in _bolts:
		draw_polyline(pts, Color(0.2, 0.7, 1.0, 0.25 * fade * flash), 8.0)  # glow
		draw_polyline(pts, Color(0.5, 0.95, 1.0, 0.8 * fade * flash), 3.0)
		draw_polyline(pts, Color(1, 1, 1, fade), 1.5)
