class_name SabClockSpell
extends Spell
## Sabotage: the target's pieces fall faster for a few seconds (Slow Time inverted).


func apply(ctx: SpellContext) -> void:
	ctx.tower.set_fall_multiplier(float(ctx.config.get("fall_multiplier", 2.0)))


func revert(ctx: SpellContext) -> void:
	ctx.tower.set_fall_multiplier(1.0)
