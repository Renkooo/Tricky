class_name EditorMapPicker
extends ConfirmationDialog
## "Open map" dialog: the map library with Open / Duplicate / Delete.

signal open_requested(path: String)
signal duplicate_requested(path: String)
signal delete_requested(path: String)

var lib: MapLibrary
var _list := ItemList.new()
var _items: Array[Dictionary] = []
var _dup: Button
var _del: Button


func _init(l: MapLibrary) -> void:
	lib = l
	title = "Open map"
	ok_button_text = "Open"
	min_size = Vector2i(640, 640)
	get_ok_button().tooltip_text = "Open the selected map in the editor."
	_list.tooltip_text = "All maps. Double-click one to open it. Built-in maps are read-only: duplicate them to change them."
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(func(_i: int) -> void: _update())
	_list.item_activated.connect(func(_i: int) -> void: _emit(open_requested))
	add_child(_list)
	_dup = add_button("Duplicate", false, "dup")
	_dup.tooltip_text = "Make an editable copy of the selected map."
	_del = add_button("Delete", false, "del")
	_del.tooltip_text = "Delete the selected map for good. Built-in maps cannot be deleted."
	confirmed.connect(func() -> void: _emit(open_requested))
	custom_action.connect(func(a: StringName) -> void:
		_emit(duplicate_requested if a == &"dup" else delete_requested))


func selected_path() -> String:
	var s: PackedInt32Array = _list.get_selected_items()
	return "" if s.is_empty() else str(_items[s[0]]["path"])


func show_library() -> void:
	refresh()
	popup_centered()


func refresh() -> void:
	_list.clear()
	_items = lib.list()
	for it: Dictionary in _items:
		_list.add_item("%s%s" % [it["name"], "" if it["editable"] else "  (built-in)"])
	_update()


func _emit(sig: Signal) -> void:
	var p: String = selected_path()
	if p != "":
		sig.emit(p)


func _update() -> void:
	var p: String = selected_path()
	get_ok_button().disabled = p == ""
	_dup.disabled = p == ""
	_del.disabled = p == "" or not lib.is_editable(p)
