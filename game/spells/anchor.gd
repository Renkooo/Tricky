class_name AnchorSpell
extends Spell
## Anchor spell.


func apply(ctx: SpellContext) -> void:
	ctx.runtime.anchor()
