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
