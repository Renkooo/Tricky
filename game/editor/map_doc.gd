class_name EditorMap
extends RefCounted
## Editable map model (docs/05 §1). No nodes, no UI. Coordinates: x from left, y from bottom.

const KEY_ORDER: Array[String] = ["format_version", "id", "name", "author", "background", "grid", "modes",
	"difficulties", "platform", "lines", "lasers", "spawns", "mode_values", "modifiers"]
const DIACRITICS: String = "áäčďéíľĺňóôŕšťúýž"
const PLAIN: String = "aacdeillnoorstuyz"

var cells: Dictionary = {}  ## Vector2i -> type String
var spawns: Array[Vector2i] = []
var w: int = 10
var h: int = 40
var finish: Variant = null  ## int row or null
var lasers: Array[Dictionary] = []  ## [{axis "h"|"v", at int}] (MapLasers); h = row, v = column boundary
var legacy_lasers: bool = false  ## loaded without a `lasers` key and not edited since: save unchanged (no `lasers` key)
## First horizontal laser (the old `lines.laser`), null when none. Read-only view of `lasers`.
var laser: Variant:
	get:
		for l: Dictionary in lasers:
			if l.axis == MapLasers.H:
				return l.at
		return null
var meta: Dictionary = {}  ## every other top-level key (id, name, modes, ...)
var id_edited: bool = false
var dirty: bool = false
var auto_spawns: bool = true  ## spawns follow the platform (new maps; maps without spawns)


static func new_default() -> EditorMap:
	var m := EditorMap.new()
	m.from_dict({"format_version": 1, "id": "new_map", "name": "New map", "author": "", "background": "meadow_hill",
		"grid": {"w": 10, "h": 40}, "modes": ["race"], "difficulties": ["easy", "medium", "hard"],
		"platform": [{"x": 3, "y": 0, "type": "solid"}, {"x": 4, "y": 0, "type": "solid"},
			{"x": 5, "y": 0, "type": "solid"}, {"x": 6, "y": 0, "type": "solid"}],
		"lines": {"finish": 28, "laser": null}, "spawns": [{"x": 5, "y": 38}],
		"mode_values": {}, "modifiers": {"wind": 0.0, "gravity_tilt": 0.0}})
	m.id_edited = false
	m.auto_spawns = true
	m.legacy_lasers = false
	return m


func from_dict(d: Dictionary) -> void:
	meta = d.duplicate(true)
	for k: String in ["platform", "grid", "lines", "lasers", "spawns"]:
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
	lasers = MapLasers.parse(d)
	legacy_lasers = not d.has("lasers")
	meta["format_version"] = 1
	meta["modes"] = meta.get("modes", [])
	meta["difficulties"] = meta.get("difficulties", ["easy", "medium", "hard"])
	meta["mode_values"] = meta.get("mode_values", {})
	var mods: Dictionary = meta.get("modifiers", {})
	meta["modifiers"] = {"wind": float(mods.get("wind", 0.0)), "gravity_tilt": float(mods.get("gravity_tilt", 0.0))}
	id_edited = true
	auto_spawns = spawns.is_empty()
	dirty = false


## Dictionary in docs/05 key order; cells sorted by (y, x).
func to_dict() -> Dictionary:
	var keys: Array[Vector2i] = []
	keys.assign(cells.keys())
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var plat: Array = []
	for p: Vector2i in keys:
		plat.append({"x": p.x, "y": p.y, "type": cells[p]})
	_sync_spawns()
	var sp: Array = []
	for s: Vector2i in spawns:
		sp.append({"x": s.x, "y": s.y})
	var all: Dictionary = meta.duplicate(true)
	all["grid"] = {"w": w, "h": h}
	all["platform"] = plat
	all["lines"] = {"finish": finish, "laser": laser}  # old readers: the first horizontal laser
	if not legacy_lasers:
		all["lasers"] = lasers.duplicate(true)
	all["spawns"] = sp
	var out: Dictionary = {}
	for k: String in KEY_ORDER:
		if all.has(k):
			out[k] = all[k]
	for k: String in all:
		if not out.has(k):
			out[k] = all[k]
	return out


## Spawns are not edited by hand: one centred above the platform (two for team modes). Hand-made
## spawns of loaded maps are kept while they are enough.
func _sync_spawns() -> void:
	var need: int = 1
	for m: String in meta.get("modes", []):
		if Registry.modes.get(m, {}).get("teams", false):
			need = 2
	if not auto_spawns and spawns.size() >= need:
		return
	auto_spawns = true
	var lo: int = w
	var hi: int = -1
	for p: Vector2i in cells:
		lo = mini(lo, p.x)
		hi = maxi(hi, p.x)
	var mid: int = w / 2 if hi < 0 else (lo + hi) / 2
	var xs: Array[int] = [mid]
	if need > 1:
		xs = [clampi(w / 4, 0, w - 1), clampi(w - 1 - w / 4, 0, w - 1)]
	spawns.clear()
	for x: int in xs:
		spawns.append(Vector2i(x, h - 2))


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


## Finish line only is a single value; "laser" = the one horizontal laser (replaces all horizontal ones).
func set_line(kind: String, row: int) -> void:
	if kind == "laser":
		legacy_lasers = false
		lasers = lasers.filter(func(l: Dictionary) -> bool: return l.axis != MapLasers.H)
		if row >= 0 and row < h:
			lasers.push_front({"axis": MapLasers.H, "at": row})
		dirty = true
		return
	_set_finish(row if row >= 0 and row < h else null)


## Click a row to set it; click the same row again to clear it.
func toggle_line(kind: String, row: int) -> void:
	if kind == "laser":
		toggle_laser(MapLasers.H, row)
	else:
		_set_finish(null if finish == row else row)


## Adds a laser, or removes it when one already is there. h: `at` = row 0..h-1; v: `at` = column
## boundary 1..w-1 (between columns at-1 and at). Out of range = ignored.
func toggle_laser(axis: String, at: int) -> void:
	var ok: bool = (at >= 0 and at < h) if axis == MapLasers.H else (at >= 1 and at < w)
	if not ok:
		return
	legacy_lasers = false
	for i in lasers.size():
		if lasers[i].axis == axis and lasers[i].at == at:
			lasers.remove_at(i)
			dirty = true
			return
	lasers.append({"axis": axis, "at": at})
	lasers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a.axis == MapLasers.H and b.axis == MapLasers.V) or (a.axis == b.axis and a.at < b.at))
	dirty = true


func _set_finish(v: Variant) -> void:
	if finish == v:
		return
	finish = v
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


func toggle_in_list(key: String, item: String, on: bool) -> void:
	var l: Array = meta[key]
	if on and item not in l:
		l.append(item)
	elif not on:
		l.erase(item)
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
	legacy_lasers = false
	lasers.clear()
	dirty = true


static func slugify(n: String) -> String:
	var s: String = n.to_lower()
	for i: int in DIACRITICS.length():
		s = s.replace(DIACRITICS[i], PLAIN[i])
	var re := RegEx.create_from_string("[^a-z0-9]+")
	s = re.sub(s, "_", true).trim_prefix("_").trim_suffix("_")
	return s if not s.is_empty() else "map"
