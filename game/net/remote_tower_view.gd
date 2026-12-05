class_name RemoteTowerView
extends Node2D
## Visual-only copy of another player's tower: platform from the map, settled pieces and the falling
## piece as sprites, built from snapshots (TowerSync feeds `push_snapshot`) and interpolated with a
## ~100 ms buffer. No physics. The host's RemoteTowerProxy reads piece data from here.

const CULL_MARGIN_CELLS := 2.0  ## below the drop line, pieces are forgotten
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
## Vertical lasers: column boundaries in cells (fixed, from the map).
var laser_cols: Array[float] = []:
	set(v):
		laser_cols = v
		queue_redraw()
var origin_x: float = 0.0  ## x of the map's left edge in the parent (y follows the snapshot shift)
## Bumped whenever the piece state changes (cache key for the proxy).
var version: int = 0

var _buffer := SnapshotBuffer.new()
var _base_y: float = 0.0
var _spawn_top_y: float = 0.0
var _art := Node2D.new()  ## painted platform cells (TowerPlatform.paint_cell), behind the pieces
var _cells: Dictionary[Vector2i, String] = {}  ## platform map cell -> type
var _pivot: Vector2i = Vector2i(-1, -1)  ## see-saw hinge cell, (-1, -1) = none
var _angle: float = 0.0
var _width_px: float = 0.0
var _grid_h_px: float = 0.0
var _sprites: Dictionary[int, RemotePiece] = {}
var _falling: RemotePiece
var _falling_id: int = -1
var _more: Dictionary[int, RemotePiece] = {}  ## co-op: falling pieces of the other slots, by piece id
var _material_ids: Array[String] = MaterialDB.ids()


func setup(p_player_id: int, map: Dictionary) -> void:
	player_id = p_player_id
	var g: Dictionary = map.get("grid", {})
	var grid := Vector2i(int(g.get("w", Tower.DEFAULT_GRID.x)), int(g.get("h", Tower.DEFAULT_GRID.y)))
	_width_px = grid.x * Grid.CELL
	_grid_h_px = grid.y * Grid.CELL
	var lowest: int = 0
	for cell: Dictionary in map.get("platform", []):
		lowest = mini(lowest, int(cell["y"]))
	_base_y = -lowest * Grid.CELL
	_spawn_top_y = -(grid.y - 1) * Grid.CELL  # same as Tower's default spawn row until the first snapshot
	_buffer.cull_y = _base_y + (Tuning.tower_drop_line_cells + CULL_MARGIN_CELLS) * Grid.CELL
	_cells.clear()
	_pivot = Vector2i(-1, -1)
	for cell: Dictionary in map.get("platform", []):
		var c := Vector2i(int(cell["x"]), int(cell["y"]))
		_cells[c] = str(cell.get("type", "solid"))
		if _cells[c] == "pivot":
			_pivot = c
	_rebuild_runs()
	position.x = origin_x
	queue_redraw()


## The owner's platform lost a crumble cell (Tower.platform_crumbled, relayed by MatchSync).
func crumble_cell(x: int, y: int) -> void:
	if _cells.erase(Vector2i(x, y)):
		_rebuild_runs()


## Crumble cells still on the platform (RemoteTowerProxy.crumble_cells_left()).
func crumble_cells_left() -> int:
	return _cells.values().count("crumble")


func _rebuild_runs() -> void:
	if _art.get_parent() == null:
		add_child(_art)
		move_child(_art, 0)
	for n in _art.get_children():
		n.queue_free()
	var pivot_px: Vector2 = Grid.map_cell_to_px(_pivot) if _pivot.x >= 0 else Vector2.ZERO
	_art.position = pivot_px
	for c: Vector2i in _cells:
		var kind: int = 2 if _pivot.x >= 0 and c != _pivot else (1 if _cells[c] == "crumble" else 0)
		TowerPlatform.paint_cell(c, kind, pivot_px, c != _pivot and not _cells.has(c + Vector2i(0, 1)), _art)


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


## Every slot's falling piece (co-op), newest snapshot.
func latest_falling_all() -> Array:
	var latest: Dictionary = _buffer.latest()
	var out: Array = [] if latest.get("falling", {}).is_empty() else [latest.falling]
	out.append_array(latest.get("falling_more", []))
	return out


## Set for Puzzle: a removed piece is a zapped one and plays the lightning effect.
var zap_fx: bool = false


## Drops a piece for good (host effect / reported drop).
func remove_piece(id: int) -> void:
	var sp: RemotePiece = _sprites.get(id)
	if zap_fx and sp != null and is_instance_valid(sp):
		var centers := PackedVector2Array()
		for c in PieceDefs.cells(sp.kind, sp.rot_index, sp.variant):
			centers.append(sp.transform * ((Vector2(c) + Vector2(0.5, 0.5)) * Grid.CELL))
		ZapLightning.play(self, centers)
	_buffer.remove_piece(id)
	version += 1


func _process(_delta: float) -> void:
	var s: Dictionary = _buffer.sample(Time.get_ticks_msec() / 1000.0)
	if s.is_empty():
		return
	position = Vector2(origin_x, -int(s.shift_cells) * Grid.CELL)
	if _pivot.x >= 0 and not is_equal_approx(_angle, s.get("angle", 0.0)):
		_angle = s.get("angle", 0.0)
		_art.rotation = _angle
		queue_redraw()
	_sync_pieces(s.pieces)
	_sync_falling(s.falling)
	_sync_more(s.get("falling_more", []))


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
			sp.setup(p.kind, p.rot_index, _tint(p.material), p.get("variant", 0), _material_id(p.material))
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


func _sync_more(list: Array) -> void:
	var seen: Dictionary[int, bool] = {}
	for f: Dictionary in list:
		var id: int = f.id
		seen[id] = true
		var sp: RemotePiece = _more.get(id)
		if sp == null or sp.rot_index != f.rot_index:
			if sp == null:
				sp = RemotePiece.new()
				add_child(sp)
				_more[id] = sp
			sp.setup(f.kind, f.rot_index, Color.WHITE, f.get("variant", 0))
		sp.position = Vector2(f.x, f.y)
	for id: int in _more.keys():
		if not seen.has(id):
			_more[id].queue_free()
			_more.erase(id)


func _material_id(material_index: int) -> String:
	return _material_ids[material_index] if material_index >= 0 and material_index < _material_ids.size() else "wood"


func _tint(material_index: int) -> Color:
	if material_index < 0 or material_index >= _material_ids.size():
		return Color.WHITE
	return MaterialDB.tint(_material_ids[material_index])


func _draw() -> void:
	_line(finish_row, Color(0.3, 1.0, 0.4, 0.9))
	_line(laser_row, Color(1.0, 0.2, 0.2, 0.9))
	for x: float in laser_cols:
		draw_line(Vector2(x * Grid.CELL, -_grid_h_px), Vector2(x * Grid.CELL, 0.0), Color(1.0, 0.2, 0.2, 0.9), LINE_WIDTH)


func _line(row: float, col: Color) -> void:
	if is_finite(row):
		var y: float = -(row + 1.0) * Grid.CELL
		draw_line(Vector2(0.0, y), Vector2(_width_px, y), col, LINE_WIDTH)
