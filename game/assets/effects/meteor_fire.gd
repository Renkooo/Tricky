class_name MeteorFire
extends Node2D
## Visual only: big fire for a Meteor. Flaming trail + embers (CPUParticles2D, world space), pulsing glow head,
## and an impact burst when the meteor's speed drops suddenly. Attached by Meteor.setup; never touches physics.

const TRAIL_PX_S := 190.0  ## flame speed away from the head
const IMPACT_DROP := 0.35  ## burst when speed falls below this fraction of the peak speed

var _radius: float = 40.0
var _head: Node2D  ## the Meteor (parent)
var _speed_peak: float = 0.0
var _burst_done: bool = false
var _t: float = 0.0
var _soft: Texture2D


func setup(radius: float) -> void:
	_radius = radius
	top_level = true  # stays upright and in world space while the meteor rotates
	z_index = 5
	_soft = _soft_texture()
	material = _additive()
	_add_flames(1.0, _radius * 0.9, Color("ffb030"), Color("ff6a00"), 1.1, 90, 1.6, TRAIL_PX_S)
	_add_flames(0.55, _radius * 0.6, Color("ff9a20"), Color("d62400"), 0.7, 40, 1.0, TRAIL_PX_S * 1.4)
	_add_embers()


func _ready() -> void:
	_head = get_parent() as Node2D
	if _head != null:
		global_position = _head.global_position


func _process(delta: float) -> void:
	_t += delta
	if _head == null or not is_instance_valid(_head):
		return
	global_position = _head.global_position
	var body := _head as RigidBody2D
	if body != null:
		var v: float = body.linear_velocity.length()
		_speed_peak = maxf(_speed_peak, v)
		if not _burst_done and _speed_peak > 100.0 and v < _speed_peak * IMPACT_DROP:
			_burst_done = true
			_impact_burst()
	queue_redraw()


func _draw() -> void:
	# Additive glow head: several soft discs, pulsing slightly.
	var pulse: float = 1.0 + 0.08 * sin(_t * 18.0) + 0.05 * sin(_t * 31.0)
	var r: float = _radius * pulse
	draw_texture_rect(_soft, Rect2(Vector2.ONE * -r * 2.6, Vector2.ONE * r * 5.2), false, Color(1.0, 0.3, 0.05, 0.25))
	draw_texture_rect(_soft, Rect2(Vector2.ONE * -r * 1.7, Vector2.ONE * r * 3.4), false, Color(1.0, 0.5, 0.1, 0.3))
	draw_texture_rect(_soft, Rect2(Vector2.ONE * -r * 1.1, Vector2.ONE * r * 2.2), false, Color(1.0, 0.8, 0.4, 0.35))


func _add_flames(scale_mul: float, ring: float, c_hot: Color, c_cool: Color, life: float, amount: int,
		size: float, speed: float) -> void:
	var p := CPUParticles2D.new()
	_common(p, amount, life)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = ring
	p.direction = Vector2(0, -1)  # meteors fall: the tail points up
	p.spread = 22.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.scale_amount_min = size * scale_mul * 0.8
	p.scale_amount_max = size * scale_mul * 1.5
	p.scale_amount_curve = _curve([[0.0, 0.7], [0.25, 1.0], [1.0, 0.0]])
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(c_hot, 0.5), Color(c_cool, 0.45), Color(0.25, 0.04, 0.0, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	p.color_ramp = g
	add_child(p)


func _add_embers() -> void:
	var p := CPUParticles2D.new()
	_common(p, 45, 1.6)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = _radius
	p.direction = Vector2(0, -1)
	p.spread = 55.0
	p.initial_velocity_min = 90.0
	p.initial_velocity_max = 320.0
	p.gravity = Vector2(0, 160)
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.3
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1.0, 0.95, 0.5, 1.0), Color(1.0, 0.45, 0.1, 0.9), Color(0.6, 0.1, 0.0, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	p.color_ramp = g
	add_child(p)


func _impact_burst() -> void:
	var p := CPUParticles2D.new()
	_common(p, 120, 1.0)
	p.one_shot = true
	p.explosiveness = 0.95
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = _radius * 0.6
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = 140.0
	p.initial_velocity_max = 520.0
	p.gravity = Vector2(0, 380)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	p.scale_amount_curve = _curve([[0.0, 1.0], [1.0, 0.0]])
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1.0, 0.95, 0.6, 1.0), Color(1.0, 0.4, 0.05, 0.9), Color(0.3, 0.05, 0.0, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	p.color_ramp = g
	add_child(p)
	p.emitting = true


func _common(p: CPUParticles2D, amount: int, life: float) -> void:
	p.material = _additive()
	p.texture = _soft
	p.amount = amount
	p.lifetime = life
	p.local_coords = false  # particles stay where they were emitted: that makes the trail
	p.randomness = 0.5
	p.emitting = true


static func _additive() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m


static func _curve(points: Array) -> Curve:
	var c := Curve.new()
	for pt: Array in points:
		c.add_point(Vector2(float(pt[0]), float(pt[1])))
	return c


static func _soft_texture() -> Texture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t
