class_name OrbMotion
extends RefCounted
## Pure orb motion: position is a function of (spawn point, age, params), so every peer
## computes the same place without network traffic. Ping-pong in x, sine bob in y.

const DEFAULTS := {"speed_cells_s": 1.5, "bob_cells": 0.5, "bob_period_s": 2.0}


## Params from the spell_list.json `orb` object, with defaults for missing keys.
static func params(cfg: Dictionary) -> Dictionary:
	var p: Dictionary = DEFAULTS.duplicate()
	for k: String in DEFAULTS:
		p[k] = float(cfg.get(k, DEFAULTS[k]))
	return p


## Orb centre after `age` seconds. `min_x`/`max_x` bound the sweep (pixels).
static func position_at(origin: Vector2, age: float, min_x: float, max_x: float,
		p: Dictionary) -> Vector2:
	var span: float = maxf(max_x - min_x, 0.0)
	var x: float = clampf(origin.x, min_x, max_x)
	if span > 0.0:
		var m: float = fposmod(x - min_x + float(p.speed_cells_s) * Grid.CELL * age, 2.0 * span)
		x = min_x + (m if m <= span else 2.0 * span - m)
	var period: float = maxf(float(p.bob_period_s), 0.01)
	var y: float = origin.y + sin(TAU * age / period) * float(p.bob_cells) * Grid.CELL
	return Vector2(x, y)
