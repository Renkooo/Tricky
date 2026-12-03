class_name MatchAudio
extends Node
## Gameplay sound of a MatchScene: wires Tower / SpellSystem / Events / Match signals to `Audio.play_sfx`.
## Hooked from TowerBuilder.add_tower (`watch`), MatchScene (`watch_spells`, `command`). Every id used here
## must exist as assets/audio/sfx/<id>.wav (tests check SFX_IDS).

const SFX_IDS: Array[StringName] = [&"rotate", &"move", &"soft_drop", &"hard_drop", &"land", &"piece_dropped",
		&"spell_cast", &"spell_hit", &"orb_pickup", &"win", &"lose", &"countdown_tick", &"countdown_go",
		&"ui_click", &"ui_hover", &"chaos_warning", &"crumble"]
const OTHER_PLAYERS_DB := -12.0  ## land / drop sounds of towers that are not the local player's

var _count: int = -1  ## last whole second shown in the countdown
var _inventory: int = 0


func _ready() -> void:
	Events.chaos_announced.connect(_on_chaos)
	Events.round_finished.connect(_on_round_finished)
	Match.phase_changed.connect(_on_phase)


func _exit_tree() -> void:
	Events.chaos_announced.disconnect(_on_chaos)
	Events.round_finished.disconnect(_on_round_finished)
	Match.phase_changed.disconnect(_on_phase)


func _on_chaos(_id: String) -> void:
	Audio.play_sfx(&"chaos_warning")


func _on_phase(p: int) -> void:
	if p == Match.Phase.PLAYING:
		Audio.play_sfx(&"countdown_go")


func _process(_delta: float) -> void:
	if Match.phase != Match.Phase.COUNTDOWN:
		_count = -1
		return
	var s: int = ceili(Match.countdown_left)
	if s != _count and s > 0:
		_count = s
		Audio.play_sfx(&"countdown_tick")


func watch(tower: Tower, player_id: int) -> void:
	var db: float = 0.0 if player_id == Match.local_player_id else OTHER_PLAYERS_DB
	tower.piece_settled.connect(func(_id: int) -> void: Audio.play_sfx(&"land", db))
	tower.piece_dropped.connect(func(_id: int) -> void: Audio.play_sfx(&"piece_dropped", db))
	tower.platform_crumbled.connect(func(_x: int, _y: int) -> void: Audio.play_sfx(&"crumble"))


func watch_spells(spells: SpellSystem) -> void:
	_inventory = 0
	spells.spell_cast.connect(func(_caster: int, _id: String) -> void: Audio.play_sfx(&"spell_hit", -4.0))
	spells.inventory_changed.connect(func() -> void:
		var n: int = 0
		for inv: Dictionary in spells.inventory.values():
			n += int(not String(inv.get("light", "")).is_empty()) + int(not String(inv.get("dark", "")).is_empty())
		if n > _inventory:
			Audio.play_sfx(&"orb_pickup")
		_inventory = n)


## Sound of the local player's own input command (PlayerInput.Cmd).
static func command(cmd: int) -> void:
	match cmd:
		PlayerInput.Cmd.MOVE_L_HALF, PlayerInput.Cmd.MOVE_R_HALF, PlayerInput.Cmd.MOVE_L_FULL, PlayerInput.Cmd.MOVE_R_FULL:
			Audio.play_sfx(&"move", -8.0)
		PlayerInput.Cmd.ROTATE_CW, PlayerInput.Cmd.ROTATE_CCW:
			Audio.play_sfx(&"rotate", -4.0)
		PlayerInput.Cmd.SOFT_DROP_ON:
			Audio.play_sfx(&"soft_drop", -4.0)
		PlayerInput.Cmd.HARD_DROP:
			Audio.play_sfx(&"hard_drop")
		PlayerInput.Cmd.CAST_LIGHT, PlayerInput.Cmd.CAST_DARK:
			Audio.play_sfx(&"spell_cast", -3.0)


func _on_round_finished(ranking: Array[int]) -> void:
	if ranking.is_empty():
		return
	Audio.play_sfx(&"win" if ranking[0] == Match.local_player_id else &"lose")
