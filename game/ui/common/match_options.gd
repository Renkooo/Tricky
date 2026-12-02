class_name MatchOptions
extends VBoxContainer
## Mode / map / difficulty / rounds controls (lobby host panel). `changed` fires on user input;
## `settings()` is the LobbyState settings dict. `set_readonly` disables the inputs (clients).

signal changed

var _mode: OptionButton
var _map: OptionButton
var _diff: OptionButton
var _rounds: SpinBox
var _modes: Array[String] = []
var _maps: Array[String] = []  ## parallel to map options after "Random"
var _diffs: Array[String] = []


func _init() -> void:
	_modes.assign(Registry.modes.keys())
	_modes.sort()
	_mode = _option("Mode")
	for id in _modes:
		_mode.add_item(SoloSetupCfg.mode_name(id))
	_mode.item_selected.connect(func(_i: int) -> void:
		_fill_maps()
		changed.emit())
	_map = _option("Map")
	_diffs.assign(Registry.presets.keys())
	_diffs.sort_custom(func(a: String, b: String) -> bool: return _order(a) < _order(b))
	_diff = _option("Difficulty")
	for id in _diffs:
		_diff.add_item(SoloSetupCfg.difficulty_name(id))
	var l := Label.new()
	l.text = "Rounds"
	add_child(l)
	_rounds = SpinBox.new()
	_rounds.min_value = LobbyState.MIN_ROUNDS
	_rounds.max_value = LobbyState.MAX_ROUNDS
	_rounds.value = SoloSetupCfg.DEFAULT_ROUNDS
	_rounds.value_changed.connect(func(_v: float) -> void: changed.emit())
	add_child(_rounds)
	_fill_maps()
	for o: OptionButton in [_map, _diff]:
		o.item_selected.connect(func(_i: int) -> void: changed.emit())


func settings() -> Dictionary:
	var m: int = _map.selected
	return LobbyFormat.settings(_modes[maxi(_mode.selected, 0)],
			Match.RANDOM_MAP if m <= 0 else _maps[m - 1], _diffs[maxi(_diff.selected, 0)],
			int(_rounds.value))


## Shows `d` (LobbyState.settings) without emitting `changed`.
func show_settings(d: Dictionary) -> void:
	_mode.select(maxi(_modes.find(d.get("mode_id", "")), 0))
	_fill_maps()
	_map.select(_maps.find(d.get("map_id", "")) + 1)  # not found -> 0 = Random
	_diff.select(maxi(_diffs.find(d.get("difficulty_id", "")), 0))
	_rounds.set_value_no_signal(d.get("rounds", SoloSetupCfg.DEFAULT_ROUNDS))


func set_readonly(v: bool) -> void:
	_mode.disabled = v
	_map.disabled = v
	_diff.disabled = v
	_rounds.editable = not v


func first_focus() -> Control:
	return _mode


func _fill_maps() -> void:
	_maps = Registry.maps_for_mode(_modes[maxi(_mode.selected, 0)])
	_map.clear()
	_map.add_item("Random")
	for id in _maps:
		_map.add_item(String(Registry.maps[id].get("name", id)))


func _option(caption: String) -> OptionButton:
	var l := Label.new()
	l.text = caption
	add_child(l)
	var o := OptionButton.new()
	add_child(o)
	return o


func _order(id: String) -> int:
	var i: int = ["easy", "medium", "hard"].find(id)
	return i if i >= 0 else 99
