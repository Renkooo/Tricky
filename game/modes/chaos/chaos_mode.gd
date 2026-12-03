class_name ChaosMode
extends GameMode
## Chaos mode: Race or Survival rules (mode value `base_goal`) while the ChaosScheduler (created
## by MatchScene from mode.json "chaos": true) fires events. Thin wrapper: instantiates the base
## goal mode as a child and forwards every GameMode call to it.

const GOALS: Dictionary[String, String] = {
	"race": "res://modes/race/race_mode.gd",
	"survival": "res://modes/survival/survival_mode.gd",
}

var base: GameMode


func setup(match_ctx: MatchContext) -> void:
	super(match_ctx)
	var goal: String = str(ctx.mode_values.get("base_goal", "race"))
	if not GOALS.has(goal):
		push_error("ChaosMode: unknown base_goal '%s', using race" % goal)
		goal = "race"
	base = (load(GOALS[goal]) as GDScript).new()
	add_child(base)
	base.setup(ctx)
	base.round_finished.connect(func(r: Array[int]) -> void: finish(r))
	base.player_eliminated.connect(func(id: int) -> void: player_eliminated.emit(id))


func on_round_start() -> void:
	base.on_round_start()


func on_piece_settled(player_id: int, piece_id: int) -> void:
	base.on_piece_settled(player_id, piece_id)


func on_piece_dropped(player_id: int, piece_id: int) -> void:
	base.on_piece_dropped(player_id, piece_id)


func on_player_left(player_id: int) -> void:
	base.on_player_left(player_id)


func on_tick(delta: float) -> void:
	super(delta)
	base.on_tick(delta)


func get_ai_hints(player_id: int) -> Dictionary:
	return base.get_ai_hints(player_id)


func get_round_result() -> Dictionary:
	return base.get_round_result()


func get_hud_state(player_id: int) -> Dictionary:
	var out: Dictionary = base.get_hud_state(player_id)
	var scene: Node = get_parent()
	var sched: Variant = scene.get("chaos") if scene != null else null
	if sched is ChaosScheduler:
		var s: Dictionary = (sched as ChaosScheduler).get_hud_state()
		out["chaos_next"] = s["next_event"]
		out["chaos_countdown"] = s["countdown"]
		out["chaos_active"] = s["active"]
	return out
