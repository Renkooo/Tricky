class_name SpellLineOverlays
extends RefCounted
## The milestone line markers drawn in every player's frame (one SpellLineOverlay per player).

var _by_player: Dictionary[int, SpellLineOverlay] = {}


func add(scene: MatchScene, ctx: MatchContext, rows: Array[float]) -> void:
	var width_px: float = float(ctx.map.get("grid", {}).get("w", Tower.DEFAULT_GRID.x)) * Grid.CELL
	for pid in ctx.player_ids:
		var frame: Node2D = scene.towers.get(pid, scene.views.get(pid))
		if frame == null or _by_player.has(pid):
			continue
		var ov := SpellLineOverlay.new()
		frame.add_child(ov)
		ov.setup(rows, width_px)
		_by_player[pid] = ov


func claim(pid: int, index: int) -> void:
	if _by_player.has(pid):
		_by_player[pid].claim(index)
