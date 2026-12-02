class_name ChaosEvent
extends RefCounted
## One chaos event. ChaosScheduler owns timing and calls apply/revert once per local tower.

var id: String = ""


## Host picks every random value once; all peers receive them in the start message.
func make_params(_rng: RandomNumberGenerator, _player_ids: Array[int]) -> Dictionary:
	return {}


## False when the event makes no sense for this lobby (e.g. control swap with one player).
func can_run(_player_ids: Array[int]) -> bool:
	return true


func apply(_ctx: ChaosContext) -> void:
	pass


func revert(_ctx: ChaosContext) -> void:
	pass
