class_name MapLasers
extends RefCounted
## Map lasers (docs/05 §1). New key `lasers`: [{"axis": "h", "at": row}, {"axis": "v", "at": x}]
## ("v" at = column boundary: between columns x-1 and x). Old maps only have `lines.laser`
## (one horizontal laser); it is read when `lasers` is absent. Pure functions, no nodes.

const H := "h"
const V := "v"


## Valid lasers of a map as [{axis, at: int}], horizontal ones first, no duplicates.
static func parse(map: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw: Variant = map.get("lasers")
	if raw is Array:
		for e: Variant in raw:
			if e is Dictionary and e.get("axis") in [H, V] and (e.get("at") is int or e.get("at") is float):
				_add(out, str(e["axis"]), int(e["at"]))
	else:
		var lines: Variant = map.get("lines")
		var v: Variant = lines.get("laser") if lines is Dictionary else null
		if v is int or v is float:
			_add(out, H, int(v))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a.axis == H and b.axis == V) or (a.axis == b.axis and a.at < b.at))
	return out


static func _add(out: Array[Dictionary], axis: String, at: int) -> void:
	for l: Dictionary in out:
		if l.axis == axis and l.at == at:
			return
	out.append({"axis": axis, "at": at})


## `at` values of one axis.
static func values(lasers: Array[Dictionary], axis: String) -> Array[float]:
	var out: Array[float] = []
	for l: Dictionary in lasers:
		if l.axis == axis:
			out.append(float(l.at))
	return out
