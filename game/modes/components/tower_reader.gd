class_name TowerReader
extends RefCounted
## Read-only view of a tower's settled pieces (Tower or RemoteTowerProxy: `get_settled_pieces()`).


## Heights (cells above the platform, same unit as Tower.get_top_height_cells) of the top
## of every settled piece.
static func settled_tops(tower: Object) -> Array[float]:
	var out: Array[float] = []
	var pieces: Array = tower.get_settled_pieces()
	for p: Object in pieces:
		out.append(p.top_cells())
	return out
