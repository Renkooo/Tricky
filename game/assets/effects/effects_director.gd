class_name EffectsDirector
extends Node2D
## Small cheap one-shot effects of a MatchScene (docs/06 §1): landing dust, drop-off poof + falling sparkle,
## spell-orb shimmer, finish-line glow, win confetti. Hooked from TowerBuilder.add_tower (`watch`) and
## MatchScene._on_round_finished (`confetti`). Visual only; every effect frees itself.

const _DUST := Color(0.82, 0.72, 0.58, 0.55)
const _CONFETTI: Array[Color] = [Color("e57373"), Color("ffd54f"), Color("81c784"), Color("64b5f6"), Color("ba68c8"), Color("ffb74d")]
static var _soft: Texture2D


## Soft round dot used by every particle (built once).
static func soft_dot() -> Texture2D:
	if _soft == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 32
		t.height = 32
		_soft = t
	return _soft


## Hooks the tower's signals (landing dust, drop-off poof, orb shimmer) and adds its finish glow.
func watch(tower: Tower, finish_height: float) -> void:
	tower.piece_settled.connect(func(_id: int) -> void:
		var s: SettledPiece = tower.last_settled_piece()
		if s != null and is_inside_tree():
			dust(tower.position + s.center_px() + Vector2(0.0, Grid.CELL * 0.6)))
	tower.piece_dropped.connect(func(_id: int) -> void:
		var r: Rect2 = tower.get_play_rect()  # the lost piece is gone: puff at the platform's lower edge
		var side: float = r.position.x if randf() < 0.5 else r.end.x
		poof(tower.position + Vector2(side, r.end.y + Grid.CELL * 2.0)))
	tower.child_entered_tree.connect(func(n: Node) -> void:
		if n is SpellOrb:
			n.add_child(_shimmer((n as SpellOrb).kind)))
	if is_finite(finish_height):
		var g := FinishGlow.new()
		g.setup(tower.get_play_rect(), -(finish_height + 1.0) * Grid.CELL)
		tower.add_child(g)


func dust(at: Vector2) -> void:
	_burst(at, 9, 0.5, 70.0, Vector2(0, -1), 80.0, 0.5, _DUST, Vector2.ZERO)


func poof(at: Vector2) -> void:
	_burst(at, 14, 0.7, 60.0, Vector2(0, -1), 180.0, 0.9, Color(1, 1, 1, 0.5), Vector2.ZERO)
	_burst(at, 8, 1.2, 50.0, Vector2(0, 1), 40.0, 0.5, Color("ffe082"), Vector2(0, 260))  # sparkles falling away


## Confetti rain above the winner's tower (ranking[0]).
func confetti(frames: Dictionary, ranking: Array[int]) -> void:
	if ranking.is_empty() or not frames.has(ranking[0]):
		return
	var f: Node2D = frames[ranking[0]]
	var p := CPUParticles2D.new()
	p.position = f.position + Vector2(float(f.grid_width_px()) * 0.5 if f.has_method("grid_width_px") else 160.0, -700.0)
	p.amount = 70
	p.lifetime = 3.0
	p.one_shot = true
	p.explosiveness = 0.15
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(260.0, 20.0)
	p.direction = Vector2(0, 1)
	p.spread = 25.0
	p.initial_velocity_min = 120.0
	p.initial_velocity_max = 260.0
	p.gravity = Vector2(0, 220)
	p.angular_velocity_min = -300.0
	p.angular_velocity_max = 300.0
	p.scale_amount_min = 3.0
	p.scale_amount_max = 6.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(Array(range(_CONFETTI.size())).map(func(i: int) -> float: return float(i) / _CONFETTI.size()))
	g.colors = PackedColorArray(_CONFETTI)
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	p.color_initial_ramp = g
	z_index = 20
	_finish(p)


func _shimmer(kind: String) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = soft_dot()
	p.amount = 7
	p.lifetime = 1.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 16.0
	p.direction = Vector2(0, -1)
	p.spread = 40.0
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 22.0
	p.gravity = Vector2.ZERO
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.3
	p.color = SpellOrb.LIGHT_COLOR if kind == "light" else SpellOrb.DARK_COLOR
	p.material = _additive()
	return p


func _burst(at: Vector2, n: int, life: float, vel: float, dir: Vector2, spread: float, scale_max: float, col: Color, grav: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.texture = soft_dot()
	p.position = at
	p.amount = n
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = vel * 0.4
	p.initial_velocity_max = vel
	p.gravity = grav
	p.damping_min = 20.0
	p.damping_max = 60.0
	p.scale_amount_min = 0.15
	p.scale_amount_max = scale_max * 0.5
	p.color = col
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	_finish(p)


func _finish(p: CPUParticles2D) -> void:
	add_child(p)
	p.emitting = true
	get_tree().create_timer(p.lifetime + 0.2).timeout.connect(p.queue_free)


func _additive() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m
