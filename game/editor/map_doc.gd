class_name EditorMap
extends RefCounted
## Editable map model (docs/05 §1). No nodes, no UI. Coordinates: x from left, y from bottom.

const KEY_ORDER: Array[String] = ["format_version", "id", "name", "author", "background", "grid", "modes",
	"difficulties", "platform", "lines", "spawns", "mode_values", "modifiers"]
const DIACRITICS: String = "áäčďéíľĺňóôŕšťúýž"
const PLAIN: String = "aacdeillnoorstuyz"

var cells: Dictionary = {}  ## Vector2i -> type String
var spawns: Array[Vector2i] = []
var w: int = 10
var h: int = 40
var finish: Variant = null  ## int row or null
var laser: Variant = null
var meta: Dictionary = {}  ## every other top-level key (id, name, modes, ...)
var id_edited: bool = false
var dirty: bool = false


static func new_default() -> EditorMap:
	var m := EditorMap.new()
	m.from_dict({"format_version": 1, "id": "new_map", "name": "New map", "author": "", "background": "meadow_hill",
		"grid": {"w": 10, "h": 40}, "modes": ["race"], "difficulties": ["easy", "medium", "hard"],
		"platform": [{"x": 3, "y": 0, "type": "solid"}, {"x": 4, "y": 0, "type": "solid"},
			{"x": 5, "y": 0, "type": "solid"}, {"x": 6, "y": 0, "type": "solid"}],
		"lines": {"finish": 28, "laser": null}, "spawns": [{"x": 5, "y": 38}],
		"mode_values": {}, "modifiers": {"wind": 0.0, "gravity_tilt": 0.0}})
	m.id_edited = false
	return m


func from_dict(d: Dictionary) -> void:
	meta = d.duplicate(true)
	for k: String in ["platform", "grid", "lines", "spawns"]:
		meta.erase(k)
	var g: Dictionary = d.get("grid", {})
	w = int(g.get("w", 10))
	h = int(g.get("h", 40))
	cells.clear()
	for c: Dictionary in d.get("platform", []):
		cells[Vector2i(int(c["x"]), int(c["y"]))] = str(c["type"])
	spawns.clear()
	for s: Dictionary in d.get("spawns", []):
		spawns.append(Vector2i(int(s["x"]), int(s["y"])))
	var ln: Dictionary = d.get("lines", {})
	finish = null if ln.get("finish") == null else int(ln["finish"])
	laser = null if ln.get("laser") == null else int(ln["laser"])
	meta["format_version"] = 1
	meta["modes"] = meta.get("modes", [])
	meta["difficulties"] = meta.get("difficulties", ["easy", "medium", "hard"])
	meta["mode_values"] = meta.get("mode_values", {})
	var mods: Dictionary = meta.get("modifiers", {})
	meta["modifiers"] = {"wind": float(mods.get("wind", 0.0)), "gravity_tilt": float(mods.get("gravity_tilt", 0.0))}
	id_edited = true
	dirty = false


## Dictionary in docs/05 key order; cells sorted by (y, x).
func to_dict() -> Dictionary:
	var keys: Array[Vector2i] = []
	keys.assign(cells.keys())
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var plat: Array = []
	for p: Vector2i in keys:
		plat.append({"x": p.x, "y": p.y, "type": cells[p]})
	var sp: Array = []
	for s: Vector2i in spawns:
		sp.append({"x": s.x, "y": s.y})
	var all: Dictionary = meta.duplicate(true)
	all["grid"] = {"w": w, "h": h}
	all["platform"] = plat
	all["lines"] = {"finish": finish, "laser": laser}
	all["spawns"] = sp
	var out: Dictionary = {}
	for k: String in KEY_ORDER:
		if all.has(k):
			out[k] = all[k]
	for k: String in all:
		if not out.has(k):
			out[k] = all[k]
	return out


func to_json() -> String:
	return JSON.stringify(to_dict(), "  ", false) + "\n"


func validate() -> Array[Dictionary]:
	return MapValidator.validate(to_dict())


