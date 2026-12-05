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


## Pure helper, reference-style follow. All heights are px ABOVE `floor_y`: `high` = highest block of any tower in the
## match, `low` = lowest tower, `own` = this column's highest block. The view is `cells` rows tall (wider if `min_width`
## needs it); once the highest block passes `camera.tower_anchor` of that height the view scrolls so it stays at that
## fraction. If the towers differ the view zooms out to also show the lowest one (`camera.low_margin` of the view under
## it), up to `camera.zoom_out_max` times the base height; beyond that the own highest block still stays in view.
## Follows the tower down when it collapses: nothing is delayed or held back.
static func fit_follow(floor_y: float, high: float, low: float, own: float, viewport: Vector2,
		min_width: float = 0.0, cells: float = 0.0) -> Dictionary:
	var base: float = (cells if cells > 0.0 else Tuning.camera_local_visible_cells) * Grid.CELL
	if min_width > 0.0:
		base = maxf(base, min_width * viewport.y / viewport.x)
	var top_h: float = maxf(high + base * (1.0 - Tuning.camera_tower_anchor), base)
	var bottom_h: float = minf(top_h - base, maxf(low - base * Tuning.camera_low_margin, 0.0))
	var visible: float = top_h - bottom_h
	var cap: float = base * maxf(1.0, Tuning.camera_zoom_out_max)
	if visible > cap:  # too far apart: keep the top, crop the bottom, but never lose our own tower top
		visible = cap
		bottom_h = top_h - cap
		var shift: float = bottom_h - (own - Grid.CELL)
		if shift > 0.0:
			bottom_h -= shift
	return {"zoom": viewport.y / visible, "center_y": floor_y - bottom_h - visible * 0.5}


## Local y (px, up = negative) the column must show at its top: the higher of the newest piece spawn and the
## highest settled piece edge (fresh every call, no lagging height), minus Tuning.camera_headroom_cells.
## `frame` = a Tower or a RemoteTowerView (duck-typed: settled pieces or the latest snapshot pieces).
static func column_top_y(frame: Node2D, with_spawn: bool = true) -> float:
	var top: float = frame.get_spawn_top_y() if with_spawn else frame.get_base_y()
	if frame is Tower:
		for p: SettledPiece in (frame as Tower).get_settled_pieces():
			if is_instance_valid(p):
				top = minf(top, p.top_y())
	elif frame.has_method("latest_pieces"):
		var pieces: Dictionary = frame.latest_pieces()
		for id: Variant in pieces:
			var d: Dictionary = pieces[id]
			if int(d.get("kind", -1)) >= 0:
				top = minf(top, -(RemotePiece.top_cells(int(d["kind"]), int(d["rot_index"]), float(d["x"]),
						float(d["y"]), float(d["rot"]), int(d.get("variant", 0))) + 1.0) * Grid.CELL)
	return top - (Tuning.camera_headroom_cells if with_spawn else 0.0) * Grid.CELL


## Pure helper, endgame view (#22): the WHOLE tower from `bottom_y` to the highest block `top_y` fits, with
## `camera.endgame_margin_cells` spare and `endgame_reserve_top/bottom` (fractions of the column height) kept free
## for the result card / action bar. Never closer than `cells` rows (the normal framing); ignores max_visible_cells.
static func fit_whole(bottom_y: float, top_y: float, viewport: Vector2, min_width: float = 0.0,
		cells: float = 0.0) -> Dictionary:
	var margin: float = Tuning.camera_endgame_margin_cells * Grid.CELL
	var rt: float = Tuning.camera_endgame_reserve_top
	var rb: float = Tuning.camera_endgame_reserve_bottom
	var need: float = (bottom_y - top_y + 2.0 * margin) / maxf(0.2, 1.0 - rt - rb)
	var visible: float = maxf(need, (cells if cells > 0.0 else Tuning.camera_local_visible_cells) * Grid.CELL)
	if min_width > 0.0:
		visible = maxf(visible, min_width * viewport.y / viewport.x)
	var view_bottom: float = bottom_y + margin + rb * visible
	return {"zoom": viewport.y / visible, "center_y": view_bottom - visible * 0.5}


## Frame one column at the endgame view (see fit_whole). Smoothed by _process like every framing.
func frame_whole(bottom_y: float, top_y: float, center_x: float, viewport: Vector2, min_width: float = 0.0,
		cells: float = 0.0) -> void:
	var f: Dictionary = fit_whole(bottom_y, top_y, viewport, min_width, cells)
	_target_zoom = f["zoom"]
	_target_pos = Vector2(center_x, f["center_y"])
	if _snap:
		_snap = false
		zoom = Vector2.ONE * _target_zoom
		position = _target_pos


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


## Frame one column with fit_follow (see there). `viewport` = size of the viewport this camera renders into.
func frame_follow(floor_y: float, high: float, low: float, own: float, center_x: float, viewport: Vector2,
		min_width: float = 0.0, cells: float = 0.0) -> void:
	var f: Dictionary = fit_follow(floor_y, high, low, own, viewport, min_width, cells)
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
	var top: float = _tower.position.y + column_top_y(_tower)
	frame_range(bottom, top, _tower.position.x + _center_x, _min_width)
