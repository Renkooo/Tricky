class_name EditorCommandStack
extends RefCounted
## Undo/redo for an EditorMap. Each command stores the document before/after (maps are small).
## A paint drag = begin_group() ... end_group() -> one undo step.

const MAX_STEPS: int = 200

var doc: EditorMap
var _undo: Array[Dictionary] = []  ## {label, before, after}
var _redo: Array[Dictionary] = []
var _group_before: Dictionary = {}
var _group_label: String = ""
var _grouping: bool = false


func _init(d: EditorMap) -> void:
	doc = d


## Runs `edit` (a callable that changes doc) as one undoable command.
func edit(label: String, edit_fn: Callable) -> void:
	if _grouping:
		edit_fn.call()
		return
	var before: Dictionary = doc.to_dict()
	edit_fn.call()
	_push(label, before, doc.to_dict())


func begin_group(label: String) -> void:
	if _grouping:
		return
	_grouping = true
	_group_label = label
	_group_before = doc.to_dict()


func end_group() -> void:
	if not _grouping:
		return
	_grouping = false
	_push(_group_label, _group_before, doc.to_dict())


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func undo() -> bool:
	if _grouping or _undo.is_empty():
		return false
	var c: Dictionary = _undo.pop_back()
	_restore(c["before"])
	_redo.append(c)
	return true


func redo() -> bool:
	if _grouping or _redo.is_empty():
		return false
	var c: Dictionary = _redo.pop_back()
	_restore(c["after"])
	_undo.append(c)
	return true


func clear() -> void:
	_undo.clear()
	_redo.clear()


func _push(label: String, before: Dictionary, after: Dictionary) -> void:
	if before == after:
		return
	_undo.append({"label": label, "before": before, "after": after})
	if _undo.size() > MAX_STEPS:
		_undo.pop_front()
	_redo.clear()


## Restores a snapshot, keeping the hand-edited-id and auto-spawn flags.
func _restore(snap: Dictionary) -> void:
	var edited: bool = doc.id_edited
	var auto: bool = doc.auto_spawns
	doc.from_dict(snap)
	doc.id_edited = edited
	doc.auto_spawns = auto
	doc.dirty = true
