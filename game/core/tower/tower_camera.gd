class_name TowerCamera
extends Camera2D
## Frames a vertical world range [top_y, bottom_y] (y up is negative): zoom fits the range
## into the viewport height, clamped to [MIN_VISIBLE_CELLS, MAX_VISIBLE_CELLS]. A range taller
## than the maximum keeps the TOP (spawn area + upper tower) and crops the bottom.
## Single tower: `track()`. Shared multiplayer view (M3): call `frame_range()` every frame
## with the union of all towers' ranges.

const SMOOTH := 3.0  # higher = snappier
const MIN_VISIBLE_CELLS := 16.0  # do not zoom in more than this on a short range
const MAX_VISIBLE_CELLS := 32.0  # beyond this the bottom is cropped
const MARGIN_CELLS := 1.0  # extra space above and below the range
const HEADROOM_CELLS := 2.0  # single tower: space above the spawn position
const SIDE_CELLS := 4.0  # horizontal space beyond the platform on each side

var _tower: Tower
var _center_x: float = 0.0
var _min_width: float = 0.0
var _target_zoom: float = 1.0
var _target_pos: Vector2 = Vector2.ZERO
var _snap: bool = true


## Pure helper. Returns {"zoom": float, "center_y": float} for a range (px, bottom_y >= top_y)
## in a viewport of `viewport` px; the visible width is at least `min_width` px (0 = ignore).
static func fit(bottom_y: float, top_y: float, viewport: Vector2, min_width: float = 0.0) -> Dictionary:
	var margin: float = MARGIN_CELLS * Grid.CELL
	var top: float = top_y - margin
	var height: float = bottom_y - top_y + 2.0 * margin
	var visible: float = clampf(height, MIN_VISIBLE_CELLS * Grid.CELL, MAX_VISIBLE_CELLS * Grid.CELL)
	if min_width > 0.0:
		visible = maxf(visible, min_width * viewport.y / viewport.x)  # may exceed MAX: width wins
	var center_y: float = top + visible * 0.5 if height > visible else (top + bottom_y + margin) * 0.5
	return {"zoom": viewport.y / visible, "center_y": center_y}


## Track one tower. `center_x` is the horizontal centre in the camera's parent space,
## `platform_width_px` the width that must stay visible (plus SIDE_CELLS each side).
func track(tower: Tower, center_x: float, platform_width_px: float = 0.0) -> void:
	_tower = tower
	_center_x = center_x
	_min_width = platform_width_px + 2.0 * SIDE_CELLS * Grid.CELL
	_snap = true
	_frame_tower()


## Frame a range given in the camera's parent space. Smoothed over the next frames.
func frame_range(bottom_y: float, top_y: float, center_x: float, min_width: float = 0.0) -> void:
	var f: Dictionary = fit(bottom_y, top_y, get_viewport_rect().size, min_width)
	_target_zoom = f["zoom"]
	_target_pos = Vector2(center_x, f["center_y"])
	if _snap:
		_snap = false
		zoom = Vector2.ONE * _target_zoom
		position = _target_pos


func _process(delta: float) -> void:
	if _tower != null:
		_frame_tower()
	var k: float = 1.0 - exp(-SMOOTH * delta)
	position = position.lerp(_target_pos, k)
	zoom = zoom.lerp(Vector2.ONE * _target_zoom, k)


func _frame_tower() -> void:
	var bottom: float = _tower.position.y + _tower.get_base_y()
	var top: float = _tower.position.y + _tower.get_spawn_top_y() - HEADROOM_CELLS * Grid.CELL
	frame_range(bottom, top, _tower.position.x + _center_x, _min_width)
