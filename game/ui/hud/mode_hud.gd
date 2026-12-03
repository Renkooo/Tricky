class_name ModeHud
extends Control
## Mode-specific notices driven by `get_hud_state` keys: wind / tilt alert, active chaos chips,
## "received" toast, lowest-tower warning (stacked under the top bar so they never overlap) and the
## big chaos warning banner. Sabotage points live in the top bar (Hud).

const TOAST_S := 3.0
const NOTICE_TOP := 124.0  ## below the HUD top bar

var _notices := VBoxContainer.new()
var _alert: Label
var _chips: Label
var _toast: Label
var _spell: Label
var _spell_left: float = 0.0
var _warn: Label
var _banner: Label
var _list: Dictionary = {}
var _last_seq: int = -1  ## seq of the last received item shown (-1 = none)
var _toast_left: float = 0.0


func _ready() -> void:
	UiKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_notices)
	_notices.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 0)
	_notices.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notices.position.y = NOTICE_TOP
	_notices.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notices.add_theme_constant_override("separation", 4)
	_alert = _notice(Color("ffd35a"), 36)
	_chips = _notice(Color("a8e6ff"), 30)
	_toast = _notice(Color("ff8f7a"), 36)
	_spell = _notice(Color("c58cff"), 36)
	_warn = _notice(Color("ff5a4d"), 38)
	_banner = UiKit.label("", &"HudLabel")
	_banner.add_theme_font_size_override("font_size", 80)
	_banner.add_theme_color_override("font_color", Color("ff5a4d"))
	_banner.add_theme_constant_override("outline_size", 16)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	_banner.position.y = 300.0
	var f := FileAccess.open("res://chaos/chaos_list.json", FileAccess.READ)
	if f != null:
		var j: Variant = JSON.parse_string(f.get_as_text())
		_list = j if j is Dictionary else {}


func update(state: Dictionary, delta: float, alert: String = "") -> void:
	var r: Variant = state.get("last_received")
	var seq: int = int((r as Dictionary).get("seq", 0)) if r is Dictionary else -1
	if seq != _last_seq:
		_last_seq = seq
		_toast.text = HudFormat.received_text(state, _name_of)
		_toast_left = TOAST_S if r != null else 0.0
	_toast_left -= delta
	_spell_left -= delta
	if _spell_left <= 0.0:
		_spell.text = ""
	if _toast_left <= 0.0:
		_toast.text = ""
	_alert.text = alert
	_warn.text = tr("HUD_LOWEST_WARN") if state.get("is_lowest", false) else ""
	_chips.text = HudFormat.chaos_chips(state, _list)
	_banner.text = HudFormat.chaos_banner(state, _list)
	for l: Label in [_alert, _chips, _toast, _warn, _spell]:
		l.visible = l.text != ""


## Purple "+ Spell: ..." notice for a few seconds.
func show_spell(text: String) -> void:
	_spell.text = text
	_spell_left = TOAST_S


func _name_of(id: int) -> String:
	for p in Match.players:
		if int(p.get("player_id", -1)) == id:
			return str(p.get("name", ""))
	return tr("PLAYER_N") % (id + 1)


func _notice(color: Color, size: int) -> Label:
	var l := UiKit.label("", &"HudLabel")
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.visible = false
	_notices.add_child(l)
	return l
