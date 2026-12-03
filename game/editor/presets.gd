class_name EditorPresets
extends RefCounted
## New-map presets for the editor (editor/presets.json), based on the shipped maps.

const PATH: String = "res://editor/presets.json"


## [{name, map: Dictionary}] in file order.
static func load_all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var d: Dictionary = Registry.load_json(PATH)
	for p: Dictionary in d.get("presets", []):
		out.append(p)
	return out


static func names() -> Array[String]:
	var out: Array[String] = []
	for p: Dictionary in load_all():
		out.append(p["name"])
	return out


## New document from preset `index` (id "new_map", name "New map").
static func make(index: int) -> EditorMap:
	var all: Array[Dictionary] = load_all()
	var m := EditorMap.new()
	m.from_dict(all[index]["map"])
	m.id_edited = false
	return m
