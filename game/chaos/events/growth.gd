class_name GrowthChaos
extends ChaosEvent
## Settled pieces grow for a while.


func apply(ctx: ChaosContext) -> void:
	ctx.tower.set_piece_scale(float(ctx.config.get("scale", 1.1)))


func revert(ctx: ChaosContext) -> void:
	ctx.tower.set_piece_scale(1.0)
