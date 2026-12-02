class_name PieceProbe
extends RefCounted
## Overlap test of a piece's cells against physics bodies (platform + settled pieces).
## Cells are tested slightly shrunk (SKIN) so resting contact does not count as overlap.

const SKIN := 0.5
const _MASK := 1  # platform and settled pieces live on the default layer

static var _shape: RectangleShape2D


## True if any cell of a piece with top-left `origin` (global px) overlaps a body.
static func blocked(space: PhysicsDirectSpaceState2D, cells: Array[Vector2i], origin: Vector2) -> bool:
	if _shape == null:
		_shape = RectangleShape2D.new()
		_shape.size = Vector2.ONE * (Grid.CELL - 2.0 * SKIN)
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = _shape
	q.collision_mask = _MASK
	for c in cells:
		q.transform = Transform2D(0.0, origin + (Vector2(c) + Vector2(0.5, 0.5)) * Grid.CELL)
		if not space.intersect_shape(q, 1).is_empty():
			return true
	return false
