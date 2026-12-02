class_name MirrorSpell
extends Spell
## Mirror spell.


func apply(ctx: SpellContext) -> void:
	ctx.tower.spell_state.mirror_controls = true


func revert(ctx: SpellContext) -> void:
	ctx.tower.spell_state.mirror_controls = false
