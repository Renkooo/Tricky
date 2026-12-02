class_name EarthquakeSpell
extends Spell
## Earthquake spell.


func apply(ctx: SpellContext) -> void:
	ctx.runtime.earthquake()


func revert(ctx: SpellContext) -> void:
	ctx.runtime.stop_earthquake()
