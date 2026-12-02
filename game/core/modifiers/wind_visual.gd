class_name WindVisual
extends Node2D
## Background air streaks that show where the wind comes from. Faint during the warning,
## dense and fast during the gust, fading out afterwards. Procedural, no assets.

var direction: int = 1
var intensity: float = 0.0  ## 0..1, what is drawn now
var target: float = 0.0  ## 0..1, what `intensity` moves towards

var _rect: Rect2
var _strength: float = 1.0
var _streaks: Array[Dictionary] = []  ## {pos, len, rank (0..1: visible when < intensity), speed}


## `rect` = Tower.get_play_rect(). Connects to the wind modifier's signals when given.
func setup(rect: Rect2, wind: WindModifier = null) -> void:
	_rect = rect
	z_index = -1
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var n: int = maxi(Tuning.modifiers_wind_visual_streaks, 1)
	for i in n:
		_streaks.append({
			"pos": Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y)),
			"len": rng.randf_range(Tuning.modifiers_wind_visual_len_min, Tuning.modifiers_wind_visual_len_max),
			"rank": float(i) / n,
			"speed": rng.randf_range(0.6, 1.0)})
	if wind != null:
		_strength = wind.strength
		wind.gust_warning.connect(on_warning)
		wind.gust_started.connect(on_started)
		wind.gust_ended.connect(on_ended)


func on_warning(dir: int, _in_seconds: float) -> void:
	direction = dir
	target = Tuning.modifiers_wind_visual_warning


func on_started(dir: int, _duration: float) -> void:
	direction = dir
	target = lerpf(0.5, 1.0, _strength)


func on_ended() -> void:
	target = 0.0


func _process(delta: float) -> void:
	intensity = move_toward(intensity, target, Tuning.modifiers_wind_visual_fade * delta)
	if intensity <= 0.0:
		return
	for s in _streaks:
		var p: Vector2 = s["pos"]
		p.x += direction * Tuning.modifiers_wind_visual_speed * s["speed"] * intensity * delta
		if p.x > _rect.end.x + s["len"]:
			p.x = _rect.position.x - s["len"]
		elif p.x < _rect.position.x - s["len"]:
			p.x = _rect.end.x + s["len"]
		s["pos"] = p
	queue_redraw()


func _draw() -> void:
	var a: float = Tuning.modifiers_wind_visual_alpha * intensity
	for s in _streaks:
		if s["rank"] >= intensity:
			continue
		var p: Vector2 = s["pos"]
		draw_line(p - Vector2(direction * float(s["len"]), 0.0), p, Color(1.0, 1.0, 1.0, a), 2.0)
