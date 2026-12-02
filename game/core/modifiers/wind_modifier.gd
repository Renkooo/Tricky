class_name WindModifier
extends TimedModifier
## Gusts from the left (-1) or right (+1). A gust pushes settled pieces (acceleration, so light and
## heavy pieces are felt alike) and drifts the falling piece in half-cell steps sent through the
## normal move command, so collisions still apply (a push into the tower lands it).
## Pieces shield each other: only the exposed part of a piece feels the wind (see WindExposure).

signal gust_warning(direction: int, in_seconds: float)
signal gust_started(direction: int, duration: float)
signal gust_ended

var _drift: float = 0.0  # px accumulated towards the next half-cell step
var _exposure := WindExposure.new()
var _refresh_left: float = 0.0
var _hit: Dictionary = {}  # piece id -> {"exposure": float, "local": Vector2 (hit point, piece-local px)}
var _falling_exposure: float = 1.0


func _gap_range() -> Vector2:
	return Vector2(Tuning.modifiers_wind_gap_min, Tuning.modifiers_wind_gap_max)


func _duration_range() -> Vector2:
	return Vector2(Tuning.modifiers_wind_duration_min, Tuning.modifiers_wind_duration_max)


func _on_warning(dir: int, in_seconds: float) -> void:
	gust_warning.emit(dir, in_seconds)


func _on_start(dir: int, duration: float) -> void:
	_drift = 0.0
	_refresh_left = 0.0
	_tower.wake_all()
	gust_started.emit(dir, duration)


func _on_tick(delta: float, _elapsed_s: float, _duration: float) -> void:
	var dir: int = int(_event["dir"])
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = 1.0 / Tuning.modifiers_wind_shield_hz
		_refresh_exposure(dir)
	var accel: float = dir * strength * Tuning.modifiers_wind_max_accel
	for p in _tower.get_settled_pieces():
		var h: Dictionary = _hit.get(p.id, {})  # landed since the last refresh = fully exposed
		var e: float = float(h.get("exposure", 1.0))
		if e > 0.0:
			var off: Vector2 = p.transform.basis_xform(h.get("local", Vector2.ZERO))
			p.apply_force(Vector2(accel * p.mass * e, 0.0), off)
	_drift += dir * strength * _falling_exposure * Tuning.modifiers_wind_drift_cells * Grid.CELL * delta
	while absf(_drift) >= Grid.HALF_CELL:
		var cmd: int = PlayerInput.Cmd.MOVE_R_HALF if _drift > 0.0 else PlayerInput.Cmd.MOVE_L_HALF
		_tower.handle_external_command(cmd)
		_drift -= signf(_drift) * Grid.HALF_CELL


func _on_end() -> void:
	gust_ended.emit()


## Rebuild the occupancy map and every piece's exposed share; cached between refreshes.
func _refresh_exposure(dir: int) -> void:
	var pieces: Array[SettledPiece] = _tower.get_settled_pieces()
	var centers: Dictionary = {}
	for p in pieces:
		centers[p.id] = p.cell_centers_px()
	_exposure.rebuild(centers, WindExposure.platform_centers(_tower.platform_body()))
	var reach: int = Tuning.modifiers_wind_shield_falloff
	_hit.clear()
	for p in pieces:
		var r: Dictionary = _exposure.exposure(p.id, centers[p.id], dir, reach)
		_hit[p.id] = {"exposure": r["exposure"], "local": p.transform.affine_inverse() * (r["point"] as Vector2)}
	_falling_exposure = 1.0
	var cur: ControlledPiece = _tower.current_piece()
	if cur != null:
		var c := PackedVector2Array()
		for cell in PieceDefs.cells(cur.kind, cur.rot_index, cur.variant):
			c.append(cur.position + (Vector2(cell) + Vector2(0.5, 0.5)) * Grid.CELL)
		_falling_exposure = float(_exposure.exposure(WindExposure.NONE, c, dir, reach)["exposure"])
