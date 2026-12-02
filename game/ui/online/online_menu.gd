class_name OnlineMenu
extends Control
## "Play online": player name, Host game, Join game (IP + port). Emits `lobby_entered` once
## hosting started or the join handshake succeeded, `back_requested` on Back / Esc.

signal lobby_entered
signal back_requested

var _name: LineEdit
var _ip: LineEdit
var _port: LineEdit
var _status: Label
var _box: VBoxContainer
var _cancel: Button
var _joining: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var root := VBoxContainer.new()
	root.custom_minimum_size.x = 420.0
	center.add_child(root)
	_label(root, "Play online", 48).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box = VBoxContainer.new()
	root.add_child(_box)
	var cfg: ConfigFile = Settings.config
	_label(_box, "Player name")
	_name = _line(String(cfg.get_value("player", "name", Net.player_name)), LobbyState.MAX_NAME_LEN)
	_label(_box, "Port")
	_port = _line(str(cfg.get_value("net", "port", Net.PORT)), 5)
	_button(_box, "Host game", _on_host)
	_label(_box, "Join: host IP")
	_ip = _line(String(cfg.get_value("net", "last_ip", "")), 64)
	_ip.text_submitted.connect(func(_t: String) -> void: _on_join())
	_button(_box, "Join game", _on_join)
	_button(_box, "Back", back_requested.emit)
	_status = _label(root, "")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cancel = _button(root, "Cancel", _on_cancel)
	_cancel.visible = false
	Net.connected.connect(_on_connected)
	Net.connection_failed.connect(_on_failed)
	_name.grab_focus()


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
		_status.text = "Cannot host on port %d: %s" % [_port_value(), error_string(err)]
		return
	lobby_entered.emit()


func _on_join() -> void:
	if _joining or not _save_and_apply():
		return
	var ip: String = _ip.text.strip_edges()
	if ip.is_empty():
		_status.text = "Enter the host's IP address."
		return
	var err: Error = Net.join(ip, _port_value())
	if err != OK:
		_status.text = "Cannot connect: %s" % error_string(err)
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
	_status.text = "Connection failed: %s" % reason


func _set_joining(v: bool) -> void:
	_joining = v
	_box.visible = not v
	_cancel.visible = v
	if v:
		_status.text = "Connecting…"
		_cancel.grab_focus()
	else:
		_name.grab_focus()


## Stores name / ip / port in Settings and applies the name. False if the port is invalid.
func _save_and_apply() -> bool:
	if not _port.text.is_valid_int() or _port_value() < 1 or _port_value() > 65535:
		_status.text = "Port must be a number from 1 to 65535."
		return false
	var n: String = LobbyState.clean_name(_name.text)
	Net.set_player_name(n)
	Settings.config.set_value("player", "name", n)
	Settings.config.set_value("net", "last_ip", _ip.text.strip_edges())
	Settings.config.set_value("net", "port", _port_value())
	Settings.save()
	return true


func _port_value() -> int:
	return int(_port.text)


func _line(text: String, max_len: int) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.max_length = max_len
	_box.add_child(e)
	return e


func _label(parent: Control, text: String, size: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	parent.add_child(b)
	return b
