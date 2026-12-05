class_name EditorSettingsPanel
extends VBoxContainer
## The few map settings left in the editor: name, scenery and which modes the map is for.
## Rebuilt when the document changes from outside the panel (undo, load); edits made here keep the
## controls (and their focus). The name commits on Enter / focus loss.

var ctrl: EditorController
var _sig: int = 0
var _own_edit: bool = false  ## true while this panel applies an edit


func _init(c: EditorController) -> void:
	ctrl = c
	add_theme_constant_override("separation", 8)
	c.changed.connect(_on_changed)
	_rebuild()


func _on_changed() -> void:
	var s: int = _signature()
	if s == _sig:
		return
	if _own_edit:
		_sig = s
		return
	_rebuild.call_deferred()


func _signature() -> int:
	return hash([ctrl.doc.get_instance_id(), ctrl.doc.meta.get("name"), ctrl.doc.meta.get("background"),
			ctrl.doc.meta.get("modes")])


func _rebuild() -> void:
	var d: EditorMap = ctrl.doc
	_sig = _signature()
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	add_child(EditorUi.heading("Map"))
	_name(d)
	_scenery(d)
	add_child(EditorUi.heading("Game modes"))
	for m: String in Registry.modes:
		_mode(d, m)


func _apply(fn: Callable) -> void:
	_own_edit = true
	ctrl.edit("Edit properties", fn)
	_own_edit = false


func _name(d: EditorMap) -> void:
	var e := LineEdit.new()
	e.text = str(d.meta.get("name", ""))
	e.tooltip_text = "The name shown in the map list. The file name is made from it."
	e.max_length = 32
	var commit := func(t: String) -> void:
		if t != str(d.meta.get("name", "")):
			_apply(d.set_name.bind(t))
	e.text_submitted.connect(commit)
	e.focus_exited.connect(func() -> void: commit.call(e.text))
	add_child(EditorUi.row("Name", e))


## Backgrounds come from the ids the shipped maps use (there is no separate backgrounds list yet).
func _scenery(d: EditorMap) -> void:
	var ids: Array[String] = []
	for m: Dictionary in Registry.maps.values():
		var b: String = str(m.get("background", ""))
		if b != "" and b not in ids:
			ids.append(b)
	var cur: String = str(d.meta.get("background", ""))
	if cur not in ids:
		ids.append(cur)
	ids.sort()
	var o := OptionButton.new()
	o.tooltip_text = "The scenery behind the tower while playing."
	for i: int in ids.size():
		o.add_item(ids[i].replace("_", " ").capitalize())
	o.select(ids.find(cur))
	o.item_selected.connect(func(i: int) -> void: _apply(d.set_meta_value.bind("background", ids[i])))
	add_child(EditorUi.row("Scenery", o))


func _mode(d: EditorMap, mode: String) -> void:
	var c := CheckBox.new()
	c.text = HudFormat.mode_name(mode)
	var needs: Array = Registry.modes[mode].get("needs", [])
	c.tooltip_text = "Allow this map to be played in %s.%s" % [c.text,
			"" if needs.is_empty() else " It needs a %s line." % " and a ".join(needs)]
	c.set_pressed_no_signal(mode in d.meta.get("modes", []))
	c.toggled.connect(func(on: bool) -> void: _apply(d.toggle_in_list.bind("modes", mode, on)))
	add_child(c)
