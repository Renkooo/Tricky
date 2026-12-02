class_name WindModifier
extends TimedModifier
## Gusts from the left (-1) or right (+1). A gust pushes every settled piece (acceleration, so
## light and heavy pieces are felt alike) and drifts the falling piece in half-cell steps sent
## through the normal move command, so collisions still apply (a push into the tower lands it).

signal gust_warning(direction: int, in_seconds: float)
signal gust_started(direction: int, duration: float)
signal gust_ended

var _drift: float = 0.0  # px accumulated towards the next half-cell step


func _gap_range() -> Vector2:
	return Vector2(Tuning.modifiers_wind_gap_min, Tuning.modifiers_wind_gap_max)


func _duration_range() -> Vector2:
	return Vector2(Tuning.modifiers_wind_duration_min, Tuning.modifiers_wind_duration_max)


func _on_warning(dir: int, in_seconds: float) -> void:
	gust_warning.emit(dir, in_seconds)


func _on_start(dir: int, duration: float) -> void:
	_drift = 0.0
	_tower.apply_force_all(Vector2(dir * strength * Tuning.modifiers_wind_max_accel, 0.0), duration, true)
	gust_started.emit(dir, duration)


func _on_tick(delta: float, _elapsed_s: float, _duration: float) -> void:
	var dir: int = int(_event["dir"])
	_drift += dir * strength * Tuning.modifiers_wind_drift_cells * Grid.CELL * delta
	while absf(_drift) >= Grid.HALF_CELL:
		var cmd: int = PlayerInput.Cmd.MOVE_R_HALF if _drift > 0.0 else PlayerInput.Cmd.MOVE_L_HALF
		_tower.handle_external_command(cmd)
		_drift -= signf(_drift) * Grid.HALF_CELL


func _on_end() -> void:
	gust_ended.emit()
