class_name HeartsView
extends Node2D
## Lives as procedurally drawn hearts (red + highlight; lost ones grey outlines) centred on this node,
## which sits above a player's character. `set_lives(n)` is the whole API; the first value seen is the
## maximum. A lost heart pops and shakes. With `player_id` set it polls the match mode's HUD state
## ("lives") itself, so it works for local towers and remote views alike (see MatchCosmetics).

const SIZE := 27.0  ## heart width in px
const STEP := 32.0
const POP_S := 0.6
const EDGE_PX := 8.0  ## screen-edge margin of the row
const FILL := Color("e8475f")
const FILL_DARK := Color("b02a45")
const LOST := Color(0.35, 0.3, 0.3, 0.55)

var player_id: int = -1
var lives: int = -1  ## -1 = not known yet (nothing drawn)
var max_lives: int = 0
var _lost_at: Dictionary[int, float] = {}  ## heart index -> seconds since it was lost
var _outline: PackedVector2Array = _heart_points()
var _base_x: float = NAN  ## the x MatchCosmetics placed us at; _keep_on_screen nudges around it


func hearts_alive() -> int:
	return maxi(lives, 0)


## n < 0 hides everything (mode without lives).
func set_lives(n: int) -> void:
	if n == lives:
		return
	if lives >= 0:
		for i in range(maxi(n, 0), lives):
			_lost_at[i] = 0.0
	lives = n
	max_lives = maxi(max_lives, n)
	queue_redraw()


func _process(delta: float) -> void:
	if player_id >= 0:
		var scene := get_parent().get_parent() as MatchScene
		if scene != null and scene.mode != null:
			set_lives(int(scene.mode.get_hud_state(player_id).get("lives", -1)))
	_keep_on_screen()
	if _lost_at.is_empty():
		return
	for i: int in _lost_at.keys():
		_lost_at[i] += delta
		if _lost_at[i] > POP_S:
			_lost_at.erase(i)
	queue_redraw()


## The camera may put the first / last character at the screen edge: slide the row inwards.
func _keep_on_screen() -> void:
	if is_nan(_base_x):
		_base_x = position.x
	var xf: Transform2D = get_viewport().get_canvas_transform()
	var zoom: float = xf.get_scale().x
	var half: float = (STEP * maxi(max_lives - 1, 0) + SIZE) * 0.5 * zoom + EDGE_PX
	var sx: float = (xf * Vector2(global_position.x + _base_x - position.x, global_position.y)).x
	var vw: float = get_viewport_rect().size.x
	position.x = _base_x + (clampf(sx, half, vw - half) - sx) / zoom


func _draw() -> void:
	if lives < 0:
		return
	var x0: float = -STEP * (max_lives - 1) * 0.5
	for i in max_lives:
		var c := Vector2(x0 + i * STEP, 0.0)
		if i < lives:
			_heart(c, 1.0, true)
		else:
			var t: float = _lost_at.get(i, POP_S) / POP_S
			var pop: float = 1.0 + 0.6 * sin(clampf(t * 2.0, 0.0, 1.0) * PI) if t < 1.0 else 1.0
			var shake: float = sin(t * 40.0) * 5.0 * (1.0 - t) if t < 1.0 else 0.0
			_heart(c + Vector2(shake, 0.0), pop, t < 0.35)  # still red for the first moment of the pop


func _heart(center: Vector2, scale_f: float, alive: bool) -> void:
	var k: float = SIZE / 2.0 * scale_f
	var pts := PackedVector2Array()
	for p in _outline:
		pts.append(center + p * k)
	draw_colored_polygon(pts, FILL if alive else LOST)
	var ring := pts.duplicate()
	ring.append(pts[0])
	draw_polyline(ring, FILL_DARK if alive else Color(0.2, 0.15, 0.15, 0.8), 2.5, true)
	if alive:  # glossy highlight on the upper-left lobe
		draw_circle(center + Vector2(-0.42, -0.3) * k, 0.2 * k, Color(1, 1, 1, 0.75))


## Classic parametric heart, normalised to roughly [-1, 1] and centred.
static func _heart_points() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 40:
		var t: float = TAU * i / 40.0
		var x: float = 16.0 * pow(sin(t), 3.0)
		var y: float = -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(Vector2(x, y + 1.5) / 16.0)
	return pts
