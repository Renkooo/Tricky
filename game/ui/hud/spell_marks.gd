class_name SpellMarks
extends Node2D
## A player's held spells as two small round icons (light | dark) under their character; in Sabotage the
## selected item plus the points beside it. Child of the character's HeartsView, so it follows the
## character and is clipped by the column viewport. Pulses on pickup, flashes on cast. No text.

const R := 21.0  ## icon radius (world px at column scale 1)
const MAX_UP := 3.0  ## largest compensation for small (opponent) columns
const MIN_SCREEN_R := 11.0  ## smallest icon radius on screen, px
const GAP := 4.0
const PULSE_S := 0.7
const FLASH_S := 0.3
const DARK_COLOR := Color("b06ad0")
const LIGHT_COLOR := Color("f2c14e")
const BACK := Color(0.1, 0.06, 0.03, 0.62)
const CREAM := Color("f7ecd2")

var player_id: int = -1
var slots: Array[String] = ["", ""]  ## [light, dark] spell ids, or [item, ""] in Sabotage
var points: int = -1  ## >= 0 = Sabotage layout
var dim: bool = false  ## item not affordable
var key_hints: Array[String] = ["", ""]  ## key caps under the [light, dark] slots (local player only; "" = none)
var _pulse: Array[float] = [0.0, 0.0]
var _flash: Array[float] = [0.0, 0.0]


## What a slot change means: "pickup" (empty -> spell or a swap), "cast" (spell -> empty) or "".
static func transition(old_id: String, new_id: String) -> String:
	if old_id == new_id:
		return ""
	return "cast" if new_id == "" else "pickup"


## Sabotage item id ("sab_wheel") from the mode's display label ("Wheel"); "" when none is selected.
static func sabotage_item_id(label: String) -> String:
	var key: Variant = SabotageMode.LABELS.find_key(label)
	return "sab_" + str(key) if key != null else ""


func set_slot(i: int, id: String, animate: bool = true) -> void:
	var t: String = transition(slots[i], id) if animate else ""
	if t == "pickup":
		_pulse[i] = PULSE_S
	elif t == "cast":
		_flash[i] = FLASH_S
	if id != slots[i]:
		slots[i] = id
		queue_redraw()


func flash(i: int = 0) -> void:
	_flash[i] = FLASH_S


func set_sabotage(item: String, new_points: int, afford: bool) -> void:
	if points != new_points or dim == afford:
		queue_redraw()
	points = new_points
	dim = not afford
	set_slot(0, item, false)
	set_slot(1, "", false)


func set_spells(light: String, dark: String) -> void:
	if points != -1:
		points = -1
		queue_redraw()
	set_slot(0, light)
	set_slot(1, dark)


func set_key_hints(light: String, dark: String) -> void:
	if key_hints[0] != light or key_hints[1] != dark:
		key_hints = [light, dark]
		queue_redraw()


## Keeps the icons readable in small (opponent) columns: `zoom` = the column camera's zoom.
func set_zoom(zoom: float) -> void:
	scale = Vector2.ONE * clampf(MIN_SCREEN_R / (R * maxf(zoom, 0.001)), 1.0, MAX_UP)


func _process(delta: float) -> void:
	for i in 2:
		if _pulse[i] > 0.0 or _flash[i] > 0.0:
			_pulse[i] = maxf(0.0, _pulse[i] - delta)
			_flash[i] = maxf(0.0, _flash[i] - delta)
			queue_redraw()


func _draw() -> void:
	if points >= 0:
		_slot(0, Vector2(-18.0, 0.0), LIGHT_COLOR, dim)
		var font: Font = ThemeDB.fallback_font
		var txt: String = str(points)
		draw_string_outline(font, Vector2(R + GAP - 18.0, 11.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 6, Color(0.12, 0.07, 0.03, 0.9))
		draw_string(font, Vector2(R + GAP - 18.0, 11.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(CREAM, 0.55 if dim else 1.0))
		_hint(0, Vector2(-18.0, 0.0))
		return
	var dx: float = R + GAP * 0.5
	_slot(0, Vector2(-dx, 0.0), LIGHT_COLOR, false)
	_slot(1, Vector2(dx, 0.0), DARK_COLOR, false)
	_hint(0, Vector2(-dx, 0.0))
	_hint(1, Vector2(dx, 0.0))


## Small key cap with the bound key under a slot.
func _hint(i: int, c: Vector2) -> void:
	var txt: String = key_hints[i]
	if txt == "":
		return
	var font: Font = ThemeDB.fallback_font
	var fs := 18
	var w: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var cap := Rect2(c.x - maxf(w + 10.0, 22.0) * 0.5, c.y + R + 3.0, maxf(w + 10.0, 22.0), 22.0)
	draw_rect(cap, BACK, true)
	draw_rect(cap, Color(CREAM, 0.6), false, 1.5)
	draw_string(font, Vector2(cap.position.x, cap.position.y + 16.0), txt, HORIZONTAL_ALIGNMENT_CENTER, cap.size.x, fs, CREAM)


func _slot(i: int, c: Vector2, accent: Color, faded: bool) -> void:
	var id: String = slots[i]
	var p: float = _pulse[i] / PULSE_S  # 1 -> 0
	if id == "":
		draw_arc(c, R - 2.0, 0.0, TAU, 24, Color(CREAM, 0.3), 2.0, true)
	else:
		draw_circle(c, R + 1.0 + 5.0 * p, Color(accent, 0.3 * p))
		draw_circle(c, R, BACK)
		draw_arc(c, R, 0.0, TAU, 24, Color(accent, 0.45 if faded else 0.9), 2.0, true)
		draw_set_transform(c, 0.0, Vector2.ONE * (1.0 + 0.22 * sin(p * PI)))
		SpellIcons.draw(self, id, Vector2.ZERO, R * 0.72)
		draw_set_transform(Vector2.ZERO)
		if faded:
			draw_circle(c, R, Color(0.1, 0.06, 0.03, 0.55))
	if _flash[i] > 0.0:
		draw_circle(c, R, Color(1, 1, 1, 0.75 * _flash[i] / FLASH_S))
