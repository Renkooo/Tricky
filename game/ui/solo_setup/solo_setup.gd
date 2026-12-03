class_name SoloSetup
extends Control
## Solo setup screen: mode, map, difficulty, rounds. Emits `start_requested(cfg)` (a
## Match.configure dictionary) or `back_requested`. Built in code, keyboard navigable.

signal start_requested(cfg: Dictionary)
signal back_requested

var training: bool = false

var _mode: OptionButton
var _map: OptionButton
var _difficulty: OptionButton
var _rounds: HSlider
var _rounds_label: Label
var _extra: ModeOptionRows
var _bots: SpinBox
var _bot_skill: OptionButton
var _modes: Array[String] = []
var _maps: Array[String] = []  ## parallel to the map options after "Random"
var _difficulties: Array[String] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 420.0
	center.add_child(box)
	var title := Label.new()
	title.text = tr("TRAINING") if training else tr("PLAY_SOLO")
	title.add_theme_font_size_override("font_size", 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_modes.assign(Registry.modes.keys())
	_modes.sort()
	_mode = _option(box, tr("MODE"))
	for id in _modes:
		_mode.add_item(SoloSetupCfg.mode_name(id))
	_mode.item_selected.connect(_fill_maps)
	_mode.item_selected.connect(func(i: int) -> void: _extra.set_mode(Registry.modes[_modes[i]], training))
	_map = _option(box, tr("MAP"))
	_difficulties.assign(Registry.presets.keys())
	_difficulties.sort_custom(func(a: String, b: String) -> bool: return _diff_order(a) < _diff_order(b))
	_difficulty = _option(box, tr("DIFFICULTY"))
	for id in _difficulties:
		_difficulty.add_item(SoloSetupCfg.difficulty_name(id))
	_difficulty.select(maxi(_difficulties.find("medium"), 0))
	_extra = ModeOptionRows.new()
	box.add_child(_extra)
	_extra.set_mode(Registry.modes[_modes[0]], training)
	_rounds_label = Label.new()
	box.add_child(_rounds_label)
	_rounds = HSlider.new()
	_rounds.min_value = SoloSetupCfg.MIN_ROUNDS
	_rounds.max_value = SoloSetupCfg.MAX_ROUNDS
	_rounds.step = 1
	_rounds.value = SoloSetupCfg.DEFAULT_ROUNDS
	_rounds.value_changed.connect(func(_v: float) -> void: _update_rounds_label())
	box.add_child(_rounds)
	_update_rounds_label()
	if training:
		var bots_label := Label.new()
		bots_label.text = tr("BOTS")
		box.add_child(bots_label)
		_bots = SpinBox.new()
		_bots.min_value = 1
		_bots.max_value = 5
		_bots.value = 1
		box.add_child(_bots)
		_bot_skill = _option(box, tr("BOT_SKILL"))
		for label: String in [tr("DIFF_EASY"), tr("DIFF_MEDIUM"), tr("DIFF_HARD")]:
			_bot_skill.add_item(label)
		_bot_skill.select(1)
	var start := Button.new()
	start.text = tr("START")
	start.pressed.connect(func() -> void: start_requested.emit(current_cfg()))
	box.add_child(start)
	var back := Button.new()
	back.text = tr("BACK")
	back.pressed.connect(back_requested.emit)
	box.add_child(back)
	_fill_maps()
	_mode.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		back_requested.emit()
		get_viewport().set_input_as_handled()


## The Match.configure dictionary for the current selection.
func current_cfg() -> Dictionary:
	var map_idx: int = _map.selected
	var map_id: String = Match.RANDOM_MAP if map_idx <= 0 else _maps[map_idx - 1]
	if training:
		return SoloSetupCfg.build_training(_modes[_mode.selected], map_id,
			_difficulties[_difficulty.selected], int(_rounds.value), int(_bots.value),
			["easy", "medium", "hard"][_bot_skill.selected], _extra.values())
	return SoloSetupCfg.build(_modes[_mode.selected], map_id,
			_difficulties[_difficulty.selected], int(_rounds.value), _extra.values())


func _fill_maps(_idx: int = 0) -> void:
	_maps = Registry.maps_for_mode(_modes[_mode.selected])
	_map.clear()
	_map.add_item(tr("MAP_RANDOM"))
	for id in _maps:
		_map.add_item(String(Registry.maps[id].get("name", id)))


func _option(box: VBoxContainer, caption: String) -> OptionButton:
	var l := Label.new()
	l.text = caption
	box.add_child(l)
	var o := OptionButton.new()
	box.add_child(o)
	return o


func _update_rounds_label() -> void:
	_rounds_label.text = tr("ROUNDS_N") % int(_rounds.value)


func _diff_order(id: String) -> int:
	return ["easy", "medium", "hard"].find(id) if id in ["easy", "medium", "hard"] else 99
