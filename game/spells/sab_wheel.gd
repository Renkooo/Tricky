class_name SabWheelSpell
extends Spell
## Sabotage: the target's next piece is a wheel (needs PieceDefs.Kind.WHEEL from core).


static func kind() -> int:
	return PieceDefs.Kind.get("WHEEL", -1)


func can_cast(_target: Object) -> bool:
	return kind() != -1


func apply(ctx: SpellContext) -> void:
	ctx.tower.inject_next(kind())
