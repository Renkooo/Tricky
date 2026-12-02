class_name TowerShift
extends RefCounted
## Moves a Tower node up and teleports its physics bodies with it in the same step.
## Moving only the node is not enough: a RigidBody2D keeps its physics-server transform and
## the pending state callback writes the old position back, so the platform jumps into the
## pieces and they explode (or snap back).


## `bodies` are the tower's settled pieces; `cells` > 0 moves up. Velocities are kept.
static func shift_up(tower: Tower, bodies: Array[SettledPiece], cells: int) -> void:
	tower.position.y -= cells * Grid.CELL
	for b in bodies:
		var vel: Vector2 = b.linear_velocity
		var ang: float = b.angular_velocity
		PhysicsServer2D.body_set_state(b.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, b.global_transform)
		PhysicsServer2D.body_set_state(b.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, vel)
		PhysicsServer2D.body_set_state(b.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, ang)
