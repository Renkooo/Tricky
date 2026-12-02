class_name CurseSpell
extends Spell
## Curse spell.


func apply(ctx: SpellContext) -> void:
	ctx.tower.spell_state.queue_material(String(ctx.config.get("material", "rubber")), int(ctx.config.get("count", 2)))
