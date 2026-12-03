class_name CosmeticsSection
extends VBoxContainer
## Profile picker: character carousel (big animated preview), block-style tiles, accent colours.
## Reads / writes Settings [player] character / skin / color (hex). Everything is focusable buttons.

const STAGE := Vector2(220, 220)

var character: String = Cosmetics.DEFAULT_CHARACTER
var skin: String = Cosmetics.DEFAULT_SKIN
var color_hex: String = ""

var _stage: Control
var _view: CharacterView
var _name: Label
var _skin_buttons: Array[Button] = []
var _color_buttons: Array[Button] = []


func _ready() -> void:
	character = Cosmetics.valid_character(str(Settings.get_value("player", "character", character)))
	skin = Cosmetics.valid_skin(str(Settings.get_value("player", "skin", skin)))
	var pal: Array[Color] = Cosmetics.colors()
	color_hex = str(Settings.get_value("player", "color", pal[0].to_html(false)))
	if _color_index() < 0:
		color_hex = pal[0].to_html(false)
	var top := HBoxContainer.new()  # carousel left, skins + colours right: fits without scrolling
	top.add_theme_constant_override("separation", 32)
	add_child(top)
	_build_carousel(top)
	var side := VBoxContainer.new()
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(side)
	_caption("PROFILE_SKIN", side)
	var skins := HBoxContainer.new()
	side.add_child(skins)
	var group := ButtonGroup.new()
	for id in Cosmetics.ids("s"):
		var b := _toggle(group, skins)
		b.custom_minimum_size = Vector2(96, 96)
		b.tooltip_text = String(Cosmetics.data("s", id).get("name", id))
		b.pressed.connect(set_skin.bind(id))
		_skin_buttons.append(b)
	_caption("PROFILE_COLOR", side)
	var colors := HBoxContainer.new()
	side.add_child(colors)
	var cgroup := ButtonGroup.new()
	for c: Color in Cosmetics.colors():
		var b := _toggle(cgroup, colors)
		b.custom_minimum_size = Vector2(64, 64)
		var chip := ColorRect.new()
		chip.color = c
		chip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(chip)
		b.pressed.connect(set_color.bind(c.to_html(false)))
		_color_buttons.append(b)
	_refresh()


## Carousel step (-1 / +1); wraps around.
func step_character(dir: int) -> void:
	var ids: Array[String] = Cosmetics.ids("c")
	character = ids[posmod(ids.find(character) + dir, ids.size())]
	Settings.set_value("player", "character", character)
	_refresh()


func set_skin(id: String) -> void:
	skin = Cosmetics.valid_skin(id)
	Settings.set_value("player", "skin", skin)
	_refresh()


func set_color(hex: String) -> void:
	color_hex = hex
	Settings.set_value("player", "color", hex)
	_refresh()


func _build_carousel(parent: Control) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(row)
	var left := Button.new()
	left.text = "<"
	left.pressed.connect(step_character.bind(-1))
	row.add_child(left)
	var mid := VBoxContainer.new()
	row.add_child(mid)
	_stage = Control.new()
	_stage.custom_minimum_size = STAGE
	mid.add_child(_stage)
	_name = Label.new()
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(_name)
	var right := Button.new()
	right.text = ">"
	right.pressed.connect(step_character.bind(1))
	row.add_child(right)
	for b: Button in [left, right]:
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size = Vector2(72, 72)


func _toggle(group: ButtonGroup, parent: Control) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = group
	parent.add_child(b)
	return b


func _caption(key: String, parent: Control) -> void:
	var l := Label.new()
	l.text = tr(key)
	parent.add_child(l)


func _color_index() -> int:
	var hex: Array = Cosmetics.colors().map(func(c: Color) -> String: return c.to_html(false))
	return hex.find(color_hex)


func _refresh() -> void:
	var col := Cosmetics.valid_color(color_hex)
	if _view != null:
		_stage.remove_child(_view)
		_view.queue_free()
	_view = Cosmetics.make_character(character, col)
	_view.scale = Vector2.ONE * 1.9
	_view.position = Vector2(STAGE.x * 0.5, STAGE.y - 8.0)
	_stage.add_child(_view)
	_name.text = String(Cosmetics.data("c", character).get("name", character))
	var ids: Array[String] = Cosmetics.ids("s")
	for i in _skin_buttons.size():
		_skin_buttons[i].set_pressed_no_signal(ids[i] == skin)
		for c in _skin_buttons[i].get_children():
			_skin_buttons[i].remove_child(c)
			c.queue_free()
		var p: Control = Cosmetics.preview_skin(ids[i], col)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.position = Vector2(12, 12)
		p.scale = Vector2.ONE * 0.9
		_skin_buttons[i].add_child(p)
	for i in _color_buttons.size():
		_color_buttons[i].set_pressed_no_signal(i == _color_index())
