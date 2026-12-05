class_name MapValidator
extends RefCounted
## Pure map validation (docs/05 §1). Used by Registry (skips invalid maps) and the editor.
## Returns items {level: "error"|"warning", msg: String}.

const CELL_TYPES: Array[String] = ["solid", "crumble", "pivot"]
const DIFFICULTIES: Array[String] = ["easy", "medium", "hard"]
const ID_PATTERN: String = "^[a-z0-9_]+$"


## `modes` = mode definitions by id (default: Registry.modes).
static func validate(map: Dictionary, modes: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if modes.is_empty():
		modes = Registry.modes
	var id: Variant = map.get("id")
	if not id is String or not _id_ok(id):
		_add(out, "error", "id must be lowercase letters, digits and _")
	if str(map.get("name", "")).strip_edges().is_empty():
		_add(out, "warning", "map has no name")
	if str(map.get("background", "")).is_empty():
		_add(out, "warning", "map has no background")
	var grid: Dictionary = map.get("grid", {}) if map.get("grid") is Dictionary else {}
	var w: int = int(grid.get("w", 0))
	var h: int = int(grid.get("h", 0))
	if w < 6 or w > 16:
		_add(out, "error", "grid width must be 6-16 (is %d)" % w)
	if h < 20 or h > 60:
		_add(out, "error", "grid height must be 20-60 (is %d)" % h)
	var cells: Dictionary = _check_platform(out, map, w, h)
	var top: int = -1
	for p: Vector2i in cells:
		top = maxi(top, p.y)
	var lines: Dictionary = _check_lines(out, map, w, h, top)
	_check_modes(out, map, modes, lines)
	_check_spawns(out, map, modes, w, h, lines)
	_check_pivot(out, cells)
	_check_misc(out, map)
	return out


static func errors(items: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: Dictionary in items:
		if i["level"] == "error":
			out.append(i)
	return out


static func has_errors(items: Array[Dictionary]) -> bool:
	return not errors(items).is_empty()


static func _add(out: Array[Dictionary], level: String, msg: String) -> void:
	out.append({"level": level, "msg": msg})


static func _id_ok(id: String) -> bool:
	var re := RegEx.create_from_string(ID_PATTERN)
	return re.search(id) != null


## Returns {Vector2i: type} of the valid cells.
static func _check_platform(out: Array[Dictionary], map: Dictionary, w: int, h: int) -> Dictionary:
	var cells: Dictionary = {}
	var plat: Variant = map.get("platform")
	if not plat is Array or (plat as Array).is_empty():
		_add(out, "error", "platform is empty")
		return cells
	for c: Variant in plat:
		if not c is Dictionary:
			_add(out, "error", "platform cell is not an object")
			continue
		var p := Vector2i(int(c.get("x", -1)), int(c.get("y", -1)))
		var t: String = str(c.get("type", ""))
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			_add(out, "error", "cell (%d,%d) is outside the grid" % [p.x, p.y])
			continue
		if t not in CELL_TYPES:
			_add(out, "error", "cell (%d,%d) has unknown type '%s'" % [p.x, p.y, t])
			continue
		if cells.has(p):
			_add(out, "error", "duplicate cell (%d,%d)" % [p.x, p.y])
		cells[p] = t
	return cells


static func _check_lines(out: Array[Dictionary], map: Dictionary, w: int, h: int, top: int) -> Dictionary:
	var res: Dictionary = {}
	var lines: Dictionary = map.get("lines", {}) if map.get("lines") is Dictionary else {}
	for key: String in ["finish", "laser"]:
		var v: Variant = lines.get(key)
		if v == null:
			continue
		if not (v is int or v is float) or int(v) != v or int(v) < 0 or int(v) >= h:
			_add(out, "error", "%s line must be a row inside the grid" % key)
			continue
		res[key] = int(v)
		if int(v) <= top:
			_add(out, "error", "%s line (%d) must be above the highest platform cell (%d)" % [key, int(v), top])
	_check_lasers(out, map, res, w, h, top)
	return res


## New `lasers` list (docs/05): horizontal rows inside the grid and above the platform, vertical
## column boundaries strictly inside the grid. `res["laser"]` = highest horizontal row (-1 = vertical only).
static func _check_lasers(out: Array[Dictionary], map: Dictionary, res: Dictionary, w: int, h: int, top: int) -> void:
	var raw: Variant = map.get("lasers")
	if raw == null:
		return
	if not raw is Array:
		_add(out, "error", "lasers must be a list")
		return
	var best: int = -2
	for e: Variant in raw:
		var ok: bool = e is Dictionary and e.get("axis") in ["h", "v"] and (e.get("at") is int or e.get("at") is float)
		if not ok or int(e["at"]) != e["at"]:
			_add(out, "error", "a laser needs axis h or v and a whole number 'at'")
			continue
		var at: int = int(e["at"])
		if e["axis"] == "h":
			if at < 0 or at >= h or at <= top:
				_add(out, "error", "horizontal laser (%d) must be a row inside the grid above the highest platform cell (%d)" % [at, top])
				continue
			best = maxi(best, at)
		else:
			if at < 1 or at >= w:
				_add(out, "error", "vertical laser (%d) must be a column boundary inside the grid (1-%d)" % [at, w - 1])
				continue
			best = maxi(best, -1)
	if best > -2 and not res.has("laser"):
		res["laser"] = best
	elif best > -2:
		res["laser"] = maxi(int(res["laser"]), best)


static func _check_modes(out: Array[Dictionary], map: Dictionary, modes: Dictionary, lines: Dictionary) -> void:
	var listed: Array = map.get("modes", []) if map.get("modes") is Array else []
	if listed.is_empty():
		_add(out, "error", "map lists no modes")
	var has_crumble: bool = false
	var plat: Array = map.get("platform", []) if map.get("platform") is Array else []
	for c: Variant in plat:
		if c is Dictionary and c.get("type") == "crumble":
			has_crumble = true
	for m: Variant in listed:
		if not modes.has(m):
			_add(out, "warning", "unknown mode '%s'" % str(m))
			continue
		for need: Variant in modes[m].get("needs", []):
			if not lines.has(need):
				_add(out, "error", "mode '%s' needs a laser (horizontal or vertical)" % m if need == "laser" else "mode '%s' needs a %s line" % [m, need])
	if has_crumble and not "battle_royale" in listed:
		_add(out, "warning", "crumble cells only matter in battle_royale")


static func _check_spawns(out: Array[Dictionary], map: Dictionary, modes: Dictionary, w: int, h: int, lines: Dictionary) -> void:
	var spawns: Array = map.get("spawns", []) if map.get("spawns") is Array else []
	for s: Variant in spawns:
		var x: int = int(s.get("x", -1)) if s is Dictionary else -1
		var y: int = int(s.get("y", -1)) if s is Dictionary else -1
		if x < 0 or y < 0 or x >= w or y >= h:
			_add(out, "error", "spawn (%d,%d) is outside the grid" % [x, y])
			continue
		for key: String in lines:
			if y <= int(lines[key]):
				_add(out, "error", "spawn (%d,%d) must be above the %s line" % [x, y, key])
	var listed: Array = map.get("modes", []) if map.get("modes") is Array else []
	for m: Variant in listed:
		if modes.has(m) and modes[m].get("teams", false):
			if spawns.size() < 2:
				_add(out, "error", "co-op needs at least 2 spawns")
			elif spawns.size() < 3:
				_add(out, "warning", "co-op works best with 3 spawns")
			break


static func _check_pivot(out: Array[Dictionary], cells: Dictionary) -> void:
	var pivots: Array[Vector2i] = []
	for p: Vector2i in cells:
		if cells[p] == "pivot":
			pivots.append(p)
	if pivots.size() > 1:
		_add(out, "error", "at most one pivot cell (found %d)" % pivots.size())
	for p: Vector2i in pivots:
		if cells.get(p + Vector2i(0, 1)) != "solid":
			_add(out, "error", "pivot (%d,%d) needs a solid cell directly above it" % [p.x, p.y])


static func _check_misc(out: Array[Dictionary], map: Dictionary) -> void:
	var diffs: Array = map.get("difficulties", []) if map.get("difficulties") is Array else []
	if diffs.is_empty():
		_add(out, "error", "map lists no difficulties")
	for d: Variant in diffs:
		if d not in DIFFICULTIES:
			_add(out, "error", "unknown difficulty '%s'" % str(d))
	var mods: Dictionary = map.get("modifiers", {}) if map.get("modifiers") is Dictionary else {}
	for key: String in mods:
		var v: float = float(mods[key])
		if v < 0.0 or v > 1.0:
			_add(out, "error", "modifier %s must be 0..1" % key)
