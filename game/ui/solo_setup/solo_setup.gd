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
	UiKit.fill(self)
	var frame := ScreenFrame.new(tr("TRAINING") if training else tr("PLAY_SOLO"), 1000.0)
	add_child(frame)
	var box: VBoxContainer = frame.body
	_options = MatchOptions.new(true, training)
	box.add_child(_options)
	if training:
		_bots = SpinBox.new()
		_bots.min_value = 1
		_bots.max_value = SoloSetupCfg.MAX_BOTS
		_bots.value = 1
		box.add_child(UiKit.row(tr("BOTS"), _bots))
		_bot_skill = OptionButton.new()
		box.add_child(UiKit.row(tr("BOT_SKILL"), _bot_skill))
		for label: String in [tr("DIFF_EASY"), tr("DIFF_MEDIUM"), tr("DIFF_HARD")]:
			_bot_skill.add_item(label)
		_bot_skill.select(1)
	frame.footer.add_child(UiKit.button(tr("START"), func() -> void: start_requested.emit(current_cfg()), true))
	frame.footer.add_child(UiKit.button(tr("BACK"), back_requested.emit))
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

