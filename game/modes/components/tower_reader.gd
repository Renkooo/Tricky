class_name TowerReader
extends RefCounted
## Read-only view of a Tower's settled pieces.
## ponytail: reads SettledPiece children; replace by a Tower.get_settled_pieces() once core offers it.


## Heights (cells above the platform, same unit as Tower.get_top_height_cells) of the top
## of every settled piece.
static func settled_tops(tower: Tower) -> Array[float]:
	var out: Array[float] = []
	for c in tower.get_children():
		if c is SettledPiece and not c.is_queued_for_deletion():
			out.append(-(c as SettledPiece).top_y() / Grid.CELL - 1.0)
	return out
