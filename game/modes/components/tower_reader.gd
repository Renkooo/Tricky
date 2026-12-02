class_name TowerReader
extends RefCounted
## Read-only view of a Tower's settled pieces (via Tower.get_settled_pieces()).


## Heights (cells above the platform, same unit as Tower.get_top_height_cells) of the top
## of every settled piece.
static func settled_tops(tower: Tower) -> Array[float]:
	var out: Array[float] = []
	for p in tower.get_settled_pieces():
		out.append(p.top_cells())
	return out
