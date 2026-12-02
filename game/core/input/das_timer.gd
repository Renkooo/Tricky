class_name DasTimer
extends RefCounted
## Auto-repeat timing for one held key: first repeat after `delay`, then every `interval`.
## The initial press itself is handled by the caller; step() only reports repeats.

var delay: float
var interval: float
var held: bool = false
var _elapsed: float = 0.0
var _next: float = 0.0


func _init(p_delay: float, p_interval: float) -> void:
	delay = p_delay
	interval = p_interval


## Start tracking a freshly pressed key.
func press() -> void:
	held = true
	_elapsed = 0.0
	_next = delay


## Stop tracking.
func release() -> void:
	held = false


## Advance time; returns how many repeat events fired during `delta`.
func step(delta: float) -> int:
	if not held:
		return 0
	_elapsed += delta
	var fired: int = 0
	while _elapsed >= _next:
		fired += 1
		_next += interval
	return fired
