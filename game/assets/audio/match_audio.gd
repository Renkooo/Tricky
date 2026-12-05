class_name MatchAudio
extends Node
## Gameplay sound of a MatchScene: wires Tower / SpellSystem / Events / Match signals to `Audio.play_sfx`.
## Hooked from TowerBuilder.add_tower (`watch`), MatchScene (`watch_spells`, `command`). Every id used here
## must exist as assets/audio/sfx/<id>.wav (tests check SFX_IDS).

const SFX_IDS: Array[StringName] = [&"rotate", &"move", &"soft_drop", &"hard_drop", &"land", &"piece_dropped",
		&"spell_cast", &"spell_hit", &"orb_pickup", &"win", &"lose", &"countdown_tick", &"countdown_go",
		&"ui_click", &"ui_hover", &"chaos_warning", &"crumble", &"wind", &"earthquake"]
const OTHER_PLAYERS_DB := -12.0  ## land / drop sounds of towers that are not the local player's
const LOOP_PERIOD_S := 2.7  ## wind / earthquake clips are 3.2 s: a repeat overlaps their faded ends
const LOOP_DB: Dictionary = {&"wind": -7.0, &"earthquake": -4.0}

var _loops: Dictionary = {}  ## sfx id -> active count
var _loop_left: Dictionary = {}  ## sfx id -> seconds until the next repeat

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


func _process(delta: float) -> void:
	_tick_loops(delta)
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
	if player_id != Match.local_player_id:
		return
	# Wind and earthquake are heard for the local tower only (gust modifier, wind / earthquake spell or chaos event).
	if tower.wind != null:
		tower.wind.gust_started.connect(func(_d: int, _t: float) -> void: loop_start(&"wind"))
		tower.wind.gust_ended.connect(func() -> void: loop_end(&"wind"))
	for child in tower.get_children():
		if child is SpellRuntime:
			(child as SpellRuntime).effect_started.connect(_on_effect.bind(true))
			(child as SpellRuntime).effect_ended.connect(_on_effect.bind(false))


func _on_effect(id: String, started: bool) -> void:
	if id != "wind" and id != "earthquake":
		return
	if started:
		loop_start(StringName(id))
	else:
		loop_end(StringName(id))


## Start a repeating swell (counted: nested starts need as many ends). Repeats every LOOP_PERIOD_S.
func loop_start(id: StringName) -> void:
	_loops[id] = int(_loops.get(id, 0)) + 1
	if int(_loops[id]) == 1:
		_loop_left[id] = 0.0


func loop_end(id: StringName) -> void:
	_loops[id] = maxi(int(_loops.get(id, 0)) - 1, 0)


func _tick_loops(delta: float) -> void:
	for id: StringName in _loops:
		if int(_loops[id]) <= 0:
			continue
		_loop_left[id] = float(_loop_left.get(id, 0.0)) - delta
		if float(_loop_left[id]) <= 0.0:
			_loop_left[id] = LOOP_PERIOD_S
			Audio.play_sfx(id, LOOP_DB.get(id, -6.0))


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
