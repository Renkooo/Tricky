class_name CharacterView
extends Node2D
## A procedurally drawn avatar. Origin = feet, about 100 px tall at scale 1, facing right.
## `play(state)`: idle (loops), cast / react (one-shot, back to idle), win (loops), lose (holds).

const ONE_SHOT := {&"cast": 1.1, &"react": 0.5}
const STATES: Array[StringName] = [&"idle", &"cast", &"react", &"win", &"lose"]

var character_id: String = "c1"
var accent: Color = Color.WHITE
var state: StringName = &"idle"

var _drawer: CharacterDrawer
var _clock: float = randf() * 10.0
var _state_time: float = 0.0
var _sparks: Array[Dictionary] = []


func setup(id: String, color: Color) -> void:
	character_id = id
	accent = color
	var d: Dictionary = Cosmetics.data("c", id)
	var pal: Dictionary = {}
	var raw: Dictionary = d.get("palette", {})
	for k: String in raw:
		pal[k] = Color.html(str(raw[k]))
	var script: GDScript = load("res://assets/art/characters/%s/%s" % [id, d.get("drawer", "drawer.gd")])
	_drawer = script.new()
	_drawer.setup(pal, color)


func play(s: StringName) -> void:
	if s not in STATES:
		s = &"idle"
	state = s
	_state_time = 0.0
	if s == &"cast":
		for i in 16:
			var a: float = TAU * i / 16.0
			_sparks.append({"pos": Vector2(26, -78), "vel": Vector2(cos(a), sin(a) - 0.4) * randf_range(30.0, 80.0), "life": 1.0})


func pose() -> Dictionary:
	return CharacterPose.compute(state, _state_time, _clock)


func _process(delta: float) -> void:
	_clock += delta
	_state_time += delta
	if ONE_SHOT.has(state) and _state_time >= float(ONE_SHOT[state]):
		play(&"idle")
	for s in _sparks:
		s.pos += s.vel * delta
		s.vel.y += 60.0 * delta
		s.life -= delta * 1.1
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return s.life > 0.0)
	queue_redraw()


func _draw() -> void:
	if _drawer == null:
		return
	var p: Dictionary = pose()
	var air: float = float(p.jump) + float(p.float)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.35))  # contact shadow
	draw_circle(Vector2.ZERO, 26.0 * (1.0 - air * 0.004), Color(0.1, 0.08, 0.1, 0.22))
	draw_set_transform(Vector2(float(p.shake), -float(p.jump)), float(p.lean), Vector2(1.0, float(p.squash)))
	_drawer.draw_character(self, p)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for s in _sparks:
		var col: Color = accent.lerp(Color(1.0, 0.95, 0.6), 0.6)
		col.a = s.life
		_drawer.star(self, s.pos, 4.0 + 4.0 * s.life, col)
