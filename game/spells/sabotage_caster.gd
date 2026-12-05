class_name SabotageCaster
extends RefCounted
## Host-side sabotage casts: "sab_next" cycles the sender's item, "sab_send" buys + sends it
## to every opponent (each gets its own prepared effect; points are spent once).


static func cast(sys: SpellSystem, pid: int, kind: String) -> void:
	var mode := sys.scene.mode as SabotageMode
	if not sys.sabotage or mode == null or pid in Match.left_players:
		return
	if kind == "sab_next":
		mode.cycle_item(pid)
		return
	var id: String = mode.ready_item(pid)
	var targets: Array[int] = SpellRules.targets(pid, "all", mode.ctx.towers)
	if id.is_empty() or targets.is_empty() or not Registry.spells.has(id):
		return
	var prepared: Dictionary = sys.prepare_all(id, targets, mode.ctx.towers, pid)
	if prepared.is_empty():
		return
	for victim: int in prepared:
		sys._apply_effect(id, victim, prepared[victim], 1.0)
		Net.match_sync.send_spell_effect(id, victim, prepared[victim], 1.0)
	mode.spend(pid, prepared.keys()[0])  # points are charged once per send
