class_name WindChaos
extends ChaosEvent
## Wind from a random side; up / down change the fall speed instead.


func make_params(rng: RandomNumberGenerator, _ids: Array[int]) -> Dictionary:
	return {"side": ["left", "right", "up", "down"][rng.randi_range(0, 3)]}


func apply(ctx: ChaosContext) -> void:
	match String(ctx.params.get("side", "left")):
		"up":
			ctx.tower.set_gravity_scale(float(ctx.config.get("up_gravity", 1.6)))
		"down":
			ctx.tower.set_gravity_scale(float(ctx.config.get("down_gravity", 0.5)))
		var side:
			var dir: int = -1 if side == "left" else 1
			if ctx.tower.wind != null:
				ctx.tower.wind.start_now(dir, ctx.duration)
			else:
				ctx.run_spell("wind", {"direction": dir})


func revert(ctx: ChaosContext) -> void:
	ctx.tower.set_gravity_scale(1.0)
	ctx.end_spell("wind")  # tower.wind (if any) ends on its own
