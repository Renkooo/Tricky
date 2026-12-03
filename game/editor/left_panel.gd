class_name EditorLeftPanel
extends ScrollContainer
## Map properties: name/id/background/grid/modes/difficulties/modifiers/mode values.
## Rebuilt whenever the document content changes (text fields commit on Enter / focus loss).

const DIFFICULTIES: Array[String] = ["easy", "medium", "hard"]

var ctrl: EditorController
var _box := VBoxContainer.new()
var _sig: int = 0


func _init(c: EditorController) -> void:
	ctrl = c
	custom_minimum_size.x = 260
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_box)
	c.changed.connect(_on_changed)
	_rebuild()


func _on_changed() -> void:
	var s: int = hash([ctrl.doc.get_instance_id(), ctrl.doc.meta, ctrl.doc.w, ctrl.doc.h])
	if s != _sig:
		_rebuild.call_deferred()


func _rebuild() -> void:
	var d: EditorMap = ctrl.doc
	_sig = hash([d.get_instance_id(), d.meta, d.w, d.h])
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_text("Name", str(d.meta.get("name", "")), func(t: String) -> void: _apply(d.set_name.bind(t)))
	_text("Id", str(d.meta.get("id", "")), func(t: String) -> void: _apply(d.set_id.bind(t)))
	_text("Author", str(d.meta.get("author", "")), func(t: String) -> void: _apply(d.set_meta_value.bind("author", t)))
	_background(d)
	_num("Grid width", d.w, 6, 16, 1, func(v: float) -> void: _apply(d.set_grid.bind(int(v), d.h)))
	_num("Grid height", d.h, 20, 60, 1, func(v: float) -> void: _apply(d.set_grid.bind(d.w, int(v))))
	_title("Modes")
	for m: String in Registry.modes:
		_check(HudFormat.mode_name(m), m in d.meta.get("modes", []),
				func(on: bool) -> void: _apply(d.toggle_in_list.bind("modes", m, on)))
	_title("Difficulties")
	for df in DIFFICULTIES:
		_check(df.capitalize(), df in d.meta.get("difficulties", []),
				func(on: bool) -> void: _apply(d.toggle_in_list.bind("difficulties", df, on)))
	_title("Modifiers")
	for k: String in ["wind", "gravity_tilt"]:
		_slider(k, float(d.meta.get("modifiers", {}).get(k, 0.0)),
				func(v: float) -> void: _apply(d.set_modifier.bind(k, v)))
	for m: String in d.meta.get("modes", []):
		_mode_values(d, m)


func _apply(fn: Callable) -> void:
	ctrl.edit("Edit properties", fn)


func _mode_values(d: EditorMap, mode: String) -> void:
	var defs: Dictionary = Registry.modes.get(mode, {}).get("defaults", {})
	var cur: Dictionary = d.meta.get("mode_values", {}).get(mode, {})
	var shown: bool = false
	for key: String in defs:
		var v: Variant = cur.get(key, defs[key])
		var setter := func(x: Variant) -> void: _apply(d.set_mode_value.bind(mode, key, x))
		if typeof(defs[key]) in [TYPE_INT, TYPE_FLOAT]:
			shown = _title_once(shown, mode)
			_num(key, float(v), 0, 1000, 1 if typeof(defs[key]) == TYPE_INT else 0.05,
					func(x: float) -> void: setter.call(int(x) if typeof(defs[key]) == TYPE_INT else x))
		elif typeof(defs[key]) == TYPE_STRING:
			shown = _title_once(shown, mode)
			_text(key, str(v), setter)
		elif typeof(defs[key]) == TYPE_BOOL:
			shown = _title_once(shown, mode)
			_check(key, bool(v), setter)


func _title_once(shown: bool, mode: String) -> bool:
	if not shown:
		_title("%s values" % HudFormat.mode_name(mode))
	return true


# --- widget helpers ------------------------------------------------------------

func _title(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", Color(0.7, 0.85, 1))
	_box.add_child(l)


func _row(label: String, w: Control) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 90
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(w)
	_box.add_child(h)


func _text(label: String, v: String, on_commit: Callable) -> void:
	var e := LineEdit.new()
	e.text = v
	e.text_submitted.connect(on_commit)
	e.focus_exited.connect(func() -> void:
		if e.text != v:
			on_commit.call(e.text))
	_row(label, e)


func _num(label: String, v: float, lo: float, hi: float, step: float, on_change: Callable) -> void:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.set_value_no_signal(v)
	s.value_changed.connect(on_change)
	_row(label, s)


func _slider(label: String, v: float, on_change: Callable) -> void:
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.05
	s.set_value_no_signal(v)
	s.value_changed.connect(on_change)
	_row(label, s)


func _check(label: String, on: bool, on_toggle: Callable) -> void:
	var c := CheckBox.new()
	c.text = label
	c.set_pressed_no_signal(on)
	c.toggled.connect(on_toggle)
	_box.add_child(c)


## No thumbnails/backgrounds data exist yet: choose among ids used by maps (+ the current one).
func _background(d: EditorMap) -> void:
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
	for i in ids.size():
		o.add_item(ids[i])
	o.select(ids.find(cur))
	o.item_selected.connect(func(i: int) -> void: _apply(d.set_meta_value.bind("background", ids[i])))
	_row("Background", o)
