class_name WindExposure
extends RefCounted
## Wind shielding: which part of a piece does the wind actually hit? Built on a cell occupancy
## map (cell centres in tower-local px -> owner id), so it is cheap: O(cells * range).
## A cell is a "face" if no cell of the same piece lies directly upwind; a face is exposed if no
## other piece / platform cell lies within `range_cells` upwind in the same row.
## ponytail: cell centres are rounded to grid cells, so a piece tilted over ~45 deg may mis-shield
## a cell; pieces settle near axis-aligned. Upgrade path: PhysicsDirectSpaceState2D ray casts.

const PLATFORM_ID := -1  ## owner id of platform cells (settled piece ids are >= 0)
const NONE := -2  ## no owner (also the id used for the falling piece, which is not in the map)

var _occ: Dictionary = {}  ## Vector2i cell -> owner id


## Rebuild the map. `centers_by_id`: piece id -> PackedVector2Array of cell centres (tower-local px).
## `platform_centers`: centres of the platform's cells.
func rebuild(centers_by_id: Dictionary, platform_centers: PackedVector2Array) -> void:
	_occ.clear()
	for c in platform_centers:
		_occ[Grid.px_to_cell(c)] = PLATFORM_ID
	for id: int in centers_by_id:
		for c in centers_by_id[id] as PackedVector2Array:
			_occ[Grid.px_to_cell(c)] = id


## Exposure of one piece for wind blowing in `dir` (+1 = to the right). Returns
## {"exposure": 0..1 (share of face cells hit), "point": centroid of the hit cells (px)}.
func exposure(id: int, centers: PackedVector2Array, dir: int, range_cells: int) -> Dictionary:
	var faces: int = 0
	var hit: int = 0
	var sum := Vector2.ZERO
	var upwind := Vector2i(-dir, 0)
	for c in centers:
		var cell: Vector2i = Grid.px_to_cell(c)
		if int(_occ.get(cell + upwind, NONE)) == id:
			continue  # the piece's own cell shelters this one
		faces += 1
		if not _blocked(cell, upwind, id, range_cells):
			hit += 1
			sum += c
	if faces == 0 or hit == 0:
		return {"exposure": 0.0, "point": Vector2.ZERO}
	return {"exposure": float(hit) / faces, "point": sum / hit}


func _blocked(cell: Vector2i, upwind: Vector2i, id: int, range_cells: int) -> bool:
	for s in range(1, range_cells + 1):
		var owner: int = int(_occ.get(cell + upwind * s, NONE))
		if owner != NONE and owner != id:
			return true
	return false


## Cell centres of the platform body's rectangle shapes (tower-local px).
static func platform_centers(body: StaticBody2D) -> PackedVector2Array:
	var out := PackedVector2Array()
	for n in body.get_children():
		var cs := n as CollisionShape2D
		if cs == null or not (cs.shape is RectangleShape2D):
			continue
		var size: Vector2 = (cs.shape as RectangleShape2D).size
		for ix in int(roundf(size.x / Grid.CELL)):
			for iy in int(roundf(size.y / Grid.CELL)):
				out.append(cs.position - size * 0.5 + (Vector2(ix, iy) + Vector2(0.5, 0.5)) * Grid.CELL)
	return out
