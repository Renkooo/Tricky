class_name TowerCamera
extends Camera2D
## Frames a vertical world range [top_y, bottom_y] (y up is negative): zoom fits the range
## into the viewport height (between Tuning.camera_min/max_visible_cells; a taller range keeps the TOP in view and crops the bottom).
## Single tower: `track()`. Shared multiplayer view (M3): call `frame_range()` every frame
## with the union of all towers' ranges.

var _tower: Tower
var _center_x: float = 0.0
var _min_width: float = 0.0
var _target_zoom: float = 1.0
var _target_pos: Vector2 = Vector2.ZERO
var _snap: bool = true
var _shake_amount: Vector2 = Vector2.ZERO
var _shake_left: float = 0.0


## Pure helper. Returns {"zoom": float, "center_y": float} for a range (px, bottom_y >= top_y)
## in a viewport of `viewport` px; the visible width is at least `min_width` px (0 = ignore).
## `reserve_top` / `reserve_bottom` are screen px kept free of the range for HUD bars / cards.
static func fit(bottom_y: float, top_y: float, viewport: Vector2, min_width: float = 0.0,
		reserve_top: float = 0.0, reserve_bottom: float = 0.0) -> Dictionary:
	var margin: float = Tuning.camera_margin_cells * Grid.CELL
	var top: float = top_y - margin
	var height: float = bottom_y - top_y + 2.0 * margin
	var free: float = maxf(0.2, 1.0 - (reserve_top + reserve_bottom) / viewport.y)  # share of the screen for the range
	var visible: float = clampf(height / free, Tuning.camera_min_visible_cells * Grid.CELL,
			Tuning.camera_max_visible_cells * Grid.CELL)  # taller range: the view stays at max and the top wins (scrolls up)
	if min_width > 0.0:
		visible = maxf(visible, min_width * viewport.y / viewport.x)  # may exceed max: width wins
	var slack: float = maxf(0.0, visible * free - height)
	var view_top: float = top - reserve_top / viewport.y * visible - slack * 0.5
	return {"zoom": viewport.y / visible, "center_y": view_top + visible * 0.5}


## Pure helper for one tower column at a FIXED scale (`cells` visible rows, default camera.local_visible_cells; width wins when the
## column is too narrow for `min_width`). The view sits on the ground (base + characters below) while the
## tower is short and scrolls up to keep `top_y` (the piece spawn) in view once it is taller.
static func fit_fixed(bottom_y: float, top_y: float, viewport: Vector2, min_width: float = 0.0,
		cells: float = 0.0) -> Dictionary:
	var visible: float = (cells if cells > 0.0 else Tuning.camera_local_visible_cells) * Grid.CELL
	if min_width > 0.0:
		visible = maxf(visible, min_width * viewport.y / viewport.x)
	var view_top: float = minf(bottom_y - visible, top_y)
	return {"zoom": viewport.y / visible, "center_y": view_top + visible * 0.5}


## Frame one column with fit_fixed. `viewport` = size of the viewport this camera renders into.
func frame_fixed(bottom_y: float, top_y: float, center_x: float, viewport: Vector2, min_width: float = 0.0,
		cells: float = 0.0) -> void:
	var f: Dictionary = fit_fixed(bottom_y, top_y, viewport, min_width, cells)
	_target_zoom = f["zoom"]
	_target_pos = Vector2(center_x, f["center_y"])
	if _snap:
		_snap = false
		zoom = Vector2.ONE * _target_zoom
		position = _target_pos


## Track one tower. `center_x` is the horizontal centre in the camera's parent space,
## `platform_width_px` the width that must stay visible (plus Tuning.camera_side_cells each side).
func track(tower: Tower, center_x: float, platform_width_px: float = 0.0) -> void:
	_tower = tower
	_center_x = center_x
	_min_width = platform_width_px + 2.0 * Tuning.camera_side_cells * Grid.CELL
	_snap = true
	_frame_tower()


## Frame a range given in the camera's parent space. Smoothed over the next frames.
func frame_range(bottom_y: float, top_y: float, center_x: float, min_width: float = 0.0,
		reserve_top: float = 0.0, reserve_bottom: float = 0.0) -> void:
	var f: Dictionary = fit(bottom_y, top_y, get_viewport_rect().size, min_width, reserve_top, reserve_bottom)
	_target_zoom = f["zoom"]
	_target_pos = Vector2(center_x, f["center_y"])
	if _snap:
		_snap = false
		zoom = Vector2.ONE * _target_zoom
		position = _target_pos


## Random offset up to `amount` px (world) each frame for `duration` s; a stronger shake replaces a weaker
## one. Off when Settings > Video > screen shake is off.
func shake(amount: Vector2, duration: float) -> void:
	if not bool(Settings.get_value("video", "screen_shake", true)):
		return
	if _shake_left <= 0.0 or amount.length() >= _shake_amount.length():
		_shake_amount = amount
		_shake_left = duration


## Shake from a Tuning triple [x px, y px, seconds].
func shake_by(spec: Array) -> void:
	if spec.size() >= 3:
		shake(Vector2(float(spec[0]), float(spec[1])), float(spec[2]))


func _process(delta: float) -> void:
	if _tower != null:
		_frame_tower()
	var k: float = 1.0 - exp(-Tuning.camera_smooth * delta)
	position = position.lerp(_target_pos, k)
	zoom = zoom.lerp(Vector2.ONE * _target_zoom, k)
	_shake_left -= delta
	offset = Vector2(randf_range(-1.0, 1.0) * _shake_amount.x, randf_range(-1.0, 1.0) * _shake_amount.y) \
			if _shake_left > 0.0 else Vector2.ZERO


func _frame_tower() -> void:
	var bottom: float = _tower.position.y + _tower.get_base_y()
	var top: float = _tower.position.y + _tower.get_spawn_top_y() - Tuning.camera_headroom_cells * Grid.CELL
	frame_range(bottom, top, _tower.position.x + _center_x, _min_width)
