class_name ModeHud
extends Control
## Mode-specific HUD pieces driven by `get_hud_state` keys: sabotage panel + "received" toast,
## battle-royale lowest-tower warning, chaos warning banner + active-event chips.

const TOAST_S := 3.0

var _panel: Label
var _toast: Label
var _banner: Label
var _chips: Label
var _warn: Label
var _list: Dictionary = {}
var _last_seq: int = -1  ## seq of the last received item shown (-1 = none)
var _toast_left: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = _label(20, Control.PRESET_CENTER_BOTTOM, Vector2(-260, -48), Color(1, 0.9, 0.5))
	_toast = _label(32, Control.PRESET_CENTER_TOP, Vector2(-220, 90), Color(1, 0.5, 0.4))
	_banner = _label(72, Control.PRESET_CENTER, Vector2(-330, -200), Color(1, 0.3, 0.2))
	_chips = _label(22, Control.PRESET_CENTER_BOTTOM, Vector2(-260, -80), Color(0.6, 0.9, 1))
	_warn = _label(36, Control.PRESET_CENTER_TOP, Vector2(-250, 150), Color(1, 0.2, 0.2))
	var f := FileAccess.open("res://chaos/chaos_list.json", FileAccess.READ)
	if f != null:
		var j: Variant = JSON.parse_string(f.get_as_text())
		_list = j if j is Dictionary else {}


func update(state: Dictionary, delta: float) -> void:
	_panel.text = HudFormat.sabotage_text(state)
	var r: Variant = state.get("last_received")
	var seq: int = int((r as Dictionary).get("seq", 0)) if r is Dictionary else -1
	if seq != _last_seq:
		_last_seq = seq
		_toast.text = HudFormat.received_text(state, _name_of)
		_toast_left = TOAST_S if r != null else 0.0
	_toast_left -= delta
	_toast.visible = _toast_left > 0.0
	_warn.text = "⚠ LOWEST TOWER - you lose a life!" if state.get("is_lowest", false) else ""
	_banner.text = HudFormat.chaos_banner(state, _list)
	_chips.text = HudFormat.chaos_chips(state, _list)


func _name_of(id: int) -> String:
	for p in Match.players:
		if int(p.get("player_id", -1)) == id:
			return str(p.get("name", ""))
	return "Player %d" % (id + 1)


func _label(size: int, preset: Control.LayoutPreset, pos: Vector2, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.set_anchors_preset(preset)
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l
