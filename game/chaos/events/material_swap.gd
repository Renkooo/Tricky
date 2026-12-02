class_name MaterialSwapChaos
extends ChaosEvent
## All settled pieces become ice or rubber.


func make_params(rng: RandomNumberGenerator, _ids: Array[int]) -> Dictionary:
	return {"material": "ice" if rng.randi_range(0, 1) == 0 else "rubber"}


func apply(ctx: ChaosContext) -> void:
	ctx.tower.set_material_all(String(ctx.params.get("material", "ice")))


func revert(ctx: ChaosContext) -> void:
	ctx.tower.restore_materials()
