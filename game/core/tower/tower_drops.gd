class_name TowerDrops
extends RefCounted
## Static helpers for Tower: drop-line checks, piece removal, slot-wide queries.


## Frees settled pieces and falling pieces below `line_y`; emits piece_dropped and respawns slots.
static func check(tower: Tower, settled: Array[SettledPiece], slots: Array[TowerSlot], line_y: float) -> void:
	for i in range(settled.size() - 1, -1, -1):
		if settled[i].center_px().y > line_y:
			tower.piece_dropped.emit(settled[i].id)
			settled[i].queue_free()
			settled.remove_at(i)
	for sl in slots:
		var id: int = sl.drop_if_below(line_y)
		if id >= 0:
			tower.piece_dropped.emit(id)
			sl.spawn(tower)


## Removes the settled piece with `id` (queued for deletion). False when not found.
static func remove(settled: Array[SettledPiece], id: int) -> bool:
	for i in settled.size():
		if settled[i].id == id:
			settled[i].queue_free()
			settled.remove_at(i)
			return true
	return false


## Grid size from the map dictionary (default Tower.DEFAULT_GRID).
static func grid_of(map: Dictionary) -> Vector2i:
	var g: Dictionary = map.get("grid", {})
	return Vector2i(int(g.get("w", Tower.DEFAULT_GRID.x)), int(g.get("h", Tower.DEFAULT_GRID.y)))


## `count` co-op slots (at least 1); slot i's queue uses seed + i.
static func make_slots(count: int, base_seed: int) -> Array[TowerSlot]:
	var out: Array[TowerSlot] = []
	for i in maxi(count, 1):
		out.append(TowerSlot.new(i, maxi(count, 1), base_seed))
	return out


## Highest (smallest y) spawn top over all slots.
static func spawn_top_y(slots: Array[TowerSlot]) -> float:
	var y: float = slots[0].spawn_top_y
	for sl in slots:
		y = minf(y, sl.spawn_top_y)
	return y


## Local rect (px) covering the grid plus a margin, down to the drop line.
static func play_rect(grid: Vector2i, drop_line_y: float) -> Rect2:
	var margin: float = Tower.PLAY_MARGIN_CELLS * Grid.CELL
	var top: float = -grid.y * Grid.CELL - margin
	return Rect2(-margin, top, grid.x * Grid.CELL + 2.0 * margin, drop_line_y - top)


## Chaos meteor above the tower at `x_cells`, freed below the drop line.
static func spawn_meteor(tower: Tower, x_cells: float, height: float, drop_line_y: float) -> Meteor:
	var m := Meteor.new()
	m.setup(Vector2(x_cells * Grid.CELL, minf(tower.get_spawn_top_y(), -height * Grid.CELL) - 4.0 * Grid.CELL), drop_line_y + 4.0 * Grid.CELL)
	tower.add_child(m)
	return m


## Spawns the next piece of every slot that has none.
static func spawn_missing(tower: Tower, slots: Array[TowerSlot]) -> void:
	for sl in slots:
		if sl.current == null or sl.current.is_queued_for_deletion():
			sl.spawn(tower)


## A slot's player left (false) or came back (true).
static func set_enabled(tower: Tower, sl: TowerSlot, on: bool) -> void:
	sl.enabled = on
	if not on and sl.current != null:
		sl.current.queue_free()
		sl.current = null
	elif on and sl.current == null:
		sl.spawn(tower)
