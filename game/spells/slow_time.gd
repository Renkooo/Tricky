class_name SlowTimeSpell
extends Spell
## Slow Time spell.


func apply(ctx: SpellContext) -> void:
	ctx.tower.set_fall_multiplier(float(ctx.config.get("fall_multiplier", 0.5)))


func revert(ctx: SpellContext) -> void:
	ctx.tower.set_fall_multiplier(1.0)
