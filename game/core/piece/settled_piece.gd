class_name SettledPiece
extends RigidBody2D
## A landed piece: a RigidBody2D with one 32x32 shape per cell. Origin = top-left of the
## piece's bounding box, same as ControlledPiece.

var id: int = 0
var kind: int = 0
var rot_index: int = 0  ## rotation index of the cells at landing (networking draws remote copies)
var variant: int = PieceDefs.Variant.NORMAL
var material_id: String = "wood"

var _tint: Color = Color.WHITE
var _cell_centers: PackedVector2Array = PackedVector2Array()  # local px (scaled by _scale)
var _base_centers: PackedVector2Array = PackedVector2Array()
var _shapes: Array[CollisionShape2D] = []
var _scale: float = 1.0  ## chaos growth factor (set_scale_factor)


## Configure before adding to the tree. `xform` is the controlled piece's transform
## (same parent space); `velocity` the speed it had when it landed.
func setup(p_id: int, p_kind: int, p_rot_index: int, rules: RuleSet, xform: Transform2D,
		velocity: Vector2, p_material_id: String = "wood", p_variant: int = PieceDefs.Variant.NORMAL) -> void:
	id = p_id
	kind = p_kind
	rot_index = p_rot_index
	variant = p_variant
	transform = xform
	linear_velocity = velocity
	angular_damp = rules.angular_damp
	can_sleep = true
	material_id = p_material_id
	physics_material_override = build_material(rules, material_id)
	mass = MaterialDB.mass(material_id, PieceDefs.cells(kind, p_rot_index, variant).size())
	_tint = MaterialDB.tint(material_id)
	for c in PieceDefs.cells(kind, p_rot_index, variant):
		var center: Vector2 = (Vector2(c) + Vector2(0.5, 0.5)) * Grid.CELL
		_base_centers.append(center)
		if kind != PieceDefs.Kind.WHEEL:
			_add_shape(RectangleShape2D.new())
	if kind == PieceDefs.Kind.WHEEL:  # round: one circle over the 2x2 box
		_add_shape(CircleShape2D.new())
	_cell_centers = _base_centers.duplicate()
	set_scale_factor(1.0)


func _ready() -> void:
	PieceSkin.apply(self, material_id)


func _add_shape(shape: Shape2D) -> void:
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	_shapes.append(cs)


## Chaos growth: scales collision and drawing about the piece centroid (1.0 = normal).
func set_scale_factor(f: float) -> void:
	_scale = f
	var centroid := Vector2.ZERO
	for c in _base_centers:
		centroid += c
	centroid /= _base_centers.size()
	for i in _base_centers.size():
		_cell_centers[i] = centroid + (_base_centers[i] - centroid) * f
	if kind == PieceDefs.Kind.WHEEL:
		_shapes[0].position = centroid
		(_shapes[0].shape as CircleShape2D).radius = PieceDefs.box_size(kind) * Grid.CELL * 0.5 * f
	else:
		for i in _shapes.size():
			_shapes[i].position = _cell_centers[i]
			(_shapes[i].shape as RectangleShape2D).size = Vector2.ONE * Grid.CELL * f
	queue_redraw()


## Swap material (chaos); keeps mass.
func swap_material(id: String, rules: RuleSet) -> void:
	material_id = id
	physics_material_override = build_material(rules, id)
	_tint = MaterialDB.tint(id)
	PieceSkin.apply(self, id)
	queue_redraw()


## The single place where piece physics materials are built.
static func build_material(rules: RuleSet, p_material_id: String = "wood") -> PhysicsMaterial:
	return MaterialDB.physics_material(p_material_id, rules)


## Center of mass in parent space (all cells weigh the same).
func center_px() -> Vector2:
	var sum := Vector2.ZERO
	for c in _cell_centers:
		sum += c
	return transform * (sum / _cell_centers.size())


## Cell centres in parent space (px).
func cell_centers_px() -> PackedVector2Array:
	return transform * _cell_centers


## Highest point (smallest y, parent space) of any cell corner.
func top_y() -> float:
	var top: float = INF
	var h: float = Grid.CELL * 0.5 * _scale
	if kind == PieceDefs.Kind.WHEEL:  # round: centre minus radius
		return center_px().y - PieceDefs.box_size(kind) * Grid.CELL * 0.5 * _scale
	for c in _cell_centers:
		for corner: Vector2 in [Vector2(-h, -h), Vector2(h, -h), Vector2(-h, h), Vector2(h, h)]:
			top = minf(top, (transform * (c + corner)).y)
	return top


## Top of the piece in cells above the platform's row 0 (same unit as Tower.get_top_height_cells).
func top_cells() -> float:
	return -top_y() / Grid.CELL - 1.0


func _draw() -> void:
	var col: Color = PieceDefs.color(kind) * _tint
	if kind == PieceDefs.Kind.WHEEL:
		var ctr: Vector2 = (_cell_centers[0] + _cell_centers[3]) * 0.5
		var rad: float = PieceDefs.box_size(kind) * Grid.CELL * 0.5 * _scale
		draw_circle(ctr, rad, col)
		if material == null:
			draw_arc(ctr, rad, 0.0, TAU, 32, col.darkened(0.4), 2.0)
		draw_line(ctr, ctr + Vector2(rad, 0.0), col.darkened(0.4), 2.0)  # spoke shows the roll
		return
	for c in _cell_centers:
		var r := Rect2(c - Vector2.ONE * Grid.CELL * 0.5 * _scale, Vector2.ONE * Grid.CELL * _scale)
		draw_rect(r, col)
		if material == null:
			draw_rect(r, col.darkened(0.4), false, 2.0)
