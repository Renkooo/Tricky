class_name ShrinkSpell
extends Spell
## Shrink spell.


func apply(ctx: SpellContext) -> void:
	ctx.tower.spell_state.queue_variant(PieceDefs.Variant.SHRUNK)
