class_name FallingProxy
extends StaticBody2D
## Co-op: collision stand-in of a falling piece so teammates' kinematic pieces see it as an
## obstacle. Own layer only (mask 0): settled pieces and the platform ignore it.


func _init() -> void:
	collision_mask = 0


func set_cells(cells: Array[Vector2i]) -> void:
	for c in get_children():
		c.queue_free()
	for c in cells:
		var s := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2.ONE * Grid.CELL
		s.shape = r
		s.position = (Vector2(c) + Vector2(0.5, 0.5)) * Grid.CELL
		add_child(s)
