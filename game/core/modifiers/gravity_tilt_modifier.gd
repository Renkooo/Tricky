class_name GravityTiltModifier
extends TimedModifier
## Tilts THIS tower's gravity by up to `modifiers_tilt_max_deg * strength` for a few seconds,
## easing in and out. Implemented as an Area2D gravity override over the tower (global gravity
## and other towers are untouched). Falling pieces are kinematic and ignore it. Direction +1 =
## gravity pulls toward the right.

signal tilt_warning(deg: float, in_seconds: float)  ## deg is signed (+ = toward the right)
signal tilt_started(deg: float, duration: float)
signal tilt_ended

var area: Area2D

var _current_deg: float = 0.0


func setup(p_tower: Tower, p_strength: float, p_seed: int) -> void:
	area = Area2D.new()
	area.collision_layer = 0
	area.gravity_space_override = Area2D.SPACE_OVERRIDE_DISABLED
	area.gravity_point = false
	var shape := RectangleShape2D.new()
	var rect: Rect2 = p_tower.get_play_rect()
	shape.size = rect.size
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = rect.get_center()
	area.add_child(cs)
	add_child(area)
	super(p_tower, p_strength, p_seed)


## Current signed tilt in degrees (0 when idle).
func current_deg() -> float:
	return _current_deg


func _max_deg() -> float:
	return Tuning.modifiers_tilt_max_deg * strength


func _gap_range() -> Vector2:
	return Vector2(Tuning.modifiers_tilt_gap_min, Tuning.modifiers_tilt_gap_max)


func _duration_range() -> Vector2:
	return Vector2(Tuning.modifiers_tilt_duration_min, Tuning.modifiers_tilt_duration_max)


func _on_warning(dir: int, in_seconds: float) -> void:
	tilt_warning.emit(dir * _max_deg(), in_seconds)


func _on_start(dir: int, duration: float) -> void:
	area.gravity = Tuning.physics_gravity
	area.gravity_space_override = Area2D.SPACE_OVERRIDE_REPLACE
	_set_deg(0.0)
	tilt_started.emit(dir * _max_deg(), duration)


func _on_tick(_delta: float, elapsed_s: float, duration: float) -> void:
	var ease_t: float = maxf(Tuning.modifiers_tilt_ease, 0.001)
	var k: float = smoothstep(0.0, 1.0, minf(elapsed_s, duration - elapsed_s) / ease_t)
	_set_deg(int(_event["dir"]) * _max_deg() * k)
	_tower.wake_all()  # sleeping bodies would not notice the new gravity direction


func _on_end() -> void:
	area.gravity_space_override = Area2D.SPACE_OVERRIDE_DISABLED
	_set_deg(0.0)
	_tower.wake_all()
	tilt_ended.emit()


func _set_deg(deg: float) -> void:
	_current_deg = deg
	area.gravity_direction = Vector2.DOWN.rotated(-deg_to_rad(deg))
