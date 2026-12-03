class_name RemotePiece
extends Node2D
## Visual-only copy of a piece of another player's tower (no physics). Drawn like SettledPiece /
## ControlledPiece (placeholder rectangles, material tint). Origin = top-left of the piece box.

const OUTLINE_WIDTH := 2.0
const OUTLINE_DARKEN := 0.4

var kind: int = 0
var rot_index: int = 0
var variant: int = PieceDefs.Variant.NORMAL
var material_id: String = "wood"
var _tint: Color = Color.WHITE


func setup(p_kind: int, p_rot_index: int, tint: Color = Color.WHITE,
		p_variant: int = PieceDefs.Variant.NORMAL, p_material_id: String = "wood") -> void:
	kind = p_kind
	rot_index = p_rot_index
	variant = p_variant
	_tint = tint
	material_id = p_material_id
	if is_inside_tree():
		PieceSkin.apply(self, material_id)
	queue_redraw()


func _ready() -> void:
	PieceSkin.apply(self, material_id)


## Top of a settled piece in cells above the platform row 0 (same maths as SettledPiece.top_cells()).
static func top_cells(p_kind: int, p_rot_index: int, x: float, y: float, rot: float,
		p_variant: int = PieceDefs.Variant.NORMAL) -> float:
	var xf := Transform2D(rot, Vector2(x, y))
	if p_kind == PieceDefs.Kind.WHEEL:  # round: centre minus radius
		return -((xf * (Vector2.ONE * Grid.CELL)).y - Grid.CELL) / Grid.CELL - 1.0
	var half: float = Grid.CELL * 0.5
	var top: float = INF
	for c in PieceDefs.cells(p_kind, p_rot_index, p_variant):
		var center: Vector2 = (Vector2(c) + Vector2(0.5, 0.5)) * Grid.CELL
		for corner: Vector2 in [Vector2(-half, -half), Vector2(half, -half), Vector2(-half, half), Vector2(half, half)]:
			top = minf(top, (xf * (center + corner)).y)
	return -top / Grid.CELL - 1.0


func _draw() -> void:
	var col: Color = PieceDefs.color(kind) * _tint
	if kind == PieceDefs.Kind.WHEEL:
		var rad: float = PieceDefs.box_size(kind) * Grid.CELL * 0.5
		draw_circle(Vector2.ONE * rad, rad, col)
		if material == null:
			draw_arc(Vector2.ONE * rad, rad, 0.0, TAU, 32, col.darkened(OUTLINE_DARKEN), OUTLINE_WIDTH)
		draw_line(Vector2.ONE * rad, Vector2(rad * 2.0, rad), col.darkened(OUTLINE_DARKEN), OUTLINE_WIDTH)
		return
	for c in PieceDefs.cells(kind, rot_index, variant):
		var r := Rect2(Vector2(c) * Grid.CELL, Vector2.ONE * Grid.CELL)
		draw_rect(r, col)
		if material == null:
			draw_rect(r, col.darkened(OUTLINE_DARKEN), false, OUTLINE_WIDTH)
