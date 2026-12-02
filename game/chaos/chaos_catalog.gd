class_name ChaosCatalog
extends RefCounted
## Validated chaos_list.json. A bad entry is skipped rather than crashing a match.

const PATH := "res://chaos/chaos_list.json"


## Returns {id: entry} of valid events (enabled or not).
static func load_events() -> Dictionary[String, Dictionary]:
	var out: Dictionary[String, Dictionary] = {}
	for raw: Variant in Registry.load_json(PATH).get("events", []):
		if raw is Dictionary and valid(raw):
			out[raw.id] = raw
	return out


static func valid(e: Dictionary) -> bool:
	if not e.get("id") is String or not e.get("script") is String or not ResourceLoader.exists(e.script):
		push_error("ChaosCatalog: invalid id or script: %s" % [e])
		return false
	for key: String in ["duration_s", "weight"]:
		if not (e.get(key) is float or e.get(key) is int) or float(e[key]) < 0.0:
			push_error("ChaosCatalog: invalid %s: %s" % [key, e.id])
			return false
	if not e.get("enabled") is bool or not e.get("params") is Dictionary \
			or not e.get("strength_by_difficulty") is Dictionary:
		push_error("ChaosCatalog: invalid enabled/params/strength: %s" % [e.id])
		return false
	return true
