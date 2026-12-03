class_name MapEditor
extends Control
## Map editor screen: toolbar + left properties + canvas + right validation/library. Logic lives in
## EditorController; this node only wires widgets and dialogs.

var ctrl: EditorController
var canvas: EditorCanvas
var right: EditorRightPanel
var _undo_btn: Button
var _redo_btn: Button
var _confirm := ConfirmationDialog.new()
var _alert := AcceptDialog.new()
var _play := ConfirmationDialog.new()
var _play_mode := OptionButton.new()
var _play_diff := OptionButton.new()
var _on_confirm: Callable = Callable()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	ctrl = EditorController.new(EditorSession.take())
	ctrl.changed.connect(_refresh_buttons)
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.11, 0.14)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	root.add_child(_toolbar())
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	body.add_child(EditorLeftPanel.new(ctrl))
	canvas = EditorCanvas.new(ctrl)
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(canvas)
	right = EditorRightPanel.new(ctrl)
	right.load_requested.connect(func(p: String) -> void: _guard(func() -> void: _load(p)))
	right.duplicate_requested.connect(_duplicate)
	right.delete_requested.connect(_delete)
	body.add_child(right)
	_build_dialogs()
	_refresh_buttons()


func _toolbar() -> Control:
	var bar := HFlowContainer.new()
	var group := ButtonGroup.new()
	for i: int in EditorController.TOOL_NAMES.size():
		var b := Button.new()
		b.text = EditorController.TOOL_NAMES[i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == ctrl.tool
		b.pressed.connect(ctrl.set_tool.bind(i))
		bar.add_child(b)
	_btn(bar, "Mirror", func() -> void: ctrl.edit("Mirror", ctrl.doc.mirror))
	_btn(bar, "Clear", func() -> void: ctrl.edit("Clear", ctrl.doc.clear))
	_btn(bar, "Shift up", func() -> void: ctrl.edit("Shift", ctrl.doc.shift.bind(1)))
	_btn(bar, "Shift down", func() -> void: ctrl.edit("Shift", ctrl.doc.shift.bind(-1)))
	_undo_btn = _btn(bar, "Undo", ctrl.undo)
	_redo_btn = _btn(bar, "Redo", ctrl.redo)
	_btn(bar, "Play-test", _on_playtest)
	_btn(bar, "Save", _on_save)
	var nm := MenuButton.new()
	nm.text = "New from preset"
	var pop: PopupMenu = nm.get_popup()
	pop.add_item("Empty map", 0)
	for i: int in EditorPresets.names().size():
		pop.add_item(EditorPresets.names()[i], i + 1)
	pop.id_pressed.connect(func(id: int) -> void: _guard(_new.bind(id)))
	bar.add_child(nm)
	_btn(bar, "Exit", func() -> void: _guard(_exit))
	return bar


func _btn(parent: Control, text: String, fn: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(fn)
	parent.add_child(b)
	return b


func _build_dialogs() -> void:
	_confirm.confirmed.connect(func() -> void: _on_confirm.call())
	_play.title = "Play-test"
	_play.ok_button_text = "Start"
	var v := VBoxContainer.new()
	v.add_child(_play_mode)
	v.add_child(_play_diff)
	_play.add_child(v)
	_play.confirmed.connect(_start_playtest)
	for d: Window in [_confirm, _alert, _play]:
		add_child(d)


func _ask(text: String, fn: Callable) -> void:
	_confirm.dialog_text = text
	_on_confirm = fn
	_confirm.popup_centered()


func _say(text: String) -> void:
	_alert.dialog_text = text
	_alert.popup_centered()


func _refresh_buttons() -> void:
	if _undo_btn:
		_undo_btn.disabled = not ctrl.stack.can_undo()
		_redo_btn.disabled = not ctrl.stack.can_redo()


## Runs `fn` now, or after the user agrees to discard unsaved changes.
func _guard(fn: Callable) -> void:
	if ctrl.needs_confirm():
		_ask("Discard unsaved changes?", fn)
	else:
		fn.call()


func _new(id: int) -> void:
	if id == 0:
		ctrl.set_doc(EditorMap.new_default())
	else:
		ctrl.new_from_preset(id - 1)


func _load(path: String) -> void:
	if not ctrl.load_path(path):
		_say("Could not load %s" % path)


func _exit() -> void:
	var main: Node = get_parent()
	if main.has_method("show_screen") and "MAIN_MENU" in main:
		main.show_screen(main.MAIN_MENU)
	else:
		get_tree().quit()


func _on_save() -> void:
	if ctrl.has_errors():
		_ask("The map has validation errors; the game will skip it. Save anyway?", _save)
	else:
		_save()


func _save() -> bool:
	var e: Error = ctrl.save()
	if e != OK:
		_say("Save failed: %s" % error_string(e))
		return false
	right.refresh_library()
	return true


func _on_playtest() -> void:
	if ctrl.has_errors():
		_say("Fix the validation errors before play-testing.")
		return
	var modes: Array[String] = ctrl.playtest_modes()
	if modes.is_empty():
		_say("Tick at least one mode first.")
		return
	_play_mode.clear()
	for m: String in modes:
		_play_mode.add_item(m)
	_play_diff.clear()
	for df: String in ctrl.doc.meta.get("difficulties", ["medium"]):
		_play_diff.add_item(df)
	_play.popup_centered()


func _start_playtest() -> void:
	if not _save():  # the match reads the map from Registry, so it must be saved
		return
	var cfg: Dictionary = ctrl.playtest_cfg(_play_mode.get_item_text(_play_mode.selected),
			_play_diff.get_item_text(_play_diff.selected))
	EditorSession.start_playtest(get_tree(), ctrl, cfg)


func _duplicate(path: String) -> void:
	var base: String = path.get_file().get_basename() + "_copy"
	var id: String = base
	var n: int = 2
	while Registry.maps.has(id):
		id = "%s%d" % [base, n]
		n += 1
	if ctrl.lib.duplicate(path, id) == "":
		_say("Duplicate failed.")
	right.refresh_library()


func _delete(path: String) -> void:
	_ask("Delete %s permanently?" % path.get_file(), func() -> void:
		ctrl.lib.delete(path)
		right.refresh_library())


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.is_command_or_control_pressed():
		if e.keycode == KEY_Z and e.shift_pressed or e.keycode == KEY_Y:
			ctrl.redo()
		elif e.keycode == KEY_Z:
			ctrl.undo()
		elif e.keycode == KEY_S:
			_on_save()
		else:
			return
		get_viewport().set_input_as_handled()
