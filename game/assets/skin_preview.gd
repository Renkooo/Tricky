class_name SkinPreview
extends Control
## 2x2 block drawn with a block skin, for menus and the gallery (64x64 px).

var _piece: Color = Color.WHITE


func setup(skin_id: String, color: Color, piece_color: Color, material_id: String) -> void:
	_piece = piece_color
	custom_minimum_size = Vector2.ONE * Grid.CELL * 2.0
	material = Cosmetics.skin_material(skin_id, color, material_id)
	queue_redraw()


func _draw() -> void:
	for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		draw_rect(Rect2(Vector2(c) * Grid.CELL, Vector2.ONE * Grid.CELL), _piece)
