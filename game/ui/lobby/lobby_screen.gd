class_name LobbyScreen
extends Control
## Online lobby: 6 slots, Ready toggle, host settings panel (read-only for clients), Start, Leave.
## Reads Net.lobby and sends changes through it; emits `leave_requested`.

signal leave_requested

var _rows: Array[Label] = []
var _options: MatchOptions
var _ready_btn: CheckButton
var _start: Button
var _hint: Label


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
	_start.visible = Net.is_host()
	if Net.is_host():
		var ips: Array[String] = LobbyFormat.sorted_ips(IP.get_local_addresses())
		_hint.text = "Friends join with this IP (Tailscale recommended):\n%s" % ", ".join(ips)
	_refresh()
	(_options.first_focus() if Net.is_host() else _ready_btn).grab_focus()


func _build_controls(box: VBoxContainer) -> void:
	var title := Label.new()
	title.text = "Lobby"
	title.add_theme_font_size_override("font_size", 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	for i in LobbyState.MAX_SLOTS:
		var l := Label.new()
		box.add_child(l)
		_rows.append(l)
	_ready_btn = CheckButton.new()
	_ready_btn.text = "Ready"
	_ready_btn.toggled.connect(Net.lobby.set_ready)
	box.add_child(_ready_btn)
	_options = MatchOptions.new()
	_options.changed.connect(func() -> void: Net.lobby.set_settings(_options.settings()))
	box.add_child(_options)
	_start = Button.new()
	_start.text = "Start"
	_start.pressed.connect(Net.lobby.start)
	box.add_child(_start)
	var leave := Button.new()
	leave.text = "Leave"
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
		_rows[i].text = LobbyFormat.slot_row(i, st.slots[i] if i < st.slots.size() else {}, Net.my_id())
	_options.show_settings(st.settings)
	_start.disabled = not Net.lobby.can_start()
	var me: int = Net.lobby.my_slot()
	if me >= 0:
		_ready_btn.set_pressed_no_signal(st.slots[me].ready)
