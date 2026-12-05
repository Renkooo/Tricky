class_name OnlineMenu
extends Control
## Steam hosting and invite joins, with a direct IP option for local play.

signal lobby_entered
signal back_requested

var _host_btn: Button
var _steam_id: LineEdit
var _lan_toggle: Button
var _lan: VBoxContainer
var _ip: LineEdit
var _port: LineEdit
var _status: Label
var _box: VBoxContainer
var _cancel: Button
var _joining: bool = false


func _ready() -> void:
	UiKit.fill(self)
	var frame := ScreenFrame.new(tr("ONLINE_TITLE"))
	add_child(frame)
	var root: VBoxContainer = frame.body
	_box = VBoxContainer.new()
	root.add_child(_box)
	var cfg: ConfigFile = Settings.config
	_box.add_child(UiKit.label(tr("ONLINE_PLAYING_AS") % Net.player_name))  # edited in Settings > Profile

	var steam_reason := Net.get_steam_unavailable_reason()
	var has_steam := Engine.has_singleton("Steam")
	_host_btn = _button(_box, tr("ONLINE_HOST_STEAM"), _on_host_steam, true)
	_host_btn.disabled = not steam_reason.is_empty()
	_host_btn.visible = has_steam
	var steam_hint := UiKit.label(tr("ONLINE_STEAM_JOIN_HINT") if steam_reason.is_empty() else steam_reason)
	steam_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	steam_hint.visible = has_steam
	_box.add_child(steam_hint)
	_build_steam_join(steam_reason.is_empty())
	if has_steam:
		_box.add_child(HSeparator.new())
	_lan_toggle = _button(_box, tr("ONLINE_LAN"), _toggle_lan)
	_lan = VBoxContainer.new()
	_lan.visible = not steam_reason.is_empty()
	_box.add_child(_lan)
	_port = _line(str(cfg.get_value("net", "port", Net.PORT)), 5, tr("PORT"))
	_button(_lan, tr("ONLINE_HOST"), _on_host)
	_ip = _line(String(cfg.get_value("net", "last_ip", "")), 64, tr("ONLINE_JOIN_IP"))
	_ip.text_submitted.connect(func(_t: String) -> void: _on_join())
	_button(_lan, tr("ONLINE_JOIN"), _on_join)
	_button(_box, tr("BACK"), back_requested.emit)
	_status = UiKit.label("")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_status)
	_cancel = _button(root, tr("CANCEL"), _on_cancel)
	_cancel.visible = false
	Net.connected.connect(_on_connected)
	Net.connection_failed.connect(_on_failed)
	(_lan_toggle if _host_btn.disabled else _host_btn).grab_focus()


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
	_set_joining(true)
	var err := Net.join_steam(lobby_id)
	if err != OK and _joining:
		_on_failed(error_string(err))


func _on_host_steam() -> void:
	_set_joining(true)
	var err := Net.host_steam()
	if err != OK and _joining:
		_on_failed(error_string(err))


func _build_steam_join(available: bool) -> void:
	var row := HBoxContainer.new()
	row.visible = available
	_box.add_child(row)
	_steam_id = LineEdit.new()
	_steam_id.placeholder_text = tr("ONLINE_STEAM_LOBBY_ID")
	_steam_id.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_steam_id.text_submitted.connect(func(_value: String) -> void: _on_join_steam())
	row.add_child(_steam_id)
	_button(row, tr("ONLINE_JOIN_STEAM"), _on_join_steam)


func _on_join_steam() -> void:
	var value := _steam_id.text.strip_edges()
	var id := value.to_int()
	if id <= 0 or str(id) != value:
		_status.text = tr("ONLINE_ERR_STEAM_ID")
		return
	join_steam_lobby(id)


func _toggle_lan() -> void:
	_lan.visible = not _lan.visible


func _on_host() -> void:
	if not _save_and_apply():
		return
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
		(_lan_toggle if _host_btn.disabled else _host_btn).grab_focus()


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
