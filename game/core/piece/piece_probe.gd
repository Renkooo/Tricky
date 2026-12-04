class_name PieceProbe
extends RefCounted
## Overlap test of a piece's cells against physics bodies (platform + settled pieces).
## Cells are tested slightly shrunk (Tuning.piece_probe_skin) so resting contact does not count.

const _MASK := 1  # platform and settled pieces live on the default layer (co-op: teammates' FallingProxy on layers 2+)
const _MAX_CONTACTS := 8


## True if any cell of a piece with top-left `origin` (global px) overlaps a body. `graze` px are
## cut off both sides of every cell, so an overlap narrower than that is ignored.
static func blocked(space: PhysicsDirectSpaceState2D, cells: Array[Vector2i], origin: Vector2,
		graze: float = 0.0, mask: int = _MASK) -> bool:
	var q: PhysicsShapeQueryParameters2D = _query(graze, mask)
	for c in cells:
		q.transform = _cell_xf(c, origin)
		if not space.intersect_shape(q, 1).is_empty():
			return true
	return false


## Deepest penetration (px) of any cell into a body; 0 if not blocked. Used to tell whether a
## move makes an existing overlap worse (a tilted tower can already overlap the falling piece).
static func depth(space: PhysicsDirectSpaceState2D, cells: Array[Vector2i], origin: Vector2,
		mask: int = _MASK) -> float:
	var q: PhysicsShapeQueryParameters2D = _query(0.0, mask)
	var deepest: float = 0.0
	var any: bool = false
	for c in cells:
		q.transform = _cell_xf(c, origin)
		if space.intersect_shape(q, 1).is_empty():
			continue
		any = true
		var pts: PackedVector2Array = space.collide_shape(q, _MAX_CONTACTS)
		for i in range(0, pts.size() - 1, 2):
			deepest = maxf(deepest, pts[i].distance_to(pts[i + 1]))
	return maxf(deepest, 0.001) if any else 0.0


static func _query(graze: float, mask: int) -> PhysicsShapeQueryParameters2D:
	var side: float = Grid.CELL - 2.0 * Tuning.piece_probe_skin
	var shape := RectangleShape2D.new()
	shape.size = Vector2(side - 2.0 * graze, side)
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.collision_mask = mask
	return q


static func _cell_xf(c: Vector2i, origin: Vector2) -> Transform2D:
	return Transform2D(0.0, origin + (Vector2(c) + Vector2(0.5, 0.5)) * Grid.CELL)



## First body a piece at `origin` touches when pushed a few px (skin + sweep step + 2) along `dir` (-1 / 1):
## {"body": Object, "point": Vector2 (global px, the leading edge of the touching cell)}; {} = none.
static func side_hit(space: PhysicsDirectSpaceState2D, cells: Array[Vector2i], origin: Vector2,
		dir: float, mask: int = _MASK) -> Dictionary:
	var q: PhysicsShapeQueryParameters2D = _query(0.0, mask)
	var push := Vector2(dir * (Tuning.piece_probe_skin + Tuning.piece_sweep_step + 2.0), 0.0)
	for c in cells:
		q.transform = _cell_xf(c, origin + push)
		var hits: Array[Dictionary] = space.intersect_shape(q, 1)
		if not hits.is_empty():
			var center: Vector2 = q.transform.origin - push
			return {"body": hits[0]["collider"], "point": center + Vector2(dir * Grid.CELL * 0.5, 0.0)}
	return {}


## True if any cell overlaps a body when the piece is placed with the full transform `xf`
## (global; maps local piece px, origin = bounding-box top-left, to global px). For tilted poses.
static func blocked_xf(space: PhysicsDirectSpaceState2D, cells: Array[Vector2i], xf: Transform2D,
		mask: int = _MASK) -> bool:
	var q: PhysicsShapeQueryParameters2D = _query(0.0, mask)
	for c in cells:
		q.transform = Transform2D(xf.get_rotation(), xf * ((Vector2(c) + Vector2(0.5, 0.5)) * Grid.CELL))
		if not space.intersect_shape(q, 1).is_empty():
			return true
	return false
