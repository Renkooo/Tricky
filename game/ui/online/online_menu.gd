class_name OnlineMenu
extends Control
## "Play online": two clearly separated sections, Steam (host, join by lobby ID / invite) and
## LAN / direct IP (host, join by IP + port). Emits `lobby_entered` once hosting started or the join
## handshake succeeded, `back_requested` on Back / Esc.
## The player name is the Steam nickname for Steam play and the Settings > Profile name for LAN.

signal lobby_entered
signal back_requested

var _host_btn: Button
var _steam_id: LineEdit
var _lan: VBoxContainer
var _ip: LineEdit
var _port: LineEdit
var _status: Label
var _box: VBoxContainer
var _cancel: Button
var _steam_name: String = ""
var _joining: bool = false


func _ready() -> void:
	UiKit.fill(self)
	var frame := ScreenFrame.new(tr("ONLINE_TITLE"), 1360.0, true)
	add_child(frame)
	var root: VBoxContainer = frame.body
	_box = VBoxContainer.new()
	root.add_child(_box)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 32)
	_box.add_child(cols)
	_build_steam(_section(cols, tr("ONLINE_STEAM_SECTION")))
	_lan = _section(cols, tr("ONLINE_LAN"))
	_build_lan()
	_button(_box, tr("BACK"), back_requested.emit)
	_status = UiKit.label("")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_status)
	_cancel = _button(root, tr("CANCEL"), _on_cancel)
	_cancel.visible = false
	Net.connected.connect(_on_connected)
	Net.connection_failed.connect(_on_failed)
	_focus_default()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _joining:
			_on_cancel()
		else:
			back_requested.emit()
		get_viewport().set_input_as_handled()


func join_steam_lobby(lobby_id: int) -> void:
	if _joining:
		return
	_use_name(true)
	_set_joining(true)
	var err := Net.join_steam(lobby_id)
	if err != OK and _joining:
		_on_failed(error_string(err))


## A titled card; returns its content box.
func _section(parent: Control, title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var t := UiKit.label(title, &"HeaderLabel")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	box.add_child(HSeparator.new())
	return box


func _build_steam(sec: VBoxContainer) -> void:
	var reason := Net.get_steam_unavailable_reason()
	_steam_name = Net.get_steam_persona_name()
	if reason.is_empty() and not _steam_name.is_empty():
		sec.add_child(UiKit.label(tr("ONLINE_PLAYING_AS_STEAM") % _steam_name))
	_host_btn = _button(sec, tr("ONLINE_HOST_STEAM"), _on_host_steam, true)
	_host_btn.disabled = not reason.is_empty()
	var hint := UiKit.label(tr("ONLINE_STEAM_JOIN_HINT") if reason.is_empty() else reason)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sec.add_child(hint)
	var row := HBoxContainer.new()
	row.visible = reason.is_empty()
	sec.add_child(row)
	_steam_id = LineEdit.new()
	_steam_id.placeholder_text = tr("ONLINE_STEAM_LOBBY_ID")
	_steam_id.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_steam_id.text_submitted.connect(func(_value: String) -> void: _on_join_steam())
	row.add_child(_steam_id)
	_button(row, tr("ONLINE_JOIN_STEAM"), _on_join_steam)


func _build_lan() -> void:
	var cfg: ConfigFile = Settings.config
	_lan.add_child(UiKit.label(tr("ONLINE_PLAYING_AS") % _lan_name()))  # edited in Settings > Profile
	_port = _line(str(cfg.get_value("net", "port", Net.PORT)), 5, tr("PORT"))
	_button(_lan, tr("ONLINE_HOST"), _on_host, true)
	_lan.add_child(HSeparator.new())
	_ip = _line(String(cfg.get_value("net", "last_ip", "")), 64, tr("ONLINE_JOIN_IP"))
	_ip.text_submitted.connect(func(_t: String) -> void: _on_join())
	_button(_lan, tr("ONLINE_JOIN"), _on_join)


func _on_host_steam() -> void:
	_use_name(true)
	_set_joining(true)
	var err := Net.host_steam()
	if err != OK and _joining:
		_on_failed(error_string(err))


func _on_join_steam() -> void:
	var value := _steam_id.text.strip_edges()
	var id := value.to_int()
	if id <= 0 or str(id) != value:
		_status.text = tr("ONLINE_ERR_STEAM_ID")
		return
	join_steam_lobby(id)


func _on_host() -> void:
	if not _save_and_apply():
		return
	_use_name(false)
	var err: Error = Net.host(_port_value())
	if err != OK:
		_status.text = tr("ONLINE_ERR_HOST") % [_port_value(), error_string(err)]
		return
	lobby_entered.emit()


func _on_join() -> void:
	if _joining or not _save_and_apply():
		return
	var ip: String = _ip.text.strip_edges()
	if ip.is_empty():
		_status.text = tr("ONLINE_ERR_IP")
		return
	_use_name(false)
	var err: Error = Net.join(ip, _port_value())
	if err != OK:
		_status.text = tr("ONLINE_ERR_CONNECT") % error_string(err)
		return
	_set_joining(true)


func _on_cancel() -> void:
	Net.leave()
	_set_joining(false)
	_status.text = ""


func _on_connected() -> void:
	_set_joining(false)
	lobby_entered.emit()


func _on_failed(reason: String) -> void:
	_set_joining(false)
	_status.text = tr("ONLINE_ERR_FAILED") % reason


func _set_joining(v: bool) -> void:
	_joining = v
	_box.visible = not v
	_cancel.visible = v
	if v:
		_status.text = tr("ONLINE_CONNECTING")
		_cancel.grab_focus()
	else:
		_focus_default()


func _focus_default() -> void:
	(_host_btn if not _host_btn.disabled else _port).grab_focus()


## Steam play uses the Steam nickname (when known), LAN the name from Settings > Profile.
func _use_name(_steam_play: bool) -> void:
	Net.set_player_name(_lan_name())  # display_name() swaps in the Steam name when Steam is available


func _lan_name() -> String:
	return LobbyState.clean_name(str(Settings.config.get_value("player", "name", Net.DEFAULT_NAME)))


## Stores ip / port in Settings. False if the port is invalid.
func _save_and_apply() -> bool:
	if not _port.text.is_valid_int() or _port_value() < 1 or _port_value() > 65535:
		_status.text = tr("ONLINE_ERR_PORT")
		return false
	Settings.config.set_value("net", "last_ip", _ip.text.strip_edges())
	Settings.config.set_value("net", "port", _port_value())
	Settings.save()
	return true


func _port_value() -> int:
	return int(_port.text)


func _line(text: String, max_len: int, caption: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.max_length = max_len
	_lan.add_child(UiKit.row(caption, e, 200.0))
	return e


func _button(parent: Control, text: String, cb: Callable, primary: bool = false) -> Button:
	var b := UiKit.button(text, cb, primary)
	parent.add_child(b)
	return b
