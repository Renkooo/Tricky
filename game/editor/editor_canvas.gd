class_name EditorCanvas
extends Control
## Grid canvas: draws the map (bottom row = y 0), zoom/pan, forwards mouse to the controller.

const CELL_COLORS: Dictionary = {"solid": Color(0.55, 0.45, 0.35), "crumble": Color(0.85, 0.65, 0.25),
		"pivot": Color(0.35, 0.6, 0.9)}
const LINE_COLORS: Dictionary = {"finish": Color(0.2, 0.9, 0.3), "laser": Color(0.95, 0.2, 0.2)}
const LASER_COLOR := Color(0.95, 0.2, 0.2)
const LINE_LABELS: Dictionary = {"finish": "FINISH", "laser": "LASER"}
const MIN_ZOOM := 8.0
const MAX_ZOOM := 96.0

var ctrl: EditorController
var zoom: float = 24.0
var offset: Vector2 = Vector2(40, 20)
var _hover: Vector2i = Vector2i(-1, -1)
var _hover_pos: Vector2 = Vector2.ZERO
var _panning: bool = false
var _paint_btn: int = 0


func _init(c: EditorController) -> void:
	ctrl = c
	clip_contents = true
	focus_mode = Control.FOCUS_CLICK
	tooltip_text = "Click or drag to paint the selected tool. Right-click erases. Mouse wheel zooms, middle mouse (or Space + drag) moves the view."
	c.changed.connect(queue_redraw)


func cell_at(pos: Vector2) -> Vector2i:
	var q: Vector2 = (pos - offset) / zoom
	return Vector2i(floori(q.x), ctrl.doc.h - 1 - floori(q.y))


func _rect(p: Vector2i) -> Rect2:
	return Rect2(offset + Vector2(p.x, ctrl.doc.h - 1 - p.y) * zoom, Vector2(zoom, zoom))


func _draw() -> void:
	var d: EditorMap = ctrl.doc
	var field := Rect2(offset, Vector2(d.w, d.h) * zoom)
	draw_rect(field, Color(0.16, 0.2, 0.26))
	for x: int in d.w + 1:
		draw_line(offset + Vector2(x * zoom, 0), offset + Vector2(x * zoom, d.h * zoom), Color(1, 1, 1, 0.07))
	for y: int in d.h + 1:
		draw_line(offset + Vector2(0, y * zoom), offset + Vector2(d.w * zoom, y * zoom), Color(1, 1, 1, 0.07))
	for p: Vector2i in d.cells:
		draw_rect(_rect(p).grow(-1), CELL_COLORS.get(d.cells[p], Color.MAGENTA))
	if d.finish != null:
		var r := _rect(Vector2i(0, int(d.finish)))
		draw_rect(Rect2(r.position + Vector2(0, zoom * 0.4), Vector2(d.w * zoom, zoom * 0.2)), LINE_COLORS["finish"])
		draw_string(ThemeDB.fallback_font, r.position + Vector2(4, zoom * 0.35), LINE_LABELS["finish"],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 14, LINE_COLORS["finish"])
	_draw_lasers(d)
	draw_rect(field, Color(1, 1, 1, 0.5), false, 2.0)
	if d.in_grid(_hover):
		if ctrl.tool == EditorController.Tool.LASER and ctrl.laser_axis == MapLasers.V:
			var bx: float = offset.x + float(_boundary(_hover_pos)) * zoom
			draw_line(Vector2(bx, offset.y), Vector2(bx, offset.y + d.h * zoom), Color(1, 1, 1, 0.8), 2.0)
		else:
			draw_rect(_rect(_hover), Color(1, 1, 1, 0.8), false, 2.0)


## Column boundary nearest to the mouse, kept inside the grid (1 .. w-1).
func _boundary(pos: Vector2) -> int:
	return clampi(roundi((pos.x - offset.x) / zoom), 1, ctrl.doc.w - 1)


func _draw_lasers(d: EditorMap) -> void:
	var font: Font = ThemeDB.fallback_font
	for l: Dictionary in d.lasers:
		if l.axis == MapLasers.H:
			var r := _rect(Vector2i(0, int(l.at)))
			draw_rect(Rect2(r.position + Vector2(0, zoom * 0.4), Vector2(d.w * zoom, zoom * 0.2)), LASER_COLOR)
			draw_string(font, r.position + Vector2(4, zoom * 0.35), "LASER", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, LASER_COLOR)
		else:
			var x: float = offset.x + float(l.at) * zoom
			draw_rect(Rect2(x - zoom * 0.1, offset.y, zoom * 0.2, d.h * zoom), LASER_COLOR)
			draw_string(font, Vector2(x + 4, offset.y + 14), "LASER", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, LASER_COLOR)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		_on_button(e)
	elif e is InputEventMouseMotion:
		_hover = cell_at(e.position)
		_hover_pos = e.position
		if _panning:
			offset += e.relative
		elif _paint_btn != 0:
			ctrl.drag(_hover, _paint_btn == MOUSE_BUTTON_RIGHT)
		queue_redraw()


func _on_button(e: InputEventMouseButton) -> void:
	if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var dir: int = 1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1
		var old: float = zoom
		zoom = clampf(zoom * (1.1 if dir > 0 else 1.0 / 1.1), MIN_ZOOM, MAX_ZOOM)
		offset = e.position - (e.position - offset) * zoom / old  # zoom around the cursor
		queue_redraw()
	elif e.button_index == MOUSE_BUTTON_MIDDLE or (e.button_index == MOUSE_BUTTON_LEFT and Input.is_key_pressed(KEY_SPACE)):
		_panning = e.pressed
	elif e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if e.pressed:
			_paint_btn = e.button_index
			ctrl.press(cell_at(e.position), e.button_index == MOUSE_BUTTON_RIGHT, fposmod((e.position.x - offset.x) / zoom, 1.0) >= 0.5)
		elif _paint_btn == e.button_index:
			_paint_btn = 0
			ctrl.release()
