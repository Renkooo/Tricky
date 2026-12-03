class_name SabBadPieceSpell
extends Spell
## Sabotage: the target's next piece is an S or Z.


func prepare(_target: Object, rng: RandomNumberGenerator) -> Dictionary:
	return {"kind": PieceDefs.Kind.S if rng.randi() % 2 == 0 else PieceDefs.Kind.Z}


func apply(ctx: SpellContext) -> void:
	ctx.tower.inject_next(int(ctx.params.get("kind", PieceDefs.Kind.S)))
