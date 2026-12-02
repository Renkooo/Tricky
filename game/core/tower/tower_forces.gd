class_name TowerForces
extends RefCounted
## Timed continuous forces and spell wind on a tower's settled pieces.

var _forces: Array[Dictionary] = []  ## active forces {force, left, per_mass}


func add(force: Vector2, duration: float, per_mass: bool) -> void:
	_forces.append({"force": force, "left": duration, "per_mass": per_mass})


## Apply all forces for one physics step to `bodies` (+ `wind_accel` px/s^2 spell wind).
func step(delta: float, bodies: Array[SettledPiece], wind_accel: float) -> void:
	for i in range(_forces.size() - 1, -1, -1):
		var f: Dictionary = _forces[i]
		for p in bodies:
			p.apply_central_force(f["force"] * (p.mass if f["per_mass"] else 1.0))
		f["left"] = float(f["left"]) - delta
		if float(f["left"]) <= 0.0:
			_forces.remove_at(i)
	if wind_accel != 0.0:
		for p in bodies:
			p.apply_central_force(Vector2(wind_accel * p.mass, 0.0))
