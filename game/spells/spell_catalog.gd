class_name SpellCatalog
extends RefCounted
## Validated spell and orb data. A bad entry is skipped rather than crashing a match.

const PATH := "res://spells/spell_list.json"
const TYPES: Array[String] = ["light", "dark", "sabotage"]  ## sabotage = Sabotage mode items, never orbs
const TARGETS: Array[String] = ["self", "all", "opponent"]


## Returns {id: entry} of valid spells.
static func load_spells() -> Dictionary[String, Dictionary]:
	var data: Dictionary = Registry.load_json(PATH)
	var out: Dictionary[String, Dictionary] = {}
	for raw: Variant in data.get("spells", []):
		if not raw is Dictionary:
			push_error("SpellCatalog: spell entry is not an object")
			continue
		var entry: Dictionary = raw
		if not valid(entry):
			continue
		out[entry.id] = entry
	return out


## True if the entry has a loadable script and valid targeting fields.
static func valid(entry: Dictionary) -> bool:
	var id: Variant = entry.get("id")
	var script_path: Variant = entry.get("script")
	if not id is String or not script_path is String or not ResourceLoader.exists(script_path):
		push_error("SpellCatalog: invalid id or script: %s" % [entry])
		return false
	if entry.get("type") not in TYPES or entry.get("target") not in TARGETS:
		push_error("SpellCatalog: invalid type or target: %s" % [id])
		return false
	if not entry.get("duration") is float and not entry.get("duration") is int:
		push_error("SpellCatalog: invalid duration: %s" % [id])
		return false
	if float(entry.duration) < 0.0 or not entry.get("strength_by_difficulty") is Dictionary:
		push_error("SpellCatalog: invalid strength or duration: %s" % [id])
		return false
	if not entry.get("effect") is Dictionary:
		push_error("SpellCatalog: invalid effect config: %s" % [id])
		return false
	for key: String in ["icon", "vfx_id", "sfx_id"]:
		if not entry.get(key) is String:
			push_error("SpellCatalog: missing %s: %s" % [key, id])
			return false
	return true


## Random allowed spell of `kind`, or "" when all of that type are disabled.
static func pick(spells: Dictionary[String, Dictionary], kind: String,
		banned: Array, rng: RandomNumberGenerator) -> String:
	var ids: Array[String] = []
	for id: String in spells:
		if spells[id].type == kind and id not in banned:
			ids.append(id)
	ids.sort()
	return ids[rng.randi_range(0, ids.size() - 1)] if not ids.is_empty() else ""
