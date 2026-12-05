class_name ControlsTab
extends SettingsTab
## Key rebinding (2 slots per action), conflict highlight, reset, DAS / ARR sliders.
## Key slots + controller slots (PadBinding). Click a slot -> "press a key/button";
## Esc cancels, Backspace clears the slot.

const CONFLICT_COLOR := Color(1.0, 0.4, 0.3)

var _slots: Dictionary[String, Array] = {}  ## action -> [Button, Button]
var _names: Dictionary[String, Label] = {}
var _warn: Label
var _table: GridContainer
var _pad_slots: Dictionary[String, Array] = {}  ## action -> [Button, Button]
var _capture: Array = []  ## [action, slot, is_pad] while waiting for a key / button


func _ready() -> void:
	add_slider(tr("CTRL_DAS"), 0.05, 0.4, 0.01, Settings.das_delay(),
			func(v: float) -> void: Settings.set_value("input", "das", v))
	add_slider(tr("CTRL_ARR"), 0.01, 0.15, 0.01, Settings.arr_interval(),
			func(v: float) -> void: Settings.set_value("input", "arr", v))
	_warn = Label.new()
	_warn.add_theme_color_override("font_color", CONFLICT_COLOR.darkened(0.2))
	box.add_child(_warn)
	box.add_child(UiKit.button(tr("CTRL_RESET_ALL"), func() -> void:
		Settings.reset_all_keys()
		refresh()))
	box.add_child(UiKit.button(tr("CTRL_RESET_PAD"), func() -> void:
		Settings.reset_all_pad()
		refresh()))
	box.add_child(HSeparator.new())
	_table = GridContainer.new()  # action | key 1 | key 2 | pad 1 | pad 2 | reset
	_table.columns = 2 + Settings.MAX_KEYS_PER_ACTION + PadBinding.MAX_PER_ACTION
	_table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_table)
	_add_header()
	for action: String in Settings.DEFAULT_KEYS:
		_add_action_row(action)
	refresh()


func _add_header() -> void:
	for col in _table.columns:
		var h := Label.new()
		if col == 1:
			h.text = tr("CTRL_KEYBOARD")
		elif col == 1 + Settings.MAX_KEYS_PER_ACTION:
			h.text = tr("CTRL_CONTROLLER")
		_table.add_child(h)


func _add_action_row(action: String) -> void:
	var l := Label.new()
	l.text = tr("ACTION_" + action.to_upper())
	l.custom_minimum_size.x = 380.0
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_table.add_child(l)
	_names[action] = l
	_slots[action] = []
	for slot in Settings.MAX_KEYS_PER_ACTION:
		var b := Button.new()
		b.custom_minimum_size = Vector2(140, 56)
		b.pressed.connect(begin_capture.bind(action, slot))
		_table.add_child(b)
		_slots[action].append(b)
	_pad_slots[action] = []
	for slot in PadBinding.MAX_PER_ACTION:
		var b := Button.new()
		b.custom_minimum_size = Vector2(140, 56)
		b.pressed.connect(begin_capture.bind(action, slot, true))
		_table.add_child(b)
		_pad_slots[action].append(b)
	var r := Button.new()
	r.text = tr("CTRL_RESET")
	r.custom_minimum_size.y = 56.0
	r.pressed.connect(func() -> void:
		Settings.reset_action(action)
		refresh())
	_table.add_child(r)


## Updates the slot captions, highlights conflicting actions and the warning line.
func refresh() -> void:
	var bad: Dictionary = Settings.conflicts()
	var bad_actions: Dictionary = {}
	for k: int in bad:
		for a: String in bad[k]:
			bad_actions[a] = true
	for action: String in _slots:
		var keys: Array = Settings.keys_of(action)
		for i in Settings.MAX_KEYS_PER_ACTION:
			(_slots[action][i] as Button).text = OS.get_keycode_string(keys[i] as Key) \
					if i < keys.size() else "-"
		var codes: Array = Settings.pad_of(action)
		for i in PadBinding.MAX_PER_ACTION:
			(_pad_slots[action][i] as Button).text = PadBinding.label(str(codes[i])) if i < codes.size() else "-"
		_names[action].add_theme_color_override("font_color", CONFLICT_COLOR.darkened(0.2) if bad_actions.has(action) else Color("3b2a1c"))
	_warn.text = tr("CTRL_CONFLICT") if not bad.is_empty() else ""


func begin_capture(action: String, slot: int, is_pad: bool = false) -> void:
	_capture = [action, slot, is_pad]
	((_pad_slots if is_pad else _slots)[action][slot] as Button).text = tr("CTRL_PRESS_BTN" if is_pad else "CTRL_PRESS_KEY")


## Applies one captured key to the pending slot (Esc cancels, Backspace clears). Public for tests.
func capture_key(keycode: int) -> void:
	if _capture.is_empty() or _capture[2]:
		return
	var action: String = _capture[0]
	var slot: int = _capture[1]
	_capture = []
	if keycode != KEY_ESCAPE:
		var keys: Array = Settings.keys_of(action).duplicate()
		if keycode == KEY_BACKSPACE:
			if slot < keys.size():
				keys.remove_at(slot)
		elif slot < keys.size():
			keys[slot] = keycode
		else:
			keys.append(keycode)
		Settings.set_keys(action, keys)
	refresh()


## Applies a captured pad binding string to the pending pad slot; "" clears it. Public for tests.
func capture_pad(code: String) -> void:
	if _capture.is_empty() or not _capture[2]:
		return
	var action: String = _capture[0]
	var slot: int = _capture[1]
	_capture = []
	var codes: Array = Settings.pad_of(action).duplicate()
	if code.is_empty():
		if slot < codes.size():
			codes.remove_at(slot)
	elif slot < codes.size():
		codes[slot] = code
	else:
		codes.append(code)
	Settings.set_pad(action, codes)
	refresh()


func is_capturing() -> bool:
	return not _capture.is_empty()


func _input(event: InputEvent) -> void:
	if _capture.is_empty():
		return
	if _capture[2]:  # waiting for a pad button / stick direction
		if event is InputEventKey and event.pressed and not event.echo:
			get_viewport().set_input_as_handled()
			if (event as InputEventKey).physical_keycode == KEY_BACKSPACE:
				capture_pad("")
			elif (event as InputEventKey).physical_keycode == KEY_ESCAPE:
				_capture = []
				refresh()
			return
		var code := PadBinding.from_event(event)
		if code != "":
			get_viewport().set_input_as_handled()
			capture_pad(code)
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	capture_key((event as InputEventKey).physical_keycode)
