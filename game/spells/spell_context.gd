class_name SpellContext
extends RefCounted
## Dependencies and parameters supplied to one effect; no scene-tree lookup in spells.

var runtime: SpellRuntime
var tower: Tower
var params: Dictionary = {}
var config: Dictionary = {}
var strength: float = 1.0
var duration: float = 0.0


func _init(p_runtime: SpellRuntime, p_tower: Tower, p_params: Dictionary,
		p_strength: float, p_duration: float, p_config: Dictionary) -> void:
	runtime = p_runtime
	tower = p_tower
	params = p_params
	config = p_config
	strength = p_strength
	duration = p_duration
