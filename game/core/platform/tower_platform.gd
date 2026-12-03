class_name TowerPlatform
extends Node
## A tower's platform cells (docs/05 §1): static "Platform" body, crumble cells that can vanish
## one by one, and an optional see-saw (solid cells on one kinematic plank turning about the `pivot` cell; angle follows the load torque).
## Cell state lives in `_cells` (map cell -> "solid" | "crumble"); collision is rebuilt from it.

signal crumbled(cell: Vector2i)

const SOLID := "solid"
const CRUMBLE := "crumble"

var static_body: StaticBody2D  ## "Platform": all cells, or (with a pivot) only the hinge cell's look
var seesaw: AnimatableBody2D  ## kinematic plank, null unless the map has a pivot cell
var pivot_cell: Vector2i = Vector2i(-1, -1)

var _cells: Dictionary = {}  # Vector2i -> String
var _polys: Dictionary = {}  # Vector2i -> Polygon2D
var _order: Array[Vector2i] = []  ## crumble cells that have not started crumbling, next first
var _warning: Array[Dictionary] = []  ## {cell, left}


## Builds the nodes as children of `owner_node` (a Tower, before pieces exist).
func build(owner_node: Node2D, map: Dictionary) -> void:
	owner_node.add_child(self)
	static_body = StaticBody2D.new()
	static_body.name = "Platform"
	owner_node.add_child(static_body)
	var has_pivot: bool = false
	for cell: Dictionary in map.get("platform", []):
		var c := Vector2i(int(cell["x"]), int(cell["y"]))
		var type: String = String(cell.get("type", SOLID))
		if type == "pivot":
			pivot_cell = c
			has_pivot = true
		else:
			_cells[c] = type
	if has_pivot:
		_build_seesaw(owner_node)
	_order = crumble_order(_cells)
	var holder: Node2D = seesaw if seesaw != null else static_body
	for c: Vector2i in _cells:
		_add_poly(c, holder)
	if has_pivot:
		_add_poly(pivot_cell, static_body)
	_rebuild_collision()


## Crumble cells in the order they fall: outermost first, alternating left / right.
static func crumble_order(cells: Dictionary) -> Array[Vector2i]:
	var lo: int = 1000000
	var hi: int = -1000000
	for c: Vector2i in cells:
		lo = mini(lo, c.x)
		hi = maxi(hi, c.x)
	var mid: float = (lo + hi) * 0.5
	var left: Array[Vector2i] = []
	var right: Array[Vector2i] = []
	for c: Vector2i in cells:
		if cells[c] == CRUMBLE:
			(left if float(c.x) < mid else right).append(c)
	var outer := func(a: Vector2i, b: Vector2i) -> bool:
		var da: float = absf(a.x - mid)
		var db: float = absf(b.x - mid)
		return da > db or (da == db and a.y < b.y)
	left.sort_custom(outer)
	right.sort_custom(outer)
	var out: Array[Vector2i] = []
	for i in maxi(left.size(), right.size()):
		if i < left.size():
			out.append(left[i])
		if i < right.size():
			out.append(right[i])
	return out


## Starts crumbling the next cell (warning, then it vanishes). False if none is left.
func crumble_next() -> bool:
	if _order.is_empty():
		return false
	_warning.append({"cell": _order.pop_front(), "left": Tuning.platform_crumble_warning})
	return true


## Crumble cells that have not started crumbling yet.
func cells_left() -> int:
	return _order.size()


## Map cells currently in their warning (shaking, about to vanish).
func warning_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for w in _warning:
		out.append(w["cell"])
	return out


## See-saw angle in radians (0 without a pivot).
func angle() -> float:
	return seesaw.rotation if seesaw != null else 0.0


func _physics_process(delta: float) -> void:
	_step_seesaw(delta)
	for i in range(_warning.size() - 1, -1, -1):
		var w: Dictionary = _warning[i]
		var cell: Vector2i = w["cell"]
		var left: float = float(w["left"]) - delta
		w["left"] = left
		var poly: Polygon2D = _polys[cell]
		if left <= 0.0:
			_warning.remove_at(i)
			_cells.erase(cell)
			_polys.erase(cell)
			poly.queue_free()
			_rebuild_collision()
			crumbled.emit(cell)
		else:  # shake + flash
			poly.position = Vector2(sin(left * 90.0) * 2.0, 0.0)
			poly.color = _base_color(1).lerp(Color.RED, 0.5 + 0.5 * sin(left * 24.0))


func _build_seesaw(owner_node: Node2D) -> void:
	seesaw = AnimatableBody2D.new()  # a rigid plank sank under a tall stack; kinematic = stable, friction still carries pieces
	seesaw.name = "Seesaw"
	seesaw.position = Grid.map_cell_to_px(pivot_cell)
	owner_node.add_child(seesaw)


