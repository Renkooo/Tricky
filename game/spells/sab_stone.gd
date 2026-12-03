class_name SabStoneSpell
extends Spell
## Sabotage: the target's next piece is made of stone.


func apply(ctx: SpellContext) -> void:
	ctx.tower.spell_state.queue_material(String(ctx.config.get("material", "stone")), 1)
