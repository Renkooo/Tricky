class_name PiecePreview
extends Control
## Draws the next pieces (PieceDefs kinds) as small coloured cells, stacked vertically.

const CELL_PX := 14
const SLOT_CELLS := 4  ## vertical slot per piece

var kinds: Array[int] = []


## Redraws only when the list changed.
func set_kinds(k: Array[int]) -> void:
	if k != kinds:
		kinds = k
		custom_minimum_size = Vector2(SLOT_CELLS * CELL_PX, kinds.size() * SLOT_CELLS * CELL_PX)
		queue_redraw()


func _draw() -> void:
	for i in kinds.size():
		var origin := Vector2(0.0, i * SLOT_CELLS * CELL_PX)
		for c in PieceDefs.cells(kinds[i], 0):
			draw_rect(Rect2(origin + Vector2(c) * CELL_PX, Vector2.ONE * (CELL_PX - 1)), PieceDefs.color(kinds[i]))