## Plank angle eases towards (load moment about the hinge) * deg_per_load, clamped to +-max_deg.
## Offsets are measured in the plank's own frame, so a leaning tall stack does not feed back into the tilt.
## Moment = sum of piece mass * horizontal offset in cells, for pieces resting above the plank.
func _step_seesaw(delta: float) -> void:
	if seesaw == null:
		return
	var moment: float = 0.0
	for p: Node in get_parent().get_children():
		if p is SettledPiece and not p.is_queued_for_deletion():
			var c: Vector2 = (p as SettledPiece).center_px()
			if c.y < seesaw.position.y:
				moment += (p as SettledPiece).mass * (c - seesaw.position).rotated(-seesaw.rotation).x / Grid.CELL
	var lim: float = deg_to_rad(Tuning.platform_seesaw_max_deg)
	var target: float = clampf(deg_to_rad(moment * Tuning.platform_seesaw_deg_per_load), -lim, lim)
	var r: float = seesaw.rotation
	r += clampf((target - r) * (1.0 - exp(-Tuning.platform_seesaw_follow_rate * delta)),
			-deg_to_rad(Tuning.platform_seesaw_max_speed_deg) * delta,
			deg_to_rad(Tuning.platform_seesaw_max_speed_deg) * delta)
	seesaw.rotation = r


## Painted cell (visuals only): `platform_paint` shader (stone / sandstone cracks / plank wood) + a grass cap on exposed tops.
## The polygon sits in the holder's own space, so the pattern joins across cells and turns with the see-saw plank.
func _add_poly(cell: Vector2i, parent: Node2D) -> void:
	var on_plank: bool = parent == seesaw
	var kind: int = 2 if on_plank else (1 if _cells.get(cell, SOLID) == CRUMBLE else 0)
	var exposed: bool = not _cells.has(cell + Vector2i(0, 1)) and not (cell == pivot_cell)
	_polys[cell] = paint_cell(cell, kind, seesaw.position if on_plank else Vector2.ZERO, exposed, parent)


## Shared with RemoteTowerView: one painted cell polygon (+ grass cap) added to `parent`.
static func paint_cell(cell: Vector2i, kind: int, origin: Vector2, exposed: bool, parent: Node2D) -> Polygon2D:
	var poly := Polygon2D.new()
	poly.color = _base_color(kind)
	var h: float = Grid.CELL * 0.5
	var c: Vector2 = Grid.map_cell_to_px(cell) - origin
	poly.polygon = PackedVector2Array([c + Vector2(-h, -h), c + Vector2(h, -h), c + Vector2(h, h), c + Vector2(-h, h)])
	poly.material = _material(kind)
	parent.add_child(poly)
	if exposed:
		var cap := Polygon2D.new()
		cap.color = Color("86ab5c") if kind != 2 else Color("a9835a")
		var pts := PackedVector2Array()
		for i in 9:
			pts.append(c + Vector2(-h + i * 4.0, -h - 1.0))
		for i in range(8, -1, -1):
			pts.append(c + Vector2(-h + i * 4.0, -h + 5.0 + 2.5 * sin(float(cell.x * 9 + i) * 1.7)))
		cap.polygon = pts
		poly.add_child(cap)
	return poly


static var _mats: Dictionary = {}


static func _material(kind: int) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/platform_paint.gdshader")
		m.set_shader_parameter("kind", kind)
		_mats[kind] = m
	return _mats[kind]


static func _base_color(kind: int) -> Color:
	return [PlatformBuilder.COLOR, Color("c2a07c"), Color("a1764f")][kind]


## One collision rectangle per horizontal run of present cells.
func _rebuild_collision() -> void:
	var body: Node2D = seesaw if seesaw != null else static_body
	for n in body.get_children():
		if n is CollisionShape2D:
			body.remove_child(n)
			n.queue_free()
	var cells: Array[Vector2i] = []
	cells.assign(_cells.keys())
	var origin: Vector2 = seesaw.position if seesaw != null else Vector2.ZERO
	for rect in PlatformBuilder.runs_of(cells):
		var size := Vector2(rect.size * Grid.CELL)
		var center: Vector2 = (Grid.map_cell_to_px(rect.position)
				+ Grid.map_cell_to_px(rect.position + Vector2i(rect.size.x - 1, 0))) * 0.5 - origin
		var shape := RectangleShape2D.new()
		shape.size = size
		var cs := CollisionShape2D.new()
		cs.shape = shape
		cs.position = center
		body.add_child(cs)
