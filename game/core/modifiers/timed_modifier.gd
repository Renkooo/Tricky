class_name TimedModifier
extends Node
## Base for periodic per-tower modifiers: wait (warning `warning_lead` s before the start),
## active for `duration`, then wait again. Subclasses override the `_on_*` hooks and the ranges.

enum Phase { WAIT, ACTIVE }

## 0..1, already clamped (RuleSet + map).
var strength: float = 0.0

var _tower: Tower
var _schedule: EventSchedule
var _phase: Phase = Phase.WAIT
var _event: Dictionary = {}
var _left: float = 0.0
var _elapsed: float = 0.0
var _warned: bool = false


## Call after add_child. `p_seed` makes the event sequence deterministic.
func setup(p_tower: Tower, p_strength: float, p_seed: int) -> void:
	_tower = p_tower
	strength = clampf(p_strength, 0.0, 1.0)
	_schedule = EventSchedule.new(p_seed)
	_plan_next()


func is_active() -> bool:
	return _phase == Phase.ACTIVE


## Skip the waiting and start an event now (debug, chaos events, tests).
func start_now(dir: int, duration: float) -> void:
	_event = {"dir": dir, "duration": duration}
	_begin()


func _physics_process(delta: float) -> void:
	if _schedule == null:
		return
	if _phase == Phase.WAIT:
		_left -= delta
		if not _warned and _left <= Tuning.modifiers_warning_lead:
			_warned = true
			_on_warning(int(_event["dir"]), maxf(_left, 0.0))
		if _left <= 0.0:
			_begin()
	else:
		_elapsed += delta
		_on_tick(delta, _elapsed, float(_event["duration"]))
		if _elapsed >= float(_event["duration"]):
			_phase = Phase.WAIT
			_on_end()
			_plan_next()


func _plan_next() -> void:
	_event = _schedule.next(_gap_range(), _duration_range())
	_left = maxf(float(_event["gap"]), Tuning.modifiers_warning_lead)
	_warned = false
	_phase = Phase.WAIT


func _begin() -> void:
	_phase = Phase.ACTIVE
	_elapsed = 0.0
	_on_start(int(_event["dir"]), float(_event["duration"]))


func _gap_range() -> Vector2:
	return Vector2.ONE


func _duration_range() -> Vector2:
	return Vector2.ONE


func _on_warning(_dir: int, _in_seconds: float) -> void:
	pass


func _on_start(_dir: int, _duration: float) -> void:
	pass


func _on_tick(_delta: float, _elapsed_s: float, _duration: float) -> void:
	pass


func _on_end() -> void:
	pass
