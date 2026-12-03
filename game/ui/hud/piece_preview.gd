class_name PiecePreview
extends Control
## Draws the next pieces (PieceDefs kinds) as small coloured cells in a row (or a column).

const SLOT_CELLS := 4  ## slot size per piece, in cells

var kinds: Array[int] = []
var cell_px: int = 12
var vertical: bool = false


## Redraws only when the list changed.
func set_kinds(k: Array[int]) -> void:
	if k != kinds:
		kinds = k
		var slot: int = SLOT_CELLS * cell_px
		custom_minimum_size = Vector2(slot, kinds.size() * slot) if vertical else Vector2(kinds.size() * slot, slot)
		queue_redraw()


func _draw() -> void:
	for i in kinds.size():
		var step := Vector2(0, SLOT_CELLS * cell_px) if vertical else Vector2(SLOT_CELLS * cell_px, 0)
		var origin: Vector2 = step * i
		for c in PieceDefs.cells(kinds[i], 0):
			draw_rect(Rect2(origin + Vector2(c) * cell_px, Vector2.ONE * (cell_px - 1)), PieceDefs.color(kinds[i]))
