class_name MapEditor
extends Control
## Map editor screen: top bar (file actions, undo/redo, PLAY-TEST), tools on the left, canvas in the
## middle, map settings + checks on the right. Logic lives in EditorController; this node only
## wires widgets and dialogs.

const FONT_SIZE := 24

var ctrl: EditorController
var canvas: EditorCanvas
var _undo_btn: Button
var _redo_btn: Button
var _picker: EditorMapPicker
var _confirm := ConfirmationDialog.new()
var _alert := AcceptDialog.new()
var _play := ConfirmationDialog.new()
var _play_mode := OptionButton.new()
var _on_confirm: Callable = Callable()


func _ready() -> void:
	UiKit.fill(self)
	theme = Theme.new()  # compact text for this dense tool; the rest of the look comes from the game theme
	theme.default_font_size = FONT_SIZE
	ctrl = EditorController.new(EditorSession.take())
	ctrl.changed.connect(_refresh_buttons)
	add_child(MenuBackdrop.new())
	_build_dialogs()
	var margin := MarginContainer.new()
	UiKit.fill(margin)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)
	root.add_child(_toolbar())
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	body.add_child(_card(EditorToolsPanel.new(ctrl, func() -> void: ctrl.edit("Clear", ctrl.doc.clear)), 260))
	canvas = EditorCanvas.new(ctrl)
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(canvas)
	var side := VBoxContainer.new()
	side.add_child(EditorSettingsPanel.new(ctrl))
	side.add_child(HSeparator.new())
	side.add_child(EditorProblemsPanel.new(ctrl))
	body.add_child(_card(side, 340))
	_refresh_buttons()


func _card(content: Control, width: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size.x = width
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	p.add_child(sc)
	return p


func _toolbar() -> Control:
	var card := PanelContainer.new()
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	card.add_child(bar)
	var title := UiKit.label("Map editor", &"HeaderLabel")
	title.add_theme_font_size_override("font_size", 36)
	bar.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	_btn(bar, "New", "Start a fresh map.", func() -> void: _guard(ctrl.new_map))
	_btn(bar, "Open", "Open a saved map, or duplicate / delete one.", _picker.show_library)
	_undo_btn = _btn(bar, "Undo", "Take back the last change (Ctrl+Z).", ctrl.undo)
	_redo_btn = _btn(bar, "Redo", "Bring back the change you just undid (Ctrl+Y).", ctrl.redo)
	_btn(bar, "Save", "Save the map so it can be played (Ctrl+S).", _on_save)
	_btn(bar, "Play-test", "Save and play this map alone, right now. You come back here afterwards.", _on_playtest, true)
	_btn(bar, "Exit", "Leave the editor and go back to the main menu.", func() -> void: _guard(_exit))
	return card


func _btn(parent: Control, text: String, tip: String, fn: Callable, primary: bool = false) -> Button:
	var b: Button = EditorUi.button(text, tip, fn, primary)
	parent.add_child(b)
	return b


func _build_dialogs() -> void:
	_picker = EditorMapPicker.new(ctrl.lib)
	_picker.open_requested.connect(func(p: String) -> void: _load(p))
	_picker.duplicate_requested.connect(_duplicate)
	_picker.delete_requested.connect(_delete)
	_confirm.confirmed.connect(func() -> void: _on_confirm.call())
	_play.title = "Play-test"
	_play.ok_button_text = "Start"
	_play.get_ok_button().tooltip_text = "Save the map and start the play-test."
	_play_mode.tooltip_text = "Which game mode to try this map in."
	_play.add_child(_play_mode)
	_play.confirmed.connect(func() -> void: _start_playtest(str(_play_mode.get_item_metadata(_play_mode.selected))))
	for d: Window in [_picker, _confirm, _alert, _play]:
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
		_ask("You have unsaved changes. Discard them?", fn)
	else:
		fn.call()


func _load(path: String) -> void:
	_guard(func() -> void:
		if not ctrl.load_path(path):
			_say("This map could not be opened."))


func _exit() -> void:
	var main: Node = get_parent()
	if main.has_method("show_screen") and "MAIN_MENU" in main:
		main.show_screen(main.MAIN_MENU)
	else:
		get_tree().quit()


func _on_save() -> void:
	if ctrl.has_errors():
		_ask("This map still has problems, so the game will not offer it. Save anyway?", _save)
	else:
		_save()


func _save() -> bool:
	var e: Error = ctrl.save()
	if e != OK:
		_say("The map could not be saved (%s)." % error_string(e))
		return false
	_picker.refresh()
	return true


func _on_playtest() -> void:
	if ctrl.has_errors():
		_say("Fix the problems listed under Checks first.")
		return
	var modes: Array[String] = ctrl.playtest_modes()
	if modes.is_empty():
		_say("Tick at least one game mode first.")
	elif modes.size() == 1:
		_start_playtest(modes[0])
	else:
		_play_mode.clear()
		for m: String in modes:
			_play_mode.add_item(HudFormat.mode_name(m))
			_play_mode.set_item_metadata(_play_mode.item_count - 1, m)
		_play.popup_centered()


func _start_playtest(mode_id: String) -> void:
	if not _save():  # the match reads the map from Registry, so it must be saved
		return
	EditorSession.start_playtest(get_tree(), ctrl, ctrl.playtest_cfg(mode_id, ctrl.playtest_difficulty()))


func _duplicate(path: String) -> void:
	var base: String = path.get_file().get_basename() + "_copy"
	var id: String = base
	var n: int = 2
	while Registry.maps.has(id):
		id = "%s%d" % [base, n]
		n += 1
	if ctrl.lib.duplicate(path, id) == "":
		_say("The map could not be duplicated.")
	_picker.refresh()


func _delete(path: String) -> void:
	_ask("Delete %s for good?" % path.get_file().get_basename(), func() -> void:
		ctrl.lib.delete(path)
		_picker.refresh())


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_X and not e.is_command_or_control_pressed():
		ctrl.set_laser_axis(MapLasers.V if ctrl.laser_axis == MapLasers.H else MapLasers.H)
		get_viewport().set_input_as_handled()
		return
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
