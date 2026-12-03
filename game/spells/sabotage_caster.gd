class_name SabotageCaster
extends RefCounted
## Host-side sabotage casts: "sab_next" cycles the sender's item, "sab_send" buys + sends it.


static func cast(sys: SpellSystem, pid: int, kind: String, target: int) -> void:
	var mode := sys.scene.mode as SabotageMode
	if not sys.sabotage or mode == null or pid in Match.left_players:
		return
	if kind == "sab_next":
		mode.cycle_item(pid)
		return
	var id: String = mode.ready_item(pid)
	var targets: Array[int] = SpellRules.targets(pid, target, "opponent")
	if id.is_empty() or targets.is_empty() or not Registry.spells.has(id):
		return
	var params: Dictionary = sys.prepare_effect(id, mode.ctx.towers[targets[0]])
	if params.is_empty():
		return
	params["caster"] = pid
	sys._apply_effect(id, targets[0], params, 1.0)
	Net.match_sync.send_spell_effect(id, targets[0], params, 1.0)
	mode.spend(pid, targets[0])
