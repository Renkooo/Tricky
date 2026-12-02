class_name RemoteTowerView
extends Node2D
## Visual-only copy of another player's tower: platform from the map, settled pieces and the falling
## piece as sprites, built from snapshots (TowerSync feeds `push_snapshot`) and interpolated with a
## ~100 ms buffer. No physics. The host's RemoteTowerProxy reads piece data from here.

const CULL_MARGIN_CELLS := 2.0  ## below the drop line, pieces are forgotten
const PLATFORM_COLOR := Color("8d6e63")
const LINE_WIDTH := 3.0

var player_id: int = 0
## Heights in cells (like Tower.get_top_height_cells); INF = no line. Drawn across the play area.
var finish_row: float = INF:
	set(v):
		finish_row = v
		queue_redraw()
var laser_row: float = INF:
	set(v):
		if not is_equal_approx(v, laser_row):
			laser_row = v
			queue_redraw()
var origin_x: float = 0.0  ## x of the map's left edge in the parent (y follows the snapshot shift)
## Bumped whenever the piece state changes (cache key for the proxy).
var version: int = 0

var _buffer := SnapshotBuffer.new()
var _base_y: float = 0.0
var _spawn_top_y: float = 0.0
var _runs: Array[Rect2i] = []
var _width_px: float = 0.0
var _sprites: Dictionary[int, RemotePiece] = {}
var _falling: RemotePiece
var _falling_id: int = -1
var _material_ids: Array[String] = MaterialDB.ids()


func setup(p_player_id: int, map: Dictionary) -> void:
	player_id = p_player_id
	var g: Dictionary = map.get("grid", {})
	var grid := Vector2i(int(g.get("w", Tower.DEFAULT_GRID.x)), int(g.get("h", Tower.DEFAULT_GRID.y)))
	_width_px = grid.x * Grid.CELL
	var lowest: int = 0
	for cell: Dictionary in map.get("platform", []):
		lowest = mini(lowest, int(cell["y"]))
	_base_y = -lowest * Grid.CELL
	_spawn_top_y = -(grid.y - 1) * Grid.CELL  # same as Tower's default spawn row until the first snapshot
	_buffer.cull_y = _base_y + (Tuning.tower_drop_line_cells + CULL_MARGIN_CELLS) * Grid.CELL
	_runs = PlatformBuilder.runs(map)
	position.x = origin_x
	queue_redraw()


## Feed a decoded snapshot (`now` in seconds, default = local clock).
func push_snapshot(snap: Dictionary, now: float = -1.0) -> void:
	if _buffer.push(snap, now if now >= 0.0 else Time.get_ticks_msec() / 1000.0):
		version += 1
		_base_y = snap.base_y
		_spawn_top_y = snap.spawn_top_y


## Local y (px) of the platform base, like Tower.get_base_y().
func get_base_y() -> float:
	return _base_y


## Local y (px) of the newest known piece spawn, like Tower.get_spawn_top_y().
func get_spawn_top_y() -> float:
	return _spawn_top_y


## {id: {x, y, rot, asleep, kind, rot_index, material, top}} of the newest snapshot state.
func latest_pieces() -> Dictionary:
	return _buffer.latest().get("pieces", {})


func latest_falling() -> Dictionary:
	return _buffer.latest().get("falling", {})


## Drops a piece for good (host effect / reported drop).
func remove_piece(id: int) -> void:
	_buffer.remove_piece(id)
	version += 1


func _process(_delta: float) -> void:
	var s: Dictionary = _buffer.sample(Time.get_ticks_msec() / 1000.0)
	if s.is_empty():
		return
	position = Vector2(origin_x, -int(s.shift_cells) * Grid.CELL)
	_sync_pieces(s.pieces)
	_sync_falling(s.falling)


func _sync_pieces(pieces: Dictionary) -> void:
	for id: int in _sprites.keys():
		if not pieces.has(id):
			_sprites[id].queue_free()
			_sprites.erase(id)
	for id: int in pieces:
		var p: Dictionary = pieces[id]
		if p.kind < 0:
			continue
		var sp: RemotePiece = _sprites.get(id)
		if sp == null:
			sp = RemotePiece.new()
			sp.setup(p.kind, p.rot_index, _tint(p.material), p.get("variant", 0))
			add_child(sp)
			_sprites[id] = sp
		sp.position = Vector2(p.x, p.y)
		sp.rotation = p.rot


func _sync_falling(f: Dictionary) -> void:
	if f.is_empty():
		if _falling != null:
			_falling.queue_free()
			_falling = null
		_falling_id = -1
		return
	if _falling == null:
		_falling = RemotePiece.new()
		add_child(_falling)
	if _falling_id != f.id or _falling.rot_index != f.rot_index or _falling.variant != f.get("variant", 0):
		_falling_id = f.id
		_falling.setup(f.kind, f.rot_index, Color.WHITE, f.get("variant", 0))
	_falling.position = Vector2(f.x, f.y)


func _tint(material_index: int) -> Color:
	if material_index < 0 or material_index >= _material_ids.size():
		return Color.WHITE
	return MaterialDB.tint(_material_ids[material_index])


func _draw() -> void:
	for r in _runs:
		var tl: Vector2 = Grid.map_cell_to_px(r.position) - Vector2.ONE * Grid.CELL * 0.5
		draw_rect(Rect2(tl, Vector2(r.size * Grid.CELL)), PLATFORM_COLOR)
	_line(finish_row, Color(0.3, 1.0, 0.4, 0.9))
	_line(laser_row, Color(1.0, 0.2, 0.2, 0.9))


func _line(row: float, col: Color) -> void:
	if is_finite(row):
		var y: float = -(row + 1.0) * Grid.CELL
		draw_line(Vector2(0.0, y), Vector2(_width_px, y), col, LINE_WIDTH)
