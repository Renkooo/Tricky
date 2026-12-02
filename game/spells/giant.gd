class_name GiantSpell
extends Spell
## Giant spell.


func apply(ctx: SpellContext) -> void:
	ctx.tower.spell_state.queue_variant(PieceDefs.Variant.GIANT)
