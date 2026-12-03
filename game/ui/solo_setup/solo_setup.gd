class_name SoloSetup
extends Control
## Solo setup screen: mode, map, difficulty, rounds. Emits `start_requested(cfg)` (a
## Match.configure dictionary) or `back_requested`. Built in code, keyboard navigable.

signal start_requested(cfg: Dictionary)
signal back_requested

var training: bool = false

var _options: MatchOptions
var _bots: SpinBox
var _bot_skill: OptionButton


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
	_options = MatchOptions.new(true, training)
	box.add_child(_options)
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
	_options.first_focus().grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		back_requested.emit()
		get_viewport().set_input_as_handled()


## The Match.configure dictionary for the current selection.
func current_cfg() -> Dictionary:
	var s: Dictionary = _options.settings()
	var extra: Dictionary = {"mode_values": s.get("mode_values", {})}
	if s.has("team_size"):
		extra["team_size"] = s["team_size"]
	if training:
		return SoloSetupCfg.build_training(s.mode_id, s.map_id, s.difficulty_id, s.rounds, int(_bots.value),
			["easy", "medium", "hard"][_bot_skill.selected], extra)
	return SoloSetupCfg.build(s.mode_id, s.map_id, s.difficulty_id, s.rounds, extra)


func _option(box: VBoxContainer, caption: String) -> OptionButton:
	var l := Label.new()
	l.text = caption
	box.add_child(l)
	var o := OptionButton.new()
	box.add_child(o)
	return o
