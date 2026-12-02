class_name TiltChaos
extends ChaosEvent
## Gravity tilts for the event duration (uses the tower's tilt modifier, or a temporary one).


func make_params(rng: RandomNumberGenerator, _ids: Array[int]) -> Dictionary:
	return {"dir": -1 if rng.randi_range(0, 1) == 0 else 1}


func apply(ctx: ChaosContext) -> void:
	var dir: int = int(ctx.params.get("dir", 1))
	if ctx.tower.tilt != null:
		ctx.tower.tilt.start_now(dir, ctx.duration)
		return
	var tilt := GravityTiltModifier.new()
	ctx.tower.add_child(tilt)
	tilt.setup(ctx.tower, ctx.strength, hash("chaos_tilt"))
	tilt.start_now(dir, ctx.duration)
	ctx.state["tilt"] = tilt


func revert(ctx: ChaosContext) -> void:
	var tilt: Node = ctx.state.get("tilt")
	if tilt != null and is_instance_valid(tilt):
		tilt.free()
		ctx.tower.wake_all()
