class_name GlueSpell
extends Spell
## Glue spell.


func apply(ctx: SpellContext) -> void:
	ctx.tower.spell_state.queue_material(String(ctx.config.get("material", "glue")), int(ctx.config.get("count", 3)))
