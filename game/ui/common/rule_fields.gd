class_name RuleFields
extends RefCounted
## Pure: the editable RuleSet fields, generated from RuleSet's exported vars,
## and validation of a `rule_overrides` dictionary (flat field name -> value of the field's type).

const SKIP: Array[String] = ["id"]


## [{name, type, value}] in declaration order; `value` is the RuleSet default.
static func fields() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rs := RuleSet.new()
	for p: Dictionary in rs.get_property_list():
		if (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) and str(p.name) not in SKIP \
				and int(p.type) in [TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_STRING]:
			out.append({"name": str(p.name), "type": int(p.type), "value": rs.get(str(p.name))})
	return out


## Every field of `preset` (a difficulty preset dict) as flat overrides, ready to edit.
static func from_preset(preset: Dictionary) -> Dictionary:
	var rs: RuleSet = RuleSet.from_dict(preset)
	var out: Dictionary = {}
	for f in fields():
		out[f.name] = rs.get(f.name)
	return out


## Keeps known fields whose value converts to the field's type (JSON floats -> int ok); drops the rest.
static func clean(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not raw is Dictionary:
		return out
	for f in fields():
		if not (raw as Dictionary).has(f.name):
			continue
		var v: Variant = raw[f.name]
		var numeric: bool = typeof(v) in [TYPE_INT, TYPE_FLOAT]
		match int(f.type):
			TYPE_INT when numeric:
				out[f.name] = int(v)
			TYPE_FLOAT when numeric:
				out[f.name] = float(v)
			TYPE_BOOL when v is bool:
				out[f.name] = v
			TYPE_STRING when v is String:
				out[f.name] = v
	return out
