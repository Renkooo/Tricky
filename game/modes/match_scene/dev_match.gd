extends Node
## Dev entry: `godot --path game res://modes/match_scene/dev_match.tscn [-- mode=survival difficulty=hard bots=N]` (coop: 1 bot by default = a team of 2`.
## Starts a solo match and auto-starts the next round a few seconds after each round ends.

const MODE_ID := "race"
const DIFFICULTY_ID := "medium"
const ROUNDS := 3
const NEXT_ROUND_DELAY_S := 3.0


func _ready() -> void:
	var mode_id: String = MODE_ID
	var difficulty: String = DIFFICULTY_ID
	var bot_count: int = 1 if mode_id == "coop" else 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("bots="):
			bot_count = int(arg.trim_prefix("bots="))
		elif arg.begins_with("mode="):
			mode_id = arg.trim_prefix("mode=")
		elif arg.begins_with("difficulty="):
			difficulty = arg.trim_prefix("difficulty=")
	var ok: bool = Match.configure(SoloSetupCfg.build_training(mode_id, "random", difficulty, ROUNDS,
			bot_count, "medium") if bot_count > 0 else {"mode_id": mode_id, "map_id": "random",
			"difficulty_id": difficulty, "rounds": ROUNDS, "player_ids": [0]})
	if not ok:
		return
	add_child((load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate())
	Match.phase_changed.connect(_on_phase)
	Match.start_match()


func _on_phase(phase: int) -> void:
	if phase == Match.Phase.ROUND_END:
		await get_tree().create_timer(NEXT_ROUND_DELAY_S).timeout
		Match.start_next_round()
	elif phase == Match.Phase.MATCH_END:
		print("Match over: ", Match.get_standings())
