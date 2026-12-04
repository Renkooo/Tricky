class_name ColumnViews
extends CanvasLayer
## One screen column per tower, each a SubViewport that shares the match's World2D and has its own
## TowerCamera: every column scrolls with ITS tower at the same fixed scale (Tuning.camera_local/opponent_visible_cells),
## whatever the others do. Columns sit under the top HUD band, side by side with a thin gap, over the shared
## painted background (layer -10). The main viewport's camera is parked far away (nothing of the world shows
## there) and only mirrors the local column's movement so the background parallax still follows the player.

const GAP := 12.0
const PAD_CELLS := 1.5  ## spare cells each side of the platform (minimum column width)
const FAR := Vector2(0.0, 4.0e6)

var scene: MatchScene  ## set before add_child
var stride_px: float = 0.0  ## distance between tower origins (a column never shows its neighbour)
var _cols: Dictionary[int, Dictionary] = {}  ## frame id -> {sub, cam, back, tex}
var _bg_cam := Camera2D.new()
var _rect: Dictionary[int, Rect2] = {}


func _ready() -> void:
	layer = -5
	scene.add_child(_bg_cam)
	_bg_cam.position = FAR


func _exit_tree() -> void:
	if is_instance_valid(_bg_cam):
		_bg_cam.queue_free()


## Drops the old columns and makes one per frame of the scene (call after the round's towers exist).
func rebuild() -> void:
	for c: Dictionary in _cols.values():
		for n: Node in [c["sub"], c["back"], c["tex"]]:
			n.queue_free()
	_cols.clear()
	_rect.clear()
	for id: int in scene.frames:
		var sub := SubViewport.new()
		sub.transparent_bg = true
		sub.world_2d = get_viewport().world_2d
		sub.size = Vector2i(64, 64)
		var cam := TowerCamera.new()
		sub.add_child(cam)
		add_child(sub)
		var back := ColorRect.new()
		back.color = Color(0.0, 0.0, 0.0, 0.12)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(back)
		var tex := TextureRect.new()
		tex.texture = sub.get_texture()
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_SCALE
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tex)
		_cols[id] = {"sub": sub, "cam": cam, "back": back, "tex": tex}
	_layout()


## Screen rect of the local player's column (Rect2() when there is none).
func local_rect() -> Rect2:
	var id: int = Match.local_player_id
	if not _rect.has(id):
		for pid: int in scene.frames:  # co-op: the team tower is the local frame too
			if scene.frames[pid] == scene.towers.get(id):
				return _rect.get(pid, Rect2())
	return _rect.get(id, Rect2())


## Camera shake (Tuning triple [x px, y px, s]) on the column of frame `id`.
func shake(id: int, spec: Array) -> void:
	if _cols.has(id):
		(_cols[id]["cam"] as TowerCamera).shake_by(spec)


## World rect the column of frame `id` currently shows (Rect2() when there is none).
func view_rect(id: int) -> Rect2:
	if not _cols.has(id):
		return Rect2()
	var cam: TowerCamera = _cols[id]["cam"]
	var size: Vector2 = Vector2((_cols[id]["sub"] as SubViewport).size_2d_override) / cam.zoom
	return Rect2(cam.position - size * 0.5, size)


func _process(_delta: float) -> void:
	if scene.mode != null and Match.ctx != null and not _cols.is_empty():
		_layout()


func _is_local(id: int) -> bool:
	return id == Match.local_player_id or scene.frames[id] == scene.towers.get(Match.local_player_id)


## Local column first (left), always `camera.local_share` of the width (René: fixed 60 %); opponents split
## the rest equally at their own, smaller scale. No local tower (spectator): equal columns.
func _layout() -> void:
	var ids: Array = _cols.keys().filter(func(i: int) -> bool: return scene.frames.has(i))
	ids.sort_custom(func(a: int, b: int) -> bool:
		if _is_local(a) != _is_local(b):
			return _is_local(a)
		return scene.frames[a].position.x < scene.frames[b].position.x)
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var k: float = vp.y / 1080.0
	var y0: float = MatchScene.HUD_TOP_PX * k
	var h: float = vp.y - y0 - 8.0 * k
	var n: int = maxi(ids.size(), 1)
	var has_local: bool = not ids.is_empty() and _is_local(ids[0])
	var share: float = 1.0 / n
	if has_local and n > 1:
		share = Tuning.camera_local_share
	var avail: float = vp.x - (n + 1) * GAP
	var widths: Array[float] = []
	for i in ids.size():
		var local: bool = has_local and i == 0
		var cells: float = Tuning.camera_local_visible_cells if local else Tuning.camera_opponent_visible_cells
		var w: float = avail * share if local else (avail * (1.0 - share) / (n - 1) if has_local else avail / n)
		widths.append(minf(w, stride_px * h / (cells * Grid.CELL)))  # no neighbour in view
	var total: float = (n - 1) * GAP
	for w: float in widths:
		total += w
	var x: float = (vp.x - total) * 0.5
	var px: float = get_viewport().get_final_transform().get_scale().x  # window pixels per UI px: stay sharp
	var mid: float = _platform_mid_x()
	var min_w: float = TowerBuilder.platform_width_px(Match.ctx.map) + 2.0 * maxf(PAD_CELLS,
			MatchCosmetics.side_pad_cells(Match.ctx.map)) * Grid.CELL
	for i in ids.size():
		var c: Dictionary = _cols[ids[i]]
		var f: Node2D = scene.frames[ids[i]]
		var r := Rect2(x, y0, widths[i], h)
		x += widths[i] + GAP
		_rect[ids[i]] = r
		(c["back"] as ColorRect).position = r.position
		(c["back"] as ColorRect).size = r.size
		(c["tex"] as TextureRect).position = r.position
		(c["tex"] as TextureRect).size = r.size
		var sub: SubViewport = c["sub"]
		var px_size := Vector2i((r.size * px).round())
		if sub.size != px_size:
			sub.size = px_size
		sub.size_2d_override = Vector2i(r.size.round())
		sub.size_2d_override_stretch = true
		var cam: TowerCamera = c["cam"]
		var local_col: bool = _is_local(ids[i])
		cam.frame_fixed(f.position.y + f.get_base_y() + MatchCosmetics.below_px(),
				f.position.y + f.get_spawn_top_y() - Grid.CELL, f.position.x + mid, r.size, min_w,
				Tuning.camera_local_visible_cells if local_col else Tuning.camera_opponent_visible_cells)
		if local_col:
			_bg_cam.position = FAR + cam.position


func _platform_mid_x() -> float:
	var lo: float = INF
	var hi: float = -INF
	for c: Dictionary in Match.ctx.map.get("platform", []):
		lo = minf(lo, float(c["x"]))
		hi = maxf(hi, float(c["x"]) + 1.0)
	return (lo + hi) * 0.5 * Grid.CELL if is_finite(lo) else 0.0
