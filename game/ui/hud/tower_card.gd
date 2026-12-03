class_name TowerCard
extends PanelContainer
## Info card of one tower (name, stat rows, and for the local player the next pieces).
## Dumb view: TowerCards feeds it text. Fonts shrink with the number of towers so cards never collide.

var _name: Label
var _rows: Label
var _preview: PiecePreview


func _init(local: bool, font_size: int) -> void:
	theme_type_variation = &"HudPanelLocal" if local else &"HudPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	_name = _label(font_size + 4)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.clip_text = true
	head.add_child(_name)
	if local:
		_preview = PiecePreview.new()
		_preview.cell_px = maxi(font_size / 2, 10)
		_preview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(_preview)
	_rows = _label(font_size)
	_rows.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_rows)


## `rows` is newline-joined text; `next` the upcoming piece kinds (local card only).
func show_info(player_name: String, rows: String, next: Array[int]) -> void:
	_name.text = player_name
	_rows.text = rows
	_rows.visible = rows != ""
	if _preview != null:
		_preview.set_kinds(next)


func _label(size: int) -> Label:
	var l := Label.new()
	l.theme_type_variation = &"HudLabel"
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
