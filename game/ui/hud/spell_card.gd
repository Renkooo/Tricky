class_name SpellCard
extends Control
## One spell slot of the local player: icon, "[J] LIGHT" caption, spell name, optional hint line.
## Pulses when a spell is picked up and flashes when it is cast. Drawn by hand (no child nodes).

const SIZE_PX := Vector2(272, 92)
const BG := Color(0.19, 0.12, 0.07, 0.88)
const WOOD := Color("8a5a35")
const CREAM := Color("f7ecd2")
const PULSE_S := 0.7
const FLASH_S := 0.3

var caption: String = ""
var title: String = ""
var hint: String = ""
var icon_id: String = ""  ## "" = empty slot
var accent: Color = Color("f2c14e")
var dim: bool = false  ## shown greyed (e.g. sabotage item not affordable)
var animate: bool = true  ## pulse / flash on icon changes (off for the cycling sabotage item)
var _pulse: float = 0.0
var _flash: float = 0.0
var _box := StyleBoxFlat.new()


func _init() -> void:
	custom_minimum_size = SIZE_PX
	size = SIZE_PX
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.set_corner_radius_all(16)
	_box.set_border_width_all(3)


## What a slot change means: "pickup" (empty -> spell or a swap), "cast" (spell -> empty) or "".
static func transition(old_id: String, new_id: String) -> String:
	if old_id == new_id:
		return ""
	return "cast" if new_id == "" else "pickup"


func set_state(new_icon: String, new_title: String, new_hint: String) -> void:
	var t: String = transition(icon_id, new_icon) if animate else ""
	if t == "pickup":
		_pulse = PULSE_S
	elif t == "cast":
		_flash = FLASH_S
	if t != "" or title != new_title or hint != new_hint:
		queue_redraw()
	icon_id = new_icon
	title = new_title
	hint = new_hint


func flash() -> void:
	_flash = FLASH_S


func _process(delta: float) -> void:
	if _pulse <= 0.0 and _flash <= 0.0:
		return
	_pulse = maxf(0.0, _pulse - delta)
	_flash = maxf(0.0, _flash - delta)
	queue_redraw()


func _draw() -> void:
	var p: float = _pulse / PULSE_S  # 1 -> 0
	var empty: bool = icon_id == ""
	var rect := Rect2(Vector2.ZERO, SIZE_PX)
	if p > 0.0:  # soft glow around the card
		for i in 3:
			var g: Rect2 = rect.grow(3.0 + i * 4.0 * p)
			var gb := StyleBoxFlat.new()
			gb.bg_color = Color(accent, 0.0)
			gb.set_corner_radius_all(18 + i * 3)
			gb.set_border_width_all(3)
			gb.border_color = Color(accent, 0.45 * p / (i + 1))
			draw_style_box(gb, g)
	_box.bg_color = BG
	_box.border_color = Color(WOOD, 0.9).lerp(accent, 0.35 if empty else 1.0).lerp(Color.WHITE, p * 0.6)
	draw_style_box(_box, rect)
	var c := Vector2(46, 46)
	var alpha: float = 0.35 if (empty or dim) else 1.0
	draw_circle(c, 33.0, Color(0.1, 0.06, 0.03, 0.55))
	if empty:
		draw_arc(c, 24.0, 0.0, TAU, 24, Color(CREAM, 0.3), 3.0, true)
	else:
		var s: float = 1.0 + 0.22 * sin(p * PI)
		draw_set_transform(c, 0.0, Vector2(s, s))
		SpellIcons.draw(self, icon_id, Vector2.ZERO, 25.0)
		draw_set_transform(Vector2.ZERO)
		if dim:
			draw_circle(c, 33.0, Color(0.1, 0.06, 0.03, 0.55))
	var font: Font = get_theme_font("font", "HudLabel")
	draw_string(font, Vector2(92, 28), caption, HORIZONTAL_ALIGNMENT_LEFT, 170.0, 19, Color(accent, 0.95))
	var name_col := Color(CREAM, 0.5 if empty else alpha)
	draw_string_outline(font, Vector2(92, 58), title, HORIZONTAL_ALIGNMENT_LEFT, 172.0, 26, 5, Color(0.12, 0.07, 0.03, 0.9))
	draw_string(font, Vector2(92, 58), title, HORIZONTAL_ALIGNMENT_LEFT, 172.0, 26, name_col)
	if hint != "":
		draw_string(font, Vector2(92, 80), hint, HORIZONTAL_ALIGNMENT_LEFT, 172.0, 16, Color(CREAM, 0.6))
	if _flash > 0.0:
		var fb := StyleBoxFlat.new()
		fb.bg_color = Color(1, 1, 1, 0.75 * _flash / FLASH_S)
		fb.set_corner_radius_all(16)
		draw_style_box(fb, rect)
