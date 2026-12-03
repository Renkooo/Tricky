class_name MatchOptions
extends VBoxContainer
## Mode / map / difficulty / rounds controls (lobby host panel). `changed` fires on user input;
## `settings()` is the LobbyState settings dict. `set_readonly` disables the inputs (clients).
## `compact` (solo/Training setup): no Custom difficulty, spells or map preview; team size only if `training`.

signal changed

var _mode: OptionButton
var _map: OptionButton
var _diff: OptionButton
var _rounds: SpinBox
var _spells_on: CheckButton
var _spell_menu: MenuButton
var _extra: ModeOptionRows
var _spell_ids: Array[String] = []
var _modes: Array[String] = []
var _maps: Array[String] = []  ## parallel to map options after "Random"
var _diffs: Array[String] = []
var _overrides: Dictionary = {}  ## Custom difficulty: flat RuleSet overrides (empty = a plain preset)
var _base: String = "medium"  ## preset the Custom rules started from (sent as difficulty_id)
var _custom_btn: Button
var _editor: RuleEditor
var _thumb: MapThumbnail
var _compact: bool
var _teams: bool


func _init(compact: bool = false, training: bool = false) -> void:
	_compact = compact
	_teams = not compact or training
	_modes.assign(Registry.modes.keys())
	_modes.sort()
	_mode = _option(tr("MODE"))
	for id in _modes:
		_mode.add_item(HudFormat.mode_name(id))
	_mode.item_selected.connect(func(_i: int) -> void:
		_fill_maps()
		_extra.set_mode(Registry.modes[_modes[_i]], _teams)
		_spells_on.set_pressed_no_signal(bool(Registry.modes[_modes[_i]].get("spells_default", false)))
		changed.emit())
	_map = _option(tr("MAP"))
	_thumb = MapThumbnail.new()
	_thumb.visible = not _compact
	_thumb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(_thumb)
	_diffs.assign(Registry.presets.keys())
	_diffs.sort_custom(func(a: String, b: String) -> bool: return _order(a) < _order(b))
	_diff = _option(tr("DIFFICULTY"))
	for id in _diffs:
		_diff.add_item(SoloSetupCfg.difficulty_name(id))
	if not _compact:
		_diff.add_item(tr("DIFF_CUSTOM"))
	_diff.select(maxi(_diffs.find(_base), 0))
	_custom_btn = Button.new()
	_custom_btn.text = tr("CUSTOM_RULES_EDIT")
	_custom_btn.custom_minimum_size.y = UiKit.BUTTON_H
	_custom_btn.visible = false
	_custom_btn.pressed.connect(func() -> void: _editor.open_with(_overrides))
	add_child(_custom_btn)
	_editor = RuleEditor.new()
	_editor.applied.connect(func(o: Dictionary) -> void:
		_overrides = o
		changed.emit())
	add_child(_editor)
	_extra = ModeOptionRows.new()
	_extra.changed.connect(changed.emit)
	add_child(_extra)
	_extra.set_mode(Registry.modes[_modes[0]], _teams)
	_rounds = SpinBox.new()
	_rounds.min_value = SoloSetupCfg.MIN_ROUNDS
	_rounds.max_value = SoloSetupCfg.MAX_ROUNDS
	_rounds.value = SoloSetupCfg.DEFAULT_ROUNDS
	_rounds.value_changed.connect(func(_v: float) -> void: changed.emit())
	add_child(UiKit.row(tr("ROUNDS"), _rounds))
	_spells_on = CheckButton.new()
	_spells_on.visible = not _compact
	_spells_on.text = tr("SPELLS_ENABLED")
	_spells_on.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_spells_on.toggled.connect(func(_v: bool) -> void: changed.emit())
	add_child(_spells_on)
	_spell_menu = MenuButton.new()
	_spell_menu.visible = not _compact
	_spell_menu.text = tr("SPELLS_ALLOWED")
	_spell_menu.flat = false
	_spell_menu.custom_minimum_size.y = UiKit.BUTTON_H
	add_child(_spell_menu)
	_spell_ids = HudFormat.listed_spells(Registry.spells.keys())
	for id in _spell_ids:
		_spell_menu.get_popup().add_check_item(id.replace("_", " ").capitalize())
	_spell_menu.get_popup().index_pressed.connect(_toggle_spell)
	_fill_maps()
	_map.item_selected.connect(func(_i: int) -> void:
		_show_thumb()
		changed.emit())
	_diff.item_selected.connect(_diff_picked)


