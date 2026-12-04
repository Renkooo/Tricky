class_name PieceMotion
extends RefCounted
## Pure movement decisions for ControlledPiece (all positions global px, y down). A target is
## "allowed" if it is free OR it overlaps no deeper than the current spot: a tilting tower may
## already overlap the falling piece, and that must never freeze the controls.

## True if the piece may stand at `origin` given the overlap `base_depth` it has now.
static func allowed(space: PhysicsDirectSpaceState2D, cells: Array[Vector2i], origin: Vector2,
		base_depth: float, mask: int = 1) -> bool:
	if not PieceProbe.blocked(space, cells, origin, 0.0, mask):
		return true
	return base_depth > 0.0 and PieceProbe.depth(space, cells, origin, mask) <= base_depth


## Offset (px) to move by when asked to shift `dx` horizontally. Tries tuck nudges (vertical
## wiggle) for the full move first; otherwise slides as far as possible towards `dx`
## (never going deeper into an overlap). ZERO = nothing possible.
static func move_offset(space: PhysicsDirectSpaceState2D, cells: Array[Vector2i], pos: Vector2,
		dx: float, mask: int = 1) -> Vector2:
	var base: float = PieceProbe.depth(space, cells, pos, mask)
	var nudge: float = 0.0
	while nudge <= Tuning.piece_tuck_max:
		for dy: float in [nudge, -nudge]:
			if allowed(space, cells, pos + Vector2(dx, dy), base, mask):
				return Vector2(dx, dy)
		nudge += Tuning.piece_tuck_step
	return Vector2(_sweep(space, cells, pos, dx, base, mask), 0.0)


# Furthest horizontal offset towards dx reachable in sweep_step increments without getting deeper.
static func _sweep(space: PhysicsDirectSpaceState2D, cells: Array[Vector2i], pos: Vector2,
		dx: float, base: float, mask: int) -> float:
	var dir: float = signf(dx)
	var reached: float = 0.0
	var depth_now: float = base
	while absf(reached) < absf(dx):
		var next: float = reached + dir * minf(Tuning.piece_sweep_step, absf(dx) - absf(reached))
		var target: Vector2 = pos + Vector2(next, 0.0)
		if not allowed(space, cells, target, depth_now, mask):
			break
		depth_now = PieceProbe.depth(space, cells, target, mask)
		reached = next
	return reached


## Blocked rotation (dir -1 / 1): the largest part-turn (radians, signed) the piece at global top-left
## `pos` can make about its cell centroid before it hits something; 0.0 = none. Mirrors a piece
## that swings into the tower and is released there.
static func partial_turn(space: PhysicsDirectSpaceState2D, cells: Array[Vector2i], pos: Vector2,
		dir: int, mask: int = 1) -> float:
	var pivot: Vector2 = centroid(cells)
	var best: float = 0.0
	for deg: float in [15.0, 30.0, 45.0, 60.0, 75.0]:
		var a: float = deg_to_rad(deg) * dir
		if PieceProbe.blocked_xf(space, cells, turned(pos, pivot, a), mask):
			break
		best = a
	return best


## Transform of a piece with top-left `pos` turned by `angle` about local point `pivot`.
static func turned(pos: Vector2, pivot: Vector2, angle: float) -> Transform2D:
	return Transform2D(angle, pos + pivot - pivot.rotated(angle))


## Local px centre of a piece's cells.
static func centroid(cells: Array[Vector2i]) -> Vector2:
	var sum := Vector2.ZERO
	for c in cells:
		sum += (Vector2(c) + Vector2(0.5, 0.5)) * Grid.CELL
	return sum / cells.size()


## Side bump: pushes the settled piece touched along `dir` at the contact point so that a standard
## 4-cell wood piece gains `speed_cells` cells/s (heavier pieces less). Static bodies are ignored.
static func push_bumped(space: PhysicsDirectSpaceState2D, cells: Array[Vector2i], pos: Vector2,
		dir: float, speed_cells: float, mask: int = 1) -> void:
	var hit: Dictionary = PieceProbe.side_hit(space, cells, pos, dir, mask)
	var body: RigidBody2D = hit.get("body") as RigidBody2D
	if body == null:
		return
	body.sleeping = false
	var impulse := Vector2(dir * speed_cells * Grid.CELL * MaterialDB.mass("wood", 4), 0.0)
	body.apply_impulse(impulse, hit["point"] - body.global_position)
