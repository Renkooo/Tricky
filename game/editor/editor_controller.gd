class_name EditorController
extends RefCounted
## Editor logic without nodes: current tool -> document edit (always through the command stack),
## drag grouping, save/load/new, unsaved guard and the play-test config. UI only calls this.

signal changed  ## the document (or the tool) changed: redraw / refresh panels

enum Tool { SOLID, CRUMBLE, ERASER, FINISH, LASER }

const TOOL_NAMES: Array[String] = ["Solid", "Crumble", "Eraser", "Finish line", "Laser"]
const PAINT_TYPES: Dictionary = {Tool.SOLID: "solid", Tool.CRUMBLE: "crumble"}

var doc: EditorMap
var stack: EditorCommandStack
var lib := MapLibrary.new()
var tool: Tool = Tool.SOLID
var laser_axis: String = MapLasers.H  ## "h" click a row, "v" click a column boundary (Laser tool)
var _dragging: bool = false


func _init(d: EditorMap = null) -> void:
	set_doc(d if d != null else EditorMap.new_default())


func set_doc(d: EditorMap) -> void:
	doc = d
	stack = EditorCommandStack.new(d)
	_dragging = false
	changed.emit()


func set_laser_axis(axis: String) -> void:
	laser_axis = axis
	changed.emit()


func set_tool(t: Tool) -> void:
	tool = t
	changed.emit()


## Mouse press on cell `p`. `erase` = right button. Painting tools open one undo group until release().
func press(p: Vector2i, erase: bool, right_half: bool = false) -> void:
	if not erase and tool == Tool.LASER:
		var at: int = p.y if laser_axis == MapLasers.H else clampi(p.x + (1 if right_half else 0), 1, doc.w - 1)
		stack.edit("Laser", doc.toggle_laser.bind(laser_axis, at))
	elif not erase and tool == Tool.FINISH:
		stack.edit("Set finish", doc.toggle_line.bind("finish", p.y))
	else:
		stack.begin_group("Erase" if erase else "Paint")
		_dragging = true
		drag(p, erase)
	changed.emit()


func drag(p: Vector2i, erase: bool) -> void:
	if not _dragging:
		return
	if erase or tool == Tool.ERASER:
		doc.erase(p)
	elif PAINT_TYPES.has(tool):
		doc.paint(p, PAINT_TYPES[tool])
	changed.emit()


func release() -> void:
	if _dragging:
		_dragging = false
		stack.end_group()
		changed.emit()


## Runs any other doc edit (panels, toolbar buttons) as one undo step.
func edit(label: String, fn: Callable) -> void:
	stack.edit(label, fn)
	changed.emit()


func undo() -> void:
	stack.undo()
	changed.emit()


func redo() -> void:
	stack.redo()
	changed.emit()


# --- files -----------------------------------------------------------------------
func new_map() -> void:
	set_doc(EditorMap.new_default())
	doc.dirty = false


func load_path(path: String) -> bool:
	var m: EditorMap = lib.load_map(path)
	if m == null:
		return false
	set_doc(m)
	return true


## OK, or an error code. Callers confirm first when `has_errors()`.
func save() -> Error:
	var e: Error = lib.save(doc)
	changed.emit()
	return e


func has_errors() -> bool:
	return MapValidator.has_errors(doc.validate())


## Unsaved-changes guard: true when New/Load/Exit must ask first.
func needs_confirm() -> bool:
	return doc.dirty


# --- play-test -------------------------------------------------------------------

## Mode ids the map lists that are registered.
func playtest_modes() -> Array[String]:
	var out: Array[String] = []
	for m: String in doc.meta.get("modes", []):
		if Registry.modes.has(m):
			out.append(m)
	return out


## Difficulty used for play-tests: medium when the map allows it, else its first one.
func playtest_difficulty() -> String:
	var l: Array = doc.meta.get("difficulties", [])
	return "medium" if l.is_empty() or "medium" in l else str(l[0])


## Solo match on this map (extra bots only if a mode ever needs more than one player). Map must be saved.
func playtest_cfg(mode_id: String, difficulty_id: String) -> Dictionary:
	var need: int = int(Registry.modes[mode_id]["min_players"])
	var map_id: String = str(doc.meta["id"])
	if need <= 1:
		return SoloSetupCfg.build(mode_id, map_id, difficulty_id, 1)
	return SoloSetupCfg.build_training(mode_id, map_id, difficulty_id, 1, need - 1, "medium")
