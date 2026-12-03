class_name DarknessChaos
extends ChaosEvent
## Reuses the darkness spell.


func apply(ctx: ChaosContext) -> void:
	ctx.run_spell("darkness")


func revert(ctx: ChaosContext) -> void:
	ctx.end_spell("darkness")
