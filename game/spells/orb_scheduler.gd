class_name OrbScheduler
extends RefCounted
## Host-side orb timing: per player, an orb is due after an interval or a height step.

var _timers: Dictionary[int, float] = {}
var _next_height: Dictionary[int, float] = {}
var _next_kind: Dictionary[int, String] = {}


func add_player(pid: int, interval_s: float, height_step: float) -> void:
	_timers[pid] = interval_s
	_next_height[pid] = height_step
	_next_kind[pid] = "light"


## Returns the orbs to spawn this tick as [{pid, kind, height}].
func tick(delta: float, orbs: Dictionary, inventory: Dictionary, towers: Dictionary,
		rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pid in Match.player_ids:
		if pid in Match.left_players or orbs.has(pid):
			continue
		_timers[pid] -= delta
		var height: float = towers[pid].get_top_height_cells()
		if _timers[pid] > 0.0 and height < _next_height[pid]:
			continue
		var kind: String = _next_kind[pid]
		if not inventory[pid][kind].is_empty():
			kind = "dark" if kind == "light" else "light"
		if inventory[pid][kind].is_empty() and not SpellCatalog.pick(Registry.spells, kind,
				Match.disabled_spells, rng).is_empty():
			out.append({"pid": pid, "kind": kind, "height": height})
		_timers[pid] = Match.rules.orb_interval_s
		_next_height[pid] = height + Match.rules.orb_height_step_cells
		_next_kind[pid] = "dark" if kind == "light" else "light"
	return out
