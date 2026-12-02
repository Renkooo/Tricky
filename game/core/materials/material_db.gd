class_name MaterialDB
extends RefCounted
## Piece materials loaded from materials.json (docs/05 §8). Pure data, never crashes.
## Rule: "wood" has `uses_rules: true` -> its friction/bounce come from the RuleSet so
## difficulty presets matter. Every other material uses its own absolute values.

const PATH := "res://core/materials/materials.json"
const FALLBACK := "wood"
## Mass of one cell of a material with mass_per_cell 1.0.
const BASE_CELL_MASS := 1.0

static var _cache: Dictionary = {}


## All material ids, in file order.
static func ids() -> Array[String]:
	var out: Array[String] = []
	for k: String in _all():
		out.append(k)
	return out


## PhysicsMaterial for `id` (unknown id -> wood + push_error).
static func physics_material(id: String, rules: RuleSet) -> PhysicsMaterial:
	var d: Dictionary = _entry(id)
	var m := PhysicsMaterial.new()
	if d.get("uses_rules", false):
		m.friction = rules.friction
		m.bounce = rules.bounce
	else:
		m.friction = float(d["friction"])
		m.bounce = float(d["bounce"])
	return m


## Total mass of a piece with `cell_count` cells.
static func mass(id: String, cell_count: int) -> float:
	return BASE_CELL_MASS * float(_entry(id)["mass_per_cell"]) * cell_count


## Placeholder tint (multiply the piece colour by this).
static func tint(id: String) -> Color:
	return Color(String(_entry(id)["color"]))


## Drop the loaded data (tests).
static func reload() -> void:
	_cache = {}


static func _entry(id: String) -> Dictionary:
	var all: Dictionary = _all()
	if not all.has(id):
		push_error("MaterialDB: unknown material '%s', using %s" % [id, FALLBACK])
		id = FALLBACK
	return all[id]


static func _all() -> Dictionary:
	if _cache.is_empty():
		_cache = _load()
	return _cache


static func _load() -> Dictionary:
	var data: Dictionary = Registry.load_json(PATH)
	var src: Variant = data.get("materials", {})
	var out: Dictionary = {}
	if src is Dictionary:
		for k: String in src:
			if _valid(k, src[k]):
				out[k] = src[k]
	if not out.has(FALLBACK):
		push_error("MaterialDB: '%s' missing, using built-in default" % FALLBACK)
		out[FALLBACK] = {"friction": 0.6, "bounce": 0.05, "mass_per_cell": 1.0,
				"color": "ffffff", "uses_rules": true}
	return out


static func _valid(id: String, d: Variant) -> bool:
	if not d is Dictionary:
		push_error("MaterialDB: '%s' is not an object" % id)
		return false
	for f: String in ["friction", "bounce", "mass_per_cell"]:
		if not (d as Dictionary).get(f) is float:
			push_error("MaterialDB: '%s' needs number '%s'" % [id, f])
			return false
	if not (d as Dictionary).get("color") is String:
		push_error("MaterialDB: '%s' needs string 'color'" % id)
		return false
	return true
