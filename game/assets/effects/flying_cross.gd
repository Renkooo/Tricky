class_name FlyingCross
extends Node2D
## Visual only: a blinking red cross that flies from where a piece was lost to the heart it cost, spinning
## once and shrinking (Tuning.fx_cross_time, ease-in). The target is re-read every frame (the hearts move).
## Lost at the bottom it rises first and swings sideways later; lost at a side it is the other way round.

const SIZE := 22.0
const LATE := 0.3  ## s the second axis waits
const SPIN_DELAY := 0.2

var target_fn: Callable
var spin_dir: float = 1.0  ## +1 clockwise
var from_bottom: bool = true
var _start: Vector2
var _t: float = 0.0


func _ready() -> void:
	_start = global_position
	z_index = 30


func _process(delta: float) -> void:
	_t += delta
	var dur: float = maxf(Tuning.fx_cross_time, 0.05)
	var target: Vector2 = target_fn.call() if target_fn.is_valid() else _start
	var px: float = _ease(_t - (LATE if from_bottom else 0.0), dur - (LATE if from_bottom else 0.0))
	var py: float = _ease(_t - (0.0 if from_bottom else LATE), dur - (0.0 if from_bottom else LATE))
	global_position = Vector2(lerpf(_start.x, target.x, px), lerpf(_start.y, target.y, py))
	scale = Vector2.ONE * (1.0 - py * 0.7)
	rotation = spin_dir * TAU * _ease(_t - SPIN_DELAY, dur)
	if _t >= dur:
		queue_free()
	queue_redraw()


## Ease-in-quad progress of `t` over `len` (0 before the start, 1 at the end).
static func _ease(t: float, len: float) -> float:
	var k: float = clampf(t / maxf(len, 0.001), 0.0, 1.0)
	return k * k


func _draw() -> void:
	var on: bool = fmod(_t, 0.16) < 0.11  # blink
	var col := Color("e8475f") if on else Color(1.0, 0.85, 0.85)
	for a: float in [PI / 4.0, -PI / 4.0]:
		var d := Vector2.from_angle(a) * SIZE
		draw_line(-d, d, Color(1, 1, 1, 0.9), 11.0, true)
		draw_line(-d, d, col, 7.0, true)
