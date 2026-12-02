class_name IceSpell
extends Spell
## Ice spell.


func apply(ctx: SpellContext) -> void:
	ctx.tower.spell_state.queue_material(String(ctx.config.get("material", "ice")), int(ctx.config.get("count", 3)))
