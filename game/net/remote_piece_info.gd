class_name RemotePieceInfo
extends RefCounted
## What modes see of a settled piece of a remote tower (same `id` / `top_cells()` as SettledPiece).

var id: int = 0
var _top: float = 0.0


func _init(p_id: int, p_top: float) -> void:
	id = p_id
	_top = p_top


func top_cells() -> float:
	return _top
