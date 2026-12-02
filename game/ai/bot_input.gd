class_name BotInput
extends Node
## Generates the same commands as PlayerInput for one host-owned tower.

signal command(cmd: int, arg: int)

var tower: Tower
var mode: GameMode
var skill: String = "medium"
var enabled: bool = false
var spell_system: SpellSystem

var _profile: Dictionary
var _rng := RandomNumberGenerator.new()
var _piece_id: int = -1
var _target: Dictionary = {}
var _delay: float = 0.0
var _action: float = 0.0
var _cast_delay: float = 2.0


func setup(p_tower: Tower, p_mode: GameMode, p_skill: String, seed_value: int) -> void:
	tower = p_tower
	mode = p_mode
	skill = p_skill if p_skill in ["easy", "medium", "hard"] else "medium"
	_profile = Registry.load_json("res://ai/bot_profiles.json")[skill]
	_rng.seed = seed_value


func _process(delta: float) -> void:
	if not enabled or tower == null or Match.phase != Match.Phase.PLAYING:
		return
	_cast_delay -= delta
	if _cast_delay <= 0.0:
		_try_cast()
		_cast_delay = 2.0 + _rng.randf()
	var piece: ControlledPiece = tower.current_piece()
	if piece == null:
		return
	if piece.id != _piece_id:
		_piece_id = piece.id
		_target.clear()
		command.emit(PlayerInput.Cmd.SOFT_DROP_OFF, 0)
		_delay = float(_profile.think_s)
		_action = 0.0
	_delay -= delta
	if _delay > 0.0:
		return
	if _target.is_empty():
		var objective: String = "height" if Match.mode_id == "race" else "survive"
		var hints: Dictionary = {"objective": objective}
		if Match.mode_id == "puzzle":
			hints["danger_height"] = float(mode.ctx.line("laser"))
		var options: Array[Dictionary] = PlacementSearch.search(piece.kind, piece.variant,
				mode.ctx.map, PlacementSearch.heights(mode.ctx.map, tower.get_settled_pieces()), hints)
		if options.is_empty():
			return
		var choice: int = 0
		if _rng.randf() < float(_profile.random_chance):
			choice = _rng.randi_range(0, mini(int(_profile.random_top), options.size()) - 1)
		_target = options[choice]
	_action -= delta
	if _action > 0.0:
		return
	_action = float(_profile.action_s)
	if piece.rot_index != int(_target.rot):
		command.emit(PlayerInput.Cmd.ROTATE_CW, 0)
		return
	var dx: float = float(_target.x) - piece.position.x
	if absf(dx) > Grid.HALF_CELL * 0.35:
		command.emit(PlayerInput.Cmd.MOVE_R_HALF if dx > 0.0 else PlayerInput.Cmd.MOVE_L_HALF, 0)
		return
	if bool(_profile.hard_drop) and int(_target.support) >= 2 and float(_target.holes) < 1.5:
		command.emit(PlayerInput.Cmd.HARD_DROP, 0)
	elif bool(_profile.soft_drop):
		command.emit(PlayerInput.Cmd.SOFT_DROP_ON, 0)


func _try_cast() -> void:
	if spell_system == null or _rng.randf() > float(_profile.cast_chance):
		return
	var inv: Dictionary = spell_system.inventory_for(tower.player_id)
	var leader: int = -1
	var best: float = -INF
	for pid in Match.player_ids:
		if pid == tower.player_id or pid in Match.left_players:
			continue
		var height: float = mode.ctx.towers[pid].get_top_height_cells()
		if height > best:
			best = height
			leader = pid
	if leader < 0:
		return
	if not str(inv.get("dark", "")).is_empty():
		spell_system.cast_for(tower.player_id, "dark", leader)
	elif not str(inv.get("light", "")).is_empty():
		spell_system.cast_for(tower.player_id, "light", leader)
