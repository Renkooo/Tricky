class_name MeteorChaos
extends ChaosEvent
## A heavy round object falls on ONE random tower.


func make_params(rng: RandomNumberGenerator, ids: Array[int]) -> Dictionary:
	return {"target": ids[rng.randi_range(0, ids.size() - 1)] if not ids.is_empty() else -1,
			"x": rng.randf_range(0.1, 0.9)}  # x = fraction of the grid width


func apply(ctx: ChaosContext) -> void:
	if int(ctx.params.get("target", -1)) == ctx.player_id:
		ctx.tower.spawn_meteor(float(ctx.params.get("x", 0.5)) * ctx.tower.grid_width_px() / Grid.CELL)
