class_name LightningSpell
extends Spell
## Lightning spell.


func apply(ctx: SpellContext) -> void:
	ctx.tower.remove_piece(int(ctx.params.get("piece_id", -1)))


func can_cast(target: Object) -> bool:
	return not target.get_settled_pieces().is_empty()


func prepare(target: Object, rng: RandomNumberGenerator) -> Dictionary:
	var pieces: Array = target.get_settled_pieces()
	return {"piece_id": pieces[rng.randi_range(0, pieces.size() - 1)].id}


func host_prepare(target: Object, params: Dictionary) -> void:
	if target is RemoteTowerProxy:
		target.remove_piece(params.piece_id)
