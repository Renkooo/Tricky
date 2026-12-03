class_name EditorRightPanel
extends VBoxContainer
## Live validation list (errors red, warnings yellow) and the map library.

signal load_requested(path: String)
signal duplicate_requested(path: String)
signal delete_requested(path: String)

var ctrl: EditorController
var _valid := VBoxContainer.new()
var _list := ItemList.new()
var _items: Array[Dictionary] = []
var _btns: Array[Button] = []
var _note := Label.new()


func _init(c: EditorController) -> void:
	ctrl = c
	custom_minimum_size.x = 280
	var t := Label.new()
	t.text = "Validation"
	add_child(t)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.y = 200
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_valid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_valid)
	add_child(sc)
	var l := Label.new()
	l.text = "Map library"
	add_child(l)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(func(_i: int) -> void: _update_buttons())
	_list.item_activated.connect(func(i: int) -> void: load_requested.emit(_items[i]["path"]))
	add_child(_list)
	_note.text = "Read-only maps: duplicate, then edit the copy."
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD
	add_child(_note)
	var row := HBoxContainer.new()
	for spec: Array in [["Load", load_requested], ["Duplicate", duplicate_requested], ["Delete", delete_requested]]:
		var b := Button.new()
		b.text = spec[0]
		b.pressed.connect(func() -> void:
			var p: String = selected_path()
			if p != "":
				spec[1].emit(p))
		row.add_child(b)
		_btns.append(b)
	add_child(row)
	c.changed.connect(refresh_validation)
	refresh_validation()
	refresh_library()


func selected_path() -> String:
	var s: PackedInt32Array = _list.get_selected_items()
	return "" if s.is_empty() else str(_items[s[0]]["path"])


func refresh_validation() -> void:
	for c: Node in _valid.get_children():
		_valid.remove_child(c)
		c.queue_free()
	var msgs: Array[Dictionary] = ctrl.doc.validate()
	if msgs.is_empty():
		msgs = [{"level": "ok", "msg": "Map is valid."}]
	for m: Dictionary in msgs:
		var l := Label.new()
		l.text = str(m["msg"])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.custom_minimum_size.x = 250
		var lv: String = str(m["level"])
		l.add_theme_color_override("font_color", Color(1, 0.4, 0.4) if lv == "error"
				else Color(1, 0.85, 0.3) if lv == "warning" else Color(0.5, 1, 0.5))
		_valid.add_child(l)


func refresh_library() -> void:
	_list.clear()
	_items = ctrl.lib.list()
	for it: Dictionary in _items:
		_list.add_item("%s%s" % [it["name"], "" if it["editable"] else "  (read-only)"])
	_update_buttons()


func _update_buttons() -> void:
	var p: String = selected_path()
	_btns[0].disabled = p == ""
	_btns[1].disabled = p == ""
	_btns[2].disabled = p == "" or not ctrl.lib.is_editable(p)
