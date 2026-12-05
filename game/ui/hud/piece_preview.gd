class_name PiecePreview
extends Control
## Draws the next pieces (PieceDefs kinds) in equal-size slots, each piece centred by its real cell
## bounding box. The first piece is drawn large, the following ones smaller and dimmer.

const SLOT_CELLS := 4  ## slot edge in big cells (fits the longest piece)
const PAD := 4.0
const DIM_ALPHA := 0.6
const SMALL_RATIO := 0.7

var kinds: Array[int] = []
var cell_px: int = 20  ## cell size of the first piece
var vertical: bool = true


## Redraws only when the list changed.
func set_kinds(k: Array[int]) -> void:
	if k != kinds:
		kinds = k
		var slot: Vector2 = slot_size()
		custom_minimum_size = Vector2(slot.x, kinds.size() * slot.y) if vertical else Vector2(kinds.size() * slot.x, slot.y)
		queue_redraw()


func slot_size() -> Vector2:
	return Vector2.ONE * (SLOT_CELLS * cell_px + PAD * 2.0)


## Cell size for the i-th slot (first one big, the rest smaller).
func cell_for(i: int) -> float:
	return float(cell_px) if i == 0 else maxf(4.0, floorf(cell_px * SMALL_RATIO))


## Top-left offset (inside a slot of `slot`) that centres the piece's cell bounding box in the slot.
static func centered_origin(kind: int, rotation: int, cell: float, slot: Vector2) -> Vector2:
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-(1 << 20), -(1 << 20))
	for c in PieceDefs.cells(kind, rotation):
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	var size := Vector2(hi - lo + Vector2i.ONE) * cell
	return (slot - size) * 0.5 - Vector2(lo) * cell


func _draw() -> void:
	var slot: Vector2 = slot_size()
	for i in kinds.size():
		var slot_pos: Vector2 = (Vector2(0, slot.y) if vertical else Vector2(slot.x, 0)) * i
		draw_rect(Rect2(slot_pos + Vector2.ONE * 2.0, slot - Vector2.ONE * 4.0), Color(0, 0, 0, 0.28 if i == 0 else 0.15))
		var cell: float = cell_for(i)
		var origin: Vector2 = slot_pos + centered_origin(kinds[i], 0, cell, slot)
		var col: Color = PieceDefs.color(kinds[i])
		if i > 0:
			col.a = DIM_ALPHA
		for c in PieceDefs.cells(kinds[i], 0):
			draw_rect(Rect2(origin + Vector2(c) * cell, Vector2.ONE * (cell - 1.0)), col)
