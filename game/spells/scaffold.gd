class_name ScaffoldSpell
extends Spell
## Scaffold spell.


func apply(ctx: SpellContext) -> void:
	ctx.runtime.scaffold(ctx)


func revert(ctx: SpellContext) -> void:
	ctx.runtime.clear_scaffold()