func settings() -> Dictionary:
	var m: int = _map.selected
	var d: Dictionary = LobbyFormat.settings(_modes[maxi(_mode.selected, 0)],
			Match.RANDOM_MAP if m <= 0 else _maps[m - 1], _base,
			int(_rounds.value), _spells_on.button_pressed, _disabled_spells(), _extra.values())
	d["rule_overrides"] = _overrides.duplicate()
	return d


## Shows `d` (LobbyState.settings) without emitting `changed`.
func show_settings(d: Dictionary) -> void:
	_mode.select(maxi(_modes.find(d.get("mode_id", "")), 0))
	_fill_maps()
	_extra.set_mode(Registry.modes[_modes[_mode.selected]], _teams)
	_extra.show_values(d)
	_map.select(_maps.find(d.get("map_id", "")) + 1)  # not found -> 0 = Random
	_base = str(d.get("difficulty_id", "medium"))
	_overrides = (d.get("rule_overrides", {}) as Dictionary).duplicate()
	_diff.select(_diffs.size() if not _overrides.is_empty() else maxi(_diffs.find(_base), 0))
	_custom_btn.visible = not _overrides.is_empty()
	_show_thumb()
	_rounds.set_value_no_signal(d.get("rounds", SoloSetupCfg.DEFAULT_ROUNDS))
	_spells_on.set_pressed_no_signal(bool(d.get("spells_enabled", true)))
	var banned: Array = d.get("disabled_spells", [])
	for i in _spell_ids.size():
		_spell_menu.get_popup().set_item_checked(i, _spell_ids[i] not in banned)


func set_readonly(v: bool) -> void:
	_mode.disabled = v
	_map.disabled = v
	_diff.disabled = v
	_custom_btn.disabled = v
	_rounds.editable = not v
	_spells_on.disabled = v
	_spell_menu.disabled = v
	_extra.set_readonly(v)


func first_focus() -> Control:
	return _mode


func _fill_maps() -> void:
	_maps = Registry.maps_for_mode(_modes[maxi(_mode.selected, 0)])
	_map.clear()
	_map.add_item(tr("MAP_RANDOM"))
	for id in _maps:
		_map.add_item(String(Registry.maps[id].get("name", id)))
	_show_thumb()


func _option(caption: String) -> OptionButton:
	var o := OptionButton.new()
	add_child(UiKit.row(caption, o))
	return o


func _diff_picked(i: int) -> void:
	if i >= _diffs.size():  # Custom: start from the current preset, then edit
		if _overrides.is_empty():
			_overrides = RuleFields.from_preset(Registry.presets.get(_base, {}))
		_custom_btn.visible = true
		_editor.open_with(_overrides)
	else:
		_base = _diffs[i]
		_overrides = {}
		_custom_btn.visible = false
	changed.emit()


func _show_thumb() -> void:
	var m: int = _map.selected
	_thumb.show_map({} if m <= 0 else Registry.maps[_maps[m - 1]])
	_thumb.visible = not _compact and m > 0


func _order(id: String) -> int:
	var i: int = ["easy", "medium", "hard"].find(id)
	return i if i >= 0 else 99


func _toggle_spell(i: int) -> void:
	var popup: PopupMenu = _spell_menu.get_popup()
	popup.set_item_checked(i, not popup.is_item_checked(i))
	changed.emit()


func _disabled_spells() -> Array[String]:
	var out: Array[String] = []
	for i in _spell_ids.size():
		if not _spell_menu.get_popup().is_item_checked(i):
			out.append(_spell_ids[i])
	return out
