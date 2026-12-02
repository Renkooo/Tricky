class_name WindSpell
extends Spell
## Wind spell.


func apply(ctx: SpellContext) -> void:
	ctx.runtime.wind(ctx)


func prepare(_target: Object, rng: RandomNumberGenerator) -> Dictionary:
	return {"direction": -1 if rng.randi_range(0, 1) == 0 else 1}


func revert(ctx: SpellContext) -> void:
	ctx.tower.spell_state.wind_accel = 0.0
