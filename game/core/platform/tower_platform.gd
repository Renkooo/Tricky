class_name TowerPlatform
extends Node
## A tower's platform cells (docs/05 §1): static "Platform" body, crumble cells that can vanish
## one by one, and an optional see-saw (solid cells on one RigidBody2D hinged at the `pivot` cell).
## Cell state lives in `_cells` (map cell -> "solid" | "crumble"); collision is rebuilt from it.

signal crumbled(cell: Vector2i)

const SOLID := "solid"
const CRUMBLE := "crumble"

var static_body: StaticBody2D  ## "Platform": all cells, or (with a pivot) only the hinge cell's look
var seesaw: RigidBody2D  ## null unless the map has a pivot cell
var joint: PinJoint2D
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
	_clamp_seesaw()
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
			poly.offset = Vector2(sin(left * 90.0) * 2.0, 0.0)
			poly.color = PlatformBuilder.COLOR.lerp(Color.RED, 0.5 + 0.5 * sin(left * 24.0))


## A disabled Tower (countdown, round end) drops the plank and joint from the physics space; on
## re-enable the joint can come back without its bodies. Re-pin it then.
func _notification(what: int) -> void:
	if what == NOTIFICATION_ENABLED and joint != null and is_instance_valid(joint):
		_repin.call_deferred()


func _repin() -> void:
	joint.node_a = NodePath()
	joint.node_b = NodePath()
	joint.node_a = joint.get_path_to(static_body)
	joint.node_b = joint.get_path_to(seesaw)


func _build_seesaw(owner_node: Node2D) -> void:
	var pivot_px: Vector2 = Grid.map_cell_to_px(pivot_cell)
	seesaw = RigidBody2D.new()
	seesaw.name = "Seesaw"
	seesaw.position = pivot_px
	seesaw.mass = Tuning.platform_seesaw_mass
	seesaw.angular_damp = Tuning.platform_seesaw_angular_damp
	seesaw.can_sleep = false
	seesaw.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM  # empty plank rests level
	seesaw.center_of_mass = Vector2(0.0, Tuning.platform_seesaw_self_right_cells * Grid.CELL)  # below the hinge = self-righting
	owner_node.add_child(seesaw)
	joint = PinJoint2D.new()
	joint.position = pivot_px
	owner_node.add_child(joint)
	joint.node_a = joint.get_path_to(static_body)
	joint.node_b = joint.get_path_to(seesaw)
	var lim: float = deg_to_rad(Tuning.platform_seesaw_max_deg)
	joint.angular_limit_enabled = true
	joint.angular_limit_lower = -lim
	joint.angular_limit_upper = lim


## The joint's angular limit is soft in Godot physics (planks reached 65 deg), so hard-clamp the
## plank at +-seesaw_max_deg and stop it from turning further out.
func _clamp_seesaw() -> void:
	if seesaw == null:
		return
	var lim: float = deg_to_rad(Tuning.platform_seesaw_max_deg)
	var r: float = seesaw.rotation
	if absf(r) <= lim:
		return
	var rid: RID = seesaw.get_rid()
	var t := Transform2D(signf(r) * lim, seesaw.position)
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM, t)
	if signf(seesaw.angular_velocity) == signf(r):
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)


func _add_poly(cell: Vector2i, parent: Node2D) -> void:
	var poly := Polygon2D.new()
	poly.color = PlatformBuilder.COLOR
	var h: float = Grid.CELL * 0.5
	poly.polygon = PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	poly.position = Grid.map_cell_to_px(cell) - (seesaw.position if parent == seesaw else Vector2.ZERO)
	parent.add_child(poly)
	_polys[cell] = poly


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
