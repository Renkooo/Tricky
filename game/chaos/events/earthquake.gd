class_name EarthquakeChaos
extends ChaosEvent
## Reuses the earthquake spell.


func apply(ctx: ChaosContext) -> void:
	ctx.run_spell("earthquake")


func revert(ctx: ChaosContext) -> void:
	ctx.end_spell("earthquake")
