class_name TowerCamera
extends Camera2D
## Follows a tower's top height smoothly. Short tower: keeps the platform in view.
## Tall tower: frames the top few cells plus the spawn area above them.

const SMOOTH := 3.0  # higher = snappier
const MIN_CENTER_CELLS := 9.0  # camera centre height above the platform when short
const TOP_OFFSET_CELLS := 3.0  # when tall: centre this far above the tower top

var _tower: Tower
var _x: float = 0.0


## Track `tower`; `center_x` is the horizontal centre in the camera's parent space.
func track(tower: Tower, center_x: float) -> void:
	_tower = tower
	_x = center_x
	position = _target()


func _process(delta: float) -> void:
	if _tower != null:
		position = position.lerp(_target(), 1.0 - exp(-SMOOTH * delta))


func _target() -> Vector2:
	var cells: float = maxf(MIN_CENTER_CELLS, _tower.get_top_height_cells() + TOP_OFFSET_CELLS)
	return _tower.position + Vector2(_x, -cells * Grid.CELL)
