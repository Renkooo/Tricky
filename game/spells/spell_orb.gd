class_name SpellOrb
extends Node2D
## Visible pickup on one tower. The owner's falling piece claims it by cell overlap.

const LIGHT_COLOR := Color("ffe082")
const DARK_COLOR := Color("b39ddb")

var orb_id: int = 0
var kind: String = "light"
var radius: float = 18.0
var claimed: bool = false
var spell_id: String = ""  ## spell this orb grants; its icon is drawn
var origin: Vector2 = Vector2.ZERO
var age: float = 0.0
var min_x: float = -INF
var max_x: float = INF
var motion: Dictionary = OrbMotion.DEFAULTS


## Set position and appearance from the host's spawn message.
func setup(p_id: int, p_kind: String, p_pos: Vector2, p_radius: float, p_spell_id: String = "",
		p_motion: Dictionary = OrbMotion.DEFAULTS, p_min_x: float = -INF, p_max_x: float = INF) -> void:
	orb_id = p_id
	kind = p_kind
	position = p_pos
	origin = p_pos
	radius = p_radius
	spell_id = p_spell_id
	motion = p_motion
	min_x = p_min_x
	max_x = p_max_x
	queue_redraw()


## Advance the drift by `delta` seconds and move to the matching position.
func advance(delta: float) -> void:
	age += delta
	position = OrbMotion.position_at(origin, age, min_x, max_x, motion)


## True when any occupied cell of the falling piece intersects the orb circle.
func touches(piece: ControlledPiece) -> bool:
	if piece == null or claimed:
		return false
	var local: Vector2 = position - piece.position
	for c in PieceDefs.cells(piece.kind, piece.rot_index, piece.variant):
		var r := Rect2(Vector2(c) * Grid.CELL, Vector2.ONE * Grid.CELL)
		var closest: Vector2 = local.clamp(r.position, r.end)
		if local.distance_squared_to(closest) <= radius * radius:
			return true
	return false


func _draw() -> void:
	var col: Color = LIGHT_COLOR if kind == "light" else DARK_COLOR
	draw_circle(Vector2.ZERO, radius + 7.0, Color(col, 0.35))
	draw_circle(Vector2.ZERO, radius, col.darkened(0.55) if kind == "dark" else col.lightened(0.3))
	draw_arc(Vector2.ZERO, radius + 4.0, 0.0, TAU, 28, col.lightened(0.3), 3.0)
	if not spell_id.is_empty():
		SpellIcons.draw(self, spell_id, Vector2.ZERO, radius * 0.85)
