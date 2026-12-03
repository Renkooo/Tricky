class_name PresetBar
extends HFlowContainer  # wraps to a second row only when narrow
## Host panel row: name field + Save, saved-presets dropdown + Load / Delete (user://match_presets.cfg).
## Emits requests; the lobby screen owns the setup and applies a loaded preset.

signal save_requested(preset_name: String)
signal load_requested(preset_name: String)

var _name: LineEdit
var _pick: OptionButton
var _buttons: Array[Button] = []
var path: String = MatchPresets.PATH


func _init() -> void:
	_name = LineEdit.new()
	_name.placeholder_text = tr("PRESET_NAME")
	_name.max_length = MatchPresets.MAX_NAME_LEN
	_name.custom_minimum_size.x = 200.0
	add_theme_constant_override("h_separation", 8)
	add_child(_name)
	_button(tr("PRESET_SAVE"), func() -> void:
		save_requested.emit(_name.text)
		refresh())
	_pick = OptionButton.new()
	_pick.custom_minimum_size.x = 120.0
	add_child(_pick)
	_button(tr("PRESET_LOAD"), func() -> void:
		if _pick.selected >= 0:
			load_requested.emit(_pick.get_item_text(_pick.selected)))
	_button(tr("PRESET_DELETE"), func() -> void:
		if _pick.selected >= 0:
			MatchPresets.delete_preset(_pick.get_item_text(_pick.selected), path)
			refresh())
	refresh()


func refresh() -> void:
	_pick.clear()
	for n in MatchPresets.names(path):
		_pick.add_item(n)


func set_readonly(v: bool) -> void:
	_name.editable = not v
	_pick.disabled = v
	for b in _buttons:
		b.disabled = v


func _button(text: String, on_press: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 56.0
	b.pressed.connect(on_press)
	add_child(b)
	_buttons.append(b)
