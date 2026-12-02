class_name ControlSwapChaos
extends ChaosEvent
## Two random players swap inputs; the host routes them (MatchSync.set_control_swap).


func can_run(ids: Array[int]) -> bool:
	return ids.size() >= 2


func make_params(rng: RandomNumberGenerator, ids: Array[int]) -> Dictionary:
	var pool: Array[int] = ids.duplicate()
	var a: int = pool.pop_at(rng.randi_range(0, pool.size() - 1))
	return {"a": a, "b": pool[rng.randi_range(0, pool.size() - 1)]}


func apply(ctx: ChaosContext) -> void:
	if _host_sync(ctx, "set_control_swap"):
		Net.match_sync.set_control_swap(int(ctx.params.a), int(ctx.params.b))


func revert(ctx: ChaosContext) -> void:
	if _host_sync(ctx, "clear_control_swap"):
		Net.match_sync.clear_control_swap()


func _host_sync(ctx: ChaosContext, method: String) -> bool:
	return ctx.primary and Match.is_authority() and Net.match_sync != null and Net.match_sync.has_method(method)
