class_name EventSchedule
extends RefCounted
## Seeded generator of periodic modifier events (gust, tilt). Same seed -> same sequence,
## so every peer can reproduce a tower's wind/tilt from the match seed.

var _rng := RandomNumberGenerator.new()


func _init(p_seed: int) -> void:
	_rng.seed = p_seed


## Next event: {gap: seconds until it starts, dir: -1 | +1, duration: seconds}.
## Ranges are Vector2(min, max).
func next(gap_range: Vector2, duration_range: Vector2) -> Dictionary:
	return {
		"gap": _rng.randf_range(gap_range.x, gap_range.y),
		"dir": -1 if _rng.randf() < 0.5 else 1,
		"duration": _rng.randf_range(duration_range.x, duration_range.y),
	}
