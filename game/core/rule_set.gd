class_name RuleSet
extends Resource
## Typed difficulty rules (docs/05 §2). Defaults = medium preset.

@export var id: String = "medium"
@export var fall_speed: float = 2.5
@export var fall_speed_ramp: float = 0.0
@export var fall_speed_per_height: float = 0.0  ## cells/s added per cell of tower height
@export var soft_drop: bool = true
@export var hard_drop: bool = true
@export var ghost: bool = true
@export var friction: float = 0.6
@export var bounce: float = 0.05
@export var angular_damp: float = 1.0
@export var preview_count: int = 2
@export var dark_spell_strength: float = 1.0
@export var orb_interval_s: float = 14.0
@export var orb_height_step_cells: float = 6.0
@export var spell_lines: int = 0  ## spell milestone lines per goal: lines at k/N (N = this, 0 = off)
@export var lives: int = 3
@export var platform_variant: String = "normal"
@export var wind: float = 0.0
@export var gravity_tilt: float = 0.0

const _FIELDS: Array[String] = [
	"id", "fall_speed", "fall_speed_ramp", "fall_speed_per_height", "soft_drop", "hard_drop", "ghost", "friction",
	"bounce", "angular_damp", "preview_count", "dark_spell_strength",
	"orb_interval_s", "orb_height_step_cells", "spell_lines", "lives",
	"platform_variant",
]
const _MODIFIERS: Array[String] = ["wind", "gravity_tilt"]


## Build a RuleSet from a preset dictionary; bad or missing keys keep the defaults.
static func from_dict(d: Dictionary) -> RuleSet:
	var rs := RuleSet.new()
	for f in _FIELDS:
		rs._take(f, d)
	var mods: Variant = d.get("modifiers", {})
	if mods is Dictionary:
		for m in _MODIFIERS:
			rs._take(m, mods)
	else:
		push_error("RuleSet: 'modifiers' must be a Dictionary")
	return rs


## Serialize to the preset dictionary format (round-trips with from_dict).
func to_dict() -> Dictionary:
	var d: Dictionary = {"format_version": 1}
	for f in _FIELDS:
		d[f] = get(f)
	d["modifiers"] = {"wind": wind, "gravity_tilt": gravity_tilt}
	return d


func _take(field: String, src: Dictionary) -> void:
	if not src.has(field):
		return
	var cur: Variant = get(field)
	var v: Variant = src[field]
	# JSON numbers are floats; accept them for int fields only when whole.
	if typeof(cur) == TYPE_INT and typeof(v) == TYPE_FLOAT and v == floorf(v):
		v = int(v)
	elif typeof(cur) == TYPE_FLOAT and typeof(v) == TYPE_INT:
		v = float(v)
	if typeof(v) != typeof(cur):
		push_error("RuleSet: field '%s' has wrong type (%s)" % [field, type_string(typeof(v))])
		return
	set(field, v)


## Fall speed (cells/s) after `settled` pieces have landed on a tower `height_cells` tall:
## fall_speed + fall_speed_ramp per landed piece + fall_speed_per_height per cell of height,
## capped at Tuning.modifiers_fall_speed_max (never below the base speed).
func fall_speed_at(settled: int, height_cells: float = 0.0) -> float:
	var v: float = fall_speed + fall_speed_ramp * settled + fall_speed_per_height * maxf(height_cells, 0.0)
	return maxf(fall_speed, minf(v, Tuning.modifiers_fall_speed_max))
