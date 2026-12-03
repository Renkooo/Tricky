class_name RuleEditor
extends AcceptDialog
## Custom difficulty editor: one row per RuleSet field (SpinBox / CheckBox / LineEdit), generated
## from RuleFields. `open_with(values)` fills it; OK emits `applied(overrides)`.

signal applied(overrides: Dictionary)

var _inputs: Dictionary[String, Control] = {}


func _init() -> void:
	title = tr("CUSTOM_RULES")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(420, 400)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	add_child(scroll)
	for f in RuleFields.fields():
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = String(f.name).replace("_", " ").capitalize()
		l.custom_minimum_size.x = 200.0
		row.add_child(l)
		var c: Control = _make_input(int(f.type))
		row.add_child(c)
		box.add_child(row)
		_inputs[f.name] = c
	confirmed.connect(func() -> void: applied.emit(values()))


func open_with(overrides: Dictionary) -> void:
	for k: String in _inputs:
		if not overrides.has(k):
			continue
		var c: Control = _inputs[k]
		if c is SpinBox:
			(c as SpinBox).set_value_no_signal(float(overrides[k]))
		elif c is CheckBox:
			(c as CheckBox).set_pressed_no_signal(bool(overrides[k]))
		elif c is LineEdit:
			(c as LineEdit).text = str(overrides[k])
	popup_centered()


func values() -> Dictionary:
	var out: Dictionary = {}
	for k: String in _inputs:
		var c: Control = _inputs[k]
		if c is SpinBox:
			out[k] = (c as SpinBox).value
		elif c is CheckBox:
			out[k] = (c as CheckBox).button_pressed
		elif c is LineEdit:
			out[k] = (c as LineEdit).text
	return RuleFields.clean(out)


func _make_input(type: int) -> Control:
	if type == TYPE_BOOL:
		return CheckBox.new()
	if type == TYPE_STRING:
		var le := LineEdit.new()
		le.custom_minimum_size.x = 160.0
		return le
	var s := SpinBox.new()
	s.min_value = -1000.0
	s.max_value = 1000.0
	s.allow_greater = true
	s.allow_lesser = true
	s.step = 1.0 if type == TYPE_INT else 0.01
	s.custom_minimum_size.x = 160.0
	return s
