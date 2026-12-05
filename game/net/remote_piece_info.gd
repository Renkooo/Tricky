class_name RemotePieceInfo
extends RefCounted
## What modes see of a settled piece of a remote tower (same `id` / `top_cells()` /
## `cell_centers_px()` as SettledPiece, so LaserWatcher treats both alike).

var id: int = 0
var _top: float = 0.0
var _centers: PackedVector2Array = PackedVector2Array()  ## empty = geometry unknown (reported only)


func _init(p_id: int, p_top: float, p_centers: PackedVector2Array = PackedVector2Array()) -> void:
	id = p_id
	_top = p_top
	_centers = p_centers


func top_cells() -> float:
	return _top


## Cell centres in tower pixel space (same maths as SettledPiece.cell_centers_px()).
func cell_centers_px() -> PackedVector2Array:
	return _centers


## Builds an info from a snapshot piece entry {x, y, rot, kind, rot_index, variant, top}.
static func from_snapshot(p_id: int, e: Dictionary) -> RemotePieceInfo:
	var xf := Transform2D(e.get("rot", 0.0), Vector2(e.get("x", 0.0), e.get("y", 0.0)))
	var centers := PackedVector2Array()
	for c in PieceDefs.cells(e.get("kind", 0), e.get("rot_index", 0), e.get("variant", 0)):
		centers.append(xf * ((Vector2(c) + Vector2(0.5, 0.5)) * Grid.CELL))
	return RemotePieceInfo.new(p_id, e.top, centers)
