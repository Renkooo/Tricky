class_name LowGravityChaos
extends ChaosEvent
## Moon gravity.


func apply(ctx: ChaosContext) -> void:
	ctx.tower.set_gravity_scale(float(ctx.config.get("gravity_scale", 0.35)))


func revert(ctx: ChaosContext) -> void:
	ctx.tower.set_gravity_scale(1.0)
