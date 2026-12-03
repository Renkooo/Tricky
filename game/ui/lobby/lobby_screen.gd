class_name LobbyScreen
extends Control
## Online lobby: 6 slots, Ready toggle, host settings panel (read-only for clients), Start, Leave.
## Reads Net.lobby and sends changes through it; emits `leave_requested`.

signal leave_requested

var _rows: Array[LobbySlotRow] = []
var _presets: PresetBar
var _options: MatchOptions
var _ready_btn: CheckButton
var _start: Button
var _hint: Label
var _bot_count: SpinBox
var _bot_skill: OptionButton


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 520.0
	center.add_child(box)
	_build_controls(box)
	Net.lobby.lobby_changed.connect(_refresh)
	_options.set_readonly(not Net.is_host())
	_presets.set_readonly(not Net.is_host())
	_presets.visible = Net.is_host()
	_bot_count.editable = Net.is_host()
	_bot_skill.disabled = not Net.is_host()
	_start.visible = Net.is_host()
	if Net.is_host():
		var ips: Array[String] = LobbyFormat.sorted_ips(IP.get_local_addresses())
		_hint.text = tr("LOBBY_JOIN_HINT") % ", ".join(ips)
	_refresh()
	(_options.first_focus() if Net.is_host() else _ready_btn).grab_focus()


func _build_controls(box: VBoxContainer) -> void:
	var title := Label.new()
	title.text = tr("LOBBY_TITLE")
	title.add_theme_font_size_override("font_size", 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	for i in LobbyState.MAX_SLOTS:
		var l := LobbySlotRow.new()
		box.add_child(l)
		_rows.append(l)
	_ready_btn = CheckButton.new()
	_ready_btn.text = tr("LOBBY_READY")
	_ready_btn.toggled.connect(Net.lobby.set_ready)
	box.add_child(_ready_btn)
	_presets = PresetBar.new()
	_presets.save_requested.connect(_save_preset)
	_presets.load_requested.connect(_load_preset)
	box.add_child(_presets)
	_options = MatchOptions.new()
	_options.changed.connect(func() -> void: Net.lobby.set_settings(_options.settings()))
	box.add_child(_options)
	var bot_label := Label.new()
	bot_label.text = tr("BOTS")
	box.add_child(bot_label)
	_bot_count = SpinBox.new()
	_bot_count.min_value = 0
	_bot_count.max_value = 5
	_bot_count.value_changed.connect(_bots_changed)
	box.add_child(_bot_count)
	_bot_skill = OptionButton.new()
	for label: String in [tr("DIFF_EASY"), tr("DIFF_MEDIUM"), tr("DIFF_HARD")]:
		_bot_skill.add_item(label)
	_bot_skill.select(1)
	_bot_skill.item_selected.connect(func(_i: int) -> void: _bots_changed(0.0))
	box.add_child(_bot_skill)
	_start = Button.new()
	_start.text = tr("START")
	_start.pressed.connect(Net.lobby.start)
	box.add_child(_start)
	var leave := Button.new()
	leave.text = tr("LEAVE")
	leave.pressed.connect(leave_requested.emit)
	box.add_child(leave)
	_hint = Label.new()
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_hint)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		leave_requested.emit()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	var st: LobbyState = Net.lobby.state
	for i in _rows.size():
		_rows[i].show_slot(i, st.slots[i] if i < st.slots.size() else {}, Net.my_id())
	_options.show_settings(st.settings)
	var count: int = 0
	var skill: String = "medium"
	for slot in st.slots:
		if slot.is_bot:
			count += 1
			skill = str(slot.get("bot_skill", "medium"))
	_bot_count.max_value = LobbyState.MAX_SLOTS - st.slots.size() + count
	_bot_count.set_value_no_signal(count)
	_bot_skill.select(maxi(["easy", "medium", "hard"].find(skill), 0))
	_start.disabled = not Net.lobby.can_start()
	var me: int = Net.lobby.my_slot()
	if me >= 0:
		_ready_btn.set_pressed_no_signal(st.slots[me].ready)


func _bots_changed(_value: float) -> void:
	Net.lobby.set_bots(int(_bot_count.value), ["easy", "medium", "hard"][_bot_skill.selected])


func _bots_cfg() -> Dictionary:
	return {"count": int(_bot_count.value), "skill": ["easy", "medium", "hard"][_bot_skill.selected]}


func _save_preset(preset_name: String) -> void:
	MatchPresets.save_preset(preset_name, _options.settings(), _bots_cfg(), _presets.path)


func _load_preset(preset_name: String) -> void:
	var p: Dictionary = MatchPresets.load_preset(preset_name, _presets.path)
	if p.is_empty():
		return
	var settings: Dictionary = p.settings
	settings.get_or_add("rule_overrides", {})  # presets saved without Custom rules reset them
	Net.lobby.set_settings(settings)
	Net.lobby.set_bots(int(p.bots.get("count", 0)), str(p.bots.get("skill", "medium")))
