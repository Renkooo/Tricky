class_name TowerSpellState
extends RefCounted
## Temporary controls and queued changes to future pieces. Tower owns one per round.

var fall_multiplier: float = 1.0
var mirror_controls: bool = false
var wind_accel: float = 0.0
var _materials: Array[String] = []
var _variants: Array[int] = []


## Queue a material for the next `count` spawns.
func queue_material(id: String, count: int) -> void:
	for i in count:
		_materials.append(id)


## Queue one shape variant for the next spawn.
func queue_variant(id: int) -> void:
	_variants.append(id)


## Consume the next queued material, or the tower default.
func next_material(fallback: String) -> String:
	return _materials.pop_front() if not _materials.is_empty() else fallback


## Consume the next queued variant, or the normal shape.
func next_variant() -> int:
	return _variants.pop_front() if not _variants.is_empty() else PieceDefs.Variant.NORMAL


## Mirror only horizontal movement commands while Mirror is active.
func map_command(cmd: int) -> int:
	if not mirror_controls:
		return cmd
	match cmd:
		PlayerInput.Cmd.MOVE_L_HALF: return PlayerInput.Cmd.MOVE_R_HALF
		PlayerInput.Cmd.MOVE_R_HALF: return PlayerInput.Cmd.MOVE_L_HALF
		PlayerInput.Cmd.MOVE_L_FULL: return PlayerInput.Cmd.MOVE_R_FULL
		PlayerInput.Cmd.MOVE_R_FULL: return PlayerInput.Cmd.MOVE_L_FULL
	return cmd
