class_name FinishGlow
extends Node2D
## Soft pulsing additive glow band along a tower's finish line (child of the Tower; visual only).

var _rect: Rect2
var _t: float = 0.0


func setup(play_rect: Rect2, y: float) -> void:
	_rect = Rect2(play_rect.position.x, y, play_rect.size.x, 0.0)
	z_index = 4


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var pulse: float = 0.75 + 0.25 * sin(_t * 2.2)
	for i in 5:
		var h: float = 4.0 + i * 5.0
		draw_rect(Rect2(_rect.position.x, _rect.position.y - h, _rect.size.x, h * 2.0), Color(0.35, 0.85, 0.45, 0.045 * pulse))
