class_name SettingsTab
extends ScrollContainer
## Base of one settings tab: a scrolling VBox (`box`) plus small row builders.

var box: VBoxContainer


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 18)
	add_child(box)


## Slider with a label; `on_change(value)` is called while dragging / on keys.
func add_slider(text: String, lo: float, hi: float, step: float, value: float, on_change: Callable) -> HSlider:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 340.0
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.set_value_no_signal(value)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size.x = 420.0
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := Label.new()
	v.text = "%.2f" % value
	v.custom_minimum_size.x = 90.0
	s.value_changed.connect(func(x: float) -> void:
		v.text = "%.2f" % x
		on_change.call(x))
	row.add_child(s)
	row.add_child(v)
	box.add_child(row)
	return s


## Caption + dropdown row; `on_pick(index)`.
func add_choice(text: String, items: Array[String], selected: int, on_pick: Callable) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(it)
	o.select(selected)
	o.item_selected.connect(on_pick)
	box.add_child(UiKit.row(text, o))
	return o


func add_check(text: String, value: bool, on_toggle: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.set_pressed_no_signal(value)
	c.toggled.connect(on_toggle)
	box.add_child(c)
	return c
