class_name EditorCanvas
extends Control
## Grid canvas: draws the map (bottom row = y 0), zoom/pan, forwards mouse to the controller.

const CELL_COLORS: Dictionary = {"solid": Color(0.55, 0.45, 0.35), "crumble": Color(0.85, 0.65, 0.25),
		"pivot": Color(0.35, 0.6, 0.9)}
const MIN_ZOOM := 8.0
const MAX_ZOOM := 96.0

var ctrl: EditorController
var zoom: float = 24.0
var offset: Vector2 = Vector2(40, 20)
var ghost_kind: int = 0
var ghost_rot: int = 0
var _hover: Vector2i = Vector2i(-1, -1)
var _panning: bool = false
var _paint_btn: int = 0


func _init(c: EditorController) -> void:
	ctrl = c
	clip_contents = true
	focus_mode = Control.FOCUS_CLICK
	c.changed.connect(queue_redraw)


func cell_at(pos: Vector2) -> Vector2i:
	var q: Vector2 = (pos - offset) / zoom
	return Vector2i(floori(q.x), ctrl.doc.h - 1 - floori(q.y))


func _rect(p: Vector2i) -> Rect2:
	return Rect2(offset + Vector2(p.x, ctrl.doc.h - 1 - p.y) * zoom, Vector2(zoom, zoom))


func cycle_kind(d: int) -> void:
	ghost_kind = posmod(ghost_kind + d, PieceDefs.KIND_COUNT)
	queue_redraw()


func rotate_ghost() -> void:
	ghost_rot = (ghost_rot + 1) % PieceDefs.ROTATIONS
	queue_redraw()


func _draw() -> void:
	var d: EditorMap = ctrl.doc
	var field := Rect2(offset, Vector2(d.w, d.h) * zoom)
	draw_rect(field, Color(0.16, 0.2, 0.26))  # dimmed background colour
	for x: int in d.w + 1:
		draw_line(offset + Vector2(x * zoom, 0), offset + Vector2(x * zoom, d.h * zoom), Color(1, 1, 1, 0.07))
	for y: int in d.h + 1:
		draw_line(offset + Vector2(0, y * zoom), offset + Vector2(d.w * zoom, y * zoom), Color(1, 1, 1, 0.07))
	for p: Vector2i in d.cells:
		draw_rect(_rect(p).grow(-1), CELL_COLORS.get(d.cells[p], Color.MAGENTA))
	for kind: String in ["finish", "laser"]:
		var row: Variant = d.get(kind)
		if row != null:
			var r := _rect(Vector2i(0, int(row)))
			var col: Color = Color(0.2, 0.9, 0.3) if kind == "finish" else Color(0.95, 0.2, 0.2)
			draw_rect(Rect2(r.position + Vector2(0, zoom * 0.4), Vector2(d.w * zoom, zoom * 0.2)), col)
	for s: Vector2i in d.spawns:
		var c: Vector2 = _rect(s).get_center()
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, zoom * 0.4), c + Vector2(-zoom * 0.3, -zoom * 0.3),
				c + Vector2(zoom * 0.3, -zoom * 0.3)]), Color(1, 1, 0.3))
	draw_rect(field, Color(1, 1, 1, 0.5), false, 2.0)
	if d.in_grid(_hover):
		draw_rect(_rect(_hover), Color(1, 1, 1, 0.8), false, 2.0)
	if ctrl.tool == EditorController.Tool.PREVIEW and _hover.x > -1:
		var col: Color = PieceDefs.color(ghost_kind)
		col.a = 0.55
		for c: Vector2i in PieceDefs.cells(ghost_kind, ghost_rot):
			draw_rect(_rect(_hover + Vector2i(c.x, -c.y)), col)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		_on_button(e)
	elif e is InputEventMouseMotion:
		_hover = cell_at(e.position)
		if _panning:
			offset += e.relative
		elif _paint_btn != 0:
			ctrl.drag(_hover, _paint_btn == MOUSE_BUTTON_RIGHT)
		queue_redraw()


func _on_button(e: InputEventMouseButton) -> void:
	if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var dir: int = 1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1
		if ctrl.tool == EditorController.Tool.PREVIEW and e.shift_pressed:
			cycle_kind(-dir)
			return
		var old: float = zoom
		zoom = clampf(zoom * (1.1 if dir > 0 else 1.0 / 1.1), MIN_ZOOM, MAX_ZOOM)
		offset = e.position - (e.position - offset) * zoom / old  # zoom around the cursor
		queue_redraw()
	elif e.button_index == MOUSE_BUTTON_MIDDLE or (e.button_index == MOUSE_BUTTON_LEFT and Input.is_key_pressed(KEY_SPACE)):
		_panning = e.pressed
	elif e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if e.pressed:
			_paint_btn = e.button_index
			ctrl.press(cell_at(e.position), e.button_index == MOUSE_BUTTON_RIGHT)
		elif _paint_btn == e.button_index:
			_paint_btn = 0
			ctrl.release()


func _unhandled_key_input(e: InputEvent) -> void:
	if ctrl.tool == EditorController.Tool.PREVIEW and e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_R:
				rotate_ghost()
			KEY_Q:
				cycle_kind(-1)
			KEY_E:
				cycle_kind(1)