func in_grid(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < w and p.y < h


# --- cells -------------------------------------------------------------------

func paint(p: Vector2i, type: String) -> bool:
	if not in_grid(p) or cells.get(p) == type:
		return false
	cells[p] = type
	dirty = true
	return true


func erase(p: Vector2i) -> bool:
	if not cells.erase(p):
		return false
	dirty = true
	return true


func set_line(kind: String, row: int) -> void:
	_set_line(kind, row if row >= 0 and row < h else null)


## Click a row to set it; click the same row again to clear it.
func toggle_line(kind: String, row: int) -> void:
	_set_line(kind, null if get(kind) == row else row)


func _set_line(kind: String, v: Variant) -> void:
	if get(kind) == v:
		return
	set(kind, v)
	dirty = true


func toggle_spawn(p: Vector2i) -> void:
	if not in_grid(p):
		return
	if p in spawns:
		spawns.erase(p)
	else:
		spawns.append(p)
	dirty = true


# --- meta --------------------------------------------------------------------

## Setting the name also updates the id unless the id was edited by hand.
func set_name(n: String) -> void:
	meta["name"] = n
	if not id_edited:
		meta["id"] = slugify(n)
	dirty = true


func set_id(id: String) -> void:
	meta["id"] = id
	id_edited = true
	dirty = true


func set_meta_value(key: String, v: Variant) -> void:
	meta[key] = v
	dirty = true


func set_modifier(key: String, v: float) -> void:
	meta["modifiers"][key] = clampf(v, 0.0, 1.0)
	dirty = true


func set_mode_value(mode: String, key: String, v: Variant) -> void:
	if not meta["mode_values"].has(mode):
		meta["mode_values"][mode] = {}
	meta["mode_values"][mode][key] = v
	dirty = true


func toggle_in_list(key: String, item: String, on: bool) -> void:
	var l: Array = meta[key]
	if on and item not in l:
		l.append(item)
	elif not on:
		l.erase(item)
	dirty = true


## Resizes the grid (clamped to 6-16 x 20-60) and drops cells, spawns and lines that fall outside.
func set_grid(nw: int, nh: int) -> void:
	w = clampi(nw, 6, 16)
	h = clampi(nh, 20, 60)
	for p: Vector2i in cells.keys():
		if not in_grid(p):
			cells.erase(p)
	spawns = spawns.filter(func(s: Vector2i) -> bool: return in_grid(s))
	for kind: String in ["finish", "laser"]:
		if get(kind) != null and get(kind) >= h:
			set(kind, null)
	dirty = true


# --- bulk edits --------------------------------------------------------------

## Copies the left half onto the right half (middle column of odd widths stays). Pivots are not copied.
func mirror() -> void:
	for p: Vector2i in cells.keys():
		if p.x >= (w + 1) / 2:
			cells.erase(p)
	for p: Vector2i in cells.keys():
		if p.x < w / 2 and cells[p] != "pivot":
			cells[Vector2i(w - 1 - p.x, p.y)] = cells[p]
	dirty = true


func clear() -> void:
	cells.clear()
	spawns.clear()
	finish = null
	laser = null
	dirty = true


## Moves all cells and lines by dy rows (cells pushed outside the grid are lost). Spawns stay.
func shift(dy: int) -> void:
	var moved: Dictionary = {}
	for p: Vector2i in cells:
		var q := Vector2i(p.x, p.y + dy)
		if in_grid(q):
			moved[q] = cells[p]
	cells = moved
	for kind: String in ["finish", "laser"]:
		if get(kind) != null:
			var r: int = int(get(kind)) + dy
			set(kind, r if r >= 0 and r < h else null)
	dirty = true


static func slugify(n: String) -> String:
	var s: String = n.to_lower()
	for i: int in DIACRITICS.length():
		s = s.replace(DIACRITICS[i], PLAIN[i])
	var re := RegEx.create_from_string("[^a-z0-9]+")
	s = re.sub(s, "_", true).trim_prefix("_").trim_suffix("_")
	return s if not s.is_empty() else "map"
