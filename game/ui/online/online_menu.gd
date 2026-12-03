class_name OnlineMenu
extends Control
## "Play online": Host game, Join game (IP + port). Emits `lobby_entered` once
## hosting started or the join handshake succeeded, `back_requested` on Back / Esc.

signal lobby_entered
signal back_requested

var _host_btn: Button
var _ip: LineEdit
var _port: LineEdit
var _status: Label
var _box: VBoxContainer
var _cancel: Button
var _joining: bool = false


func _ready() -> void:
	UiKit.fill(self)
	var frame := ScreenFrame.new(tr("ONLINE_TITLE"), 900.0, true)
	add_child(frame)
	var root: VBoxContainer = frame.body
	_box = VBoxContainer.new()
	root.add_child(_box)
	var cfg: ConfigFile = Settings.config
	_box.add_child(UiKit.label(tr("ONLINE_PLAYING_AS") % Net.player_name))  # edited in Settings > Profile
	_port = _line(str(cfg.get_value("net", "port", Net.PORT)), 5, tr("PORT"))
	_host_btn = _button(_box, tr("ONLINE_HOST"), _on_host, true)
	_box.add_child(HSeparator.new())
	_ip = _line(String(cfg.get_value("net", "last_ip", "")), 64, tr("ONLINE_JOIN_IP"))
	_ip.text_submitted.connect(func(_t: String) -> void: _on_join())
	_button(_box, tr("ONLINE_JOIN"), _on_join)
	_button(_box, tr("BACK"), back_requested.emit)
	_status = UiKit.label("")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_status)
	_cancel = _button(root, tr("CANCEL"), _on_cancel)
	_cancel.visible = false
	Net.connected.connect(_on_connected)
	Net.connection_failed.connect(_on_failed)
	_host_btn.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _joining:
			_on_cancel()
		else:
			back_requested.emit()
		get_viewport().set_input_as_handled()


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
		_host_btn.grab_focus()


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
	_box.add_child(UiKit.row(caption, e, 200.0))
	return e


func _button(parent: Control, text: String, cb: Callable, primary: bool = false) -> Button:
	var b := UiKit.button(text, cb, primary)
	parent.add_child(b)
	return b
