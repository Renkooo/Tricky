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
var _cell_centers: PackedVector2Array = PackedVector2Array()  # local px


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
		_cell_centers.append(center)
		var shape := RectangleShape2D.new()
		shape.size = Vector2.ONE * Grid.CELL
		var cs := CollisionShape2D.new()
		cs.shape = shape
		cs.position = center
		add_child(cs)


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
	var h: float = Grid.CELL * 0.5
	for c in _cell_centers:
		for corner: Vector2 in [Vector2(-h, -h), Vector2(h, -h), Vector2(-h, h), Vector2(h, h)]:
			top = minf(top, (transform * (c + corner)).y)
	return top


## Top of the piece in cells above the platform's row 0 (same unit as Tower.get_top_height_cells).
func top_cells() -> float:
	return -top_y() / Grid.CELL - 1.0


func _draw() -> void:
	var col: Color = PieceDefs.color(kind) * _tint
	for c in _cell_centers:
		var r := Rect2(c - Vector2.ONE * Grid.CELL * 0.5, Vector2.ONE * Grid.CELL)
		draw_rect(r, col)
		draw_rect(r, col.darkened(0.4), false, 2.0)
