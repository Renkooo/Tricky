extends Node
## Two-process match smoke test (host + client on localhost, headless). After
## `godot --headless --path game --import --quit`:
##   godot --headless --path game res://net/dev/match_smoke.tscn -- role=host [port=7790] [clients=1] [latency=100 loss=5]
##   godot --headless --path game res://net/dev/match_smoke.tscn -- role=client [ip=127.0.0.1] [port=7790] [latency=100 loss=5]
## Steam: append transport=steam to both commands and lobby=<printed ID> on the client.
## Run Steam on both machines with separate signed-in accounts and use Steam friends.
## `clients=N` (host only): wait for N clients before starting (run N client processes).
## Default `mode=survival`: the client drops every piece off the platform until its lives are gone;
## the host must register that and end the round. Both print the round result, exit 0 = ok.
## `mode=race pieces=40` (bandwidth run): the client hard-drops 40 pieces onto its platform (some fall off),
## waits 5 s and prints Net.stats().
## `full=1 rounds=2 matches=2` (host + clients): plays whole matches over the network: ROUND_END -> next round ->
## MATCH_END -> back to lobby -> next match; milestone lines on, nobody leaves early; exit 0 = all matches finished.

const TIMEOUT_S := 60.0
const FLUSH_S := 0.7
const DROP_INTERVAL_S := 1.6  ## survival: one drop per interval
const STACK_INTERVAL_S := 0.4  ## race: one hard drop per interval
const SETTLE_WAIT_S := 5.0  ## race: measure steady-state bandwidth after the last drop
const SIDE_STEPS := 12  ## full cells moved left to leave the platform

var _args: Dictionary = {}
var _role: String = "host"
var _mode: String = "survival"
var _started: bool = false
var _driving: bool = false
var _t: float = 0.0
var _next: float = 1.0
var _dropped: int = 0
var _stack_target: int = 0
var _clients: int = 1
var _bots: int = 0
var _t_stats: float = 0.0
var _scene: Node
var _result_seen: bool = false
var _spell_check: bool = false
var _spell_index: int = 0
var _spell_received: int = 0
var _next_spell_time: float = 0.0
var _orb_spawned_smoke: bool = false
var _orb_claimed_smoke: bool = false
var _cast_requested_smoke: bool = false
var _all_cast_smoke: bool = false
var _full: bool = false
var _matches_total: int = 1
var _matches_done: int = 0
const SPELL_ORDER: Array[String] = ["slow_time", "scaffold", "glue", "shrink", "ice",
		"mirror", "wind", "earthquake", "giant", "darkness", "curse", "anchor", "lightning"]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_role = _args.get("role", "host")
	_mode = _args.get("mode", "survival")
	_spell_check = _args.get("spells", "0") == "1"
	_full = _args.get("full", "0") == "1"
	_matches_total = int(_args.get("matches", 1))
	_stack_target = int(_args.get("pieces", 40))
	_clients = maxi(int(_args.get("clients", 1)), 1)
	_bots = clampi(int(_args.get("bots", 0)), 0, LobbyState.MAX_SLOTS - 1 - _clients)
	Net.set_player_name(_role)
	if _args.has("look"):  # QA: look=c3,s4,ff0000 -> in-memory only (never saved to settings.cfg)
		var lk: PackedStringArray = _args["look"].split(",")
		for i in 3:
			Settings.config.set_value("player", ["character", "skin", "color"][i], lk[i])
	Net.set_sim(int(_args.get("latency", 0)), float(_args.get("loss", 0.0)))
	Net.lobby.match_starting.connect(_on_match_starting)
	Match.phase_changed.connect(_on_phase)
	Net.match_sync.spell_applied.connect(func(id: String, victim: int, _params: Dictionary, _strength: float) -> void:
		if _spell_check and victim == Match.local_player_id:
			_spell_received += 1
			print("[%s] SPELL APPLIED %s to %d" % [_role, id, victim]))
	get_tree().create_timer(TIMEOUT_S * (6.0 if _full else 1.0)).timeout.connect(_finish.bind(1, "TIMEOUT"))
	Net.lobby.returned_to_lobby.connect(_on_back_in_lobby)
	var port: int = int(_args.get("port", 7790))
	var use_steam: bool = _args.get("transport", "enet") == "steam"
	if use_steam:
		var unavailable := Net.get_steam_unavailable_reason()
		if not unavailable.is_empty():
			_finish(1, unavailable)
			return
	Net.connection_failed.connect(func(r: String) -> void: _finish(1, "connection_failed: " + r))
	if _role == "host":
		if use_steam:
			Net.connected.connect(_on_steam_hosted)
			_check(Net.host_steam(), "host_steam")
		elif Net.host(port) == OK:
			_watch_host_lobby()
		else:
			_finish(1, "Could not host on port %d" % port)
	else:
		Net.connected.connect(func() -> void: Net.lobby.set_ready(true))
		Net.server_lost.connect(func(r: String) -> void:
			_finish(0 if _full and _matches_done >= _matches_total else 1, "server_lost: " + r))
		if use_steam:
			_check(Net.join_steam(int(_args.get("lobby", "0"))), "join_steam")
		else:
			_check(Net.join(_args.get("ip", "127.0.0.1"), port), "join")


func _on_steam_hosted() -> void:
	_watch_host_lobby()
	print("[host] Steam lobby ID ", Net.get_steam_lobby_id())


func _watch_host_lobby() -> void:
	if _bots > 0:
		Net.lobby.set_bots(_bots, _args.get("bot_skill", "hard"))
	Net.lobby.lobby_changed.connect(_host_check)
	Net.peer_left.connect(func(id: int) -> void:
		print("[host] peer_left ", id)
		if _mode != "survival" and not _full:
			_finish(0, "OK (client left)"))


## QA evidence: milestone lines and casts on every peer (the SpellSystem is rebuilt each round).
func _watch_spells() -> void:
	var sp: SpellSystem = (_scene as MatchScene).spells
	if sp == null or sp.has_meta("qa"):
		return
	sp.set_meta("qa", true)
	print("[%s] spell lines: rows=%s by=%s" % [_role, sp.milestones.rows, sp.milestones.by])
	sp.line_claimed.connect(func(pid: int, idx: int, g: Dictionary) -> void:
		print("[%s] LINE_CLAIMED player=%d line=%d granted=%s" % [_role, pid, idx, g]))
	sp.spell_cast.connect(func(caster: int, id: String) -> void:
		print("[%s] CAST caster=%d (bot=%s) spell=%s" % [_role, caster, not Match.bot_skill(caster).is_empty(), id]))


func _check(err: Error, what: String) -> void:
	if err != OK:
		_finish(1, "%s failed: %s" % [what, error_string(err)])


func _host_check() -> void:
	var st: LobbyState = Net.lobby.state
	var humans: int = 0
	for slot: Dictionary in st.slots:
		if not slot.is_bot:
			humans += 1
	if _started or humans < 1 + _clients:
		return
	if not st.slots[0].ready:
		Net.lobby.set_ready(true)
	elif Net.lobby.can_start():
		_started = true
		Net.lobby.set_settings({"mode_id": _mode, "map_id": "random", "difficulty_id": _args.get("difficulty", "medium"),
				"rounds": int(_args.get("rounds", 1)), "spells_enabled": _spell_check or _full})
		Net.lobby.start()


func _on_match_starting(cfg: Dictionary) -> void:
	print("[%s] match_starting: players=%s seed=%s" % [_role, cfg.player_ids, cfg.seed])
	if not Match.configure(cfg):
		_finish(1, "configure failed")
		return
	_scene = (load("res://modes/match_scene/match_scene.tscn") as PackedScene).instantiate()
	add_child(_scene)
	Match.start_match()


func _on_phase(phase: int) -> void:
	print("[%s] phase -> %s" % [_role, Match.Phase.keys()[phase]])
	if phase == Match.Phase.PLAYING:
		_watch_spells()
		print("[%s] LOOKS %s" % [_role, Match.players.map(func(p: Dictionary) -> String:
				return "%s/%s/%s" % [p.get("character"), p.get("skin"), p.get("color")])])
	if phase == Match.Phase.PLAYING and _role == "client":
		_driving = true
	elif phase == Match.Phase.PLAYING and _role == "host" and _spell_check:
		_next_spell_time = _t + 2.0
	elif _full and phase in [Match.Phase.ROUND_END, Match.Phase.MATCH_END]:
		_on_full_phase(phase)
	elif phase == Match.Phase.MATCH_END:
		_result_seen = true
		print("[%s] ROUND RESULT ranking=%s scores=%s stats=%s" % [_role, Match.round_results[0].ranking,
				Match.scores, JSON.stringify(Match.round_results[0].stats)])
		var ranking: Array = Match.round_results[0].ranking
		var ok: bool = _mode != "survival" or (ranking.size() == Match.player_ids.size() and Match.player_ids.has(ranking[0]) and ranking.count(ranking[0]) == 1)  # any valid ranking: bots may win
		if _spell_check and _role == "client":
			ok = ok and (_cast_requested_smoke and _spell_received >= 8 if Match.local_player_id == 1
				else _spell_received >= 1)
		await get_tree().create_timer(FLUSH_S).timeout
		_finish(0 if ok else 1, "OK" if ok else "unexpected ranking")


## `full=1`: the real Results buttons are replaced by the calls they make (main.gd `_on_results_chosen`).
func _on_full_phase(phase: int) -> void:
	var r: Dictionary = Match.round_results[-1]
	print("[%s] %s match=%d round=%d ranking=%s scores=%s" % [_role, Match.Phase.keys()[phase], _matches_done + 1,
			Match.round_index, r.ranking, Match.scores])
	if phase == Match.Phase.MATCH_END:
		_matches_done += 1
	if _role != "host":
		return
	await get_tree().create_timer(2.0).timeout
	if phase == Match.Phase.ROUND_END:
		Match.start_next_round()
	elif _matches_done >= _matches_total:
		print("[host] ALL MATCHES DONE (%d)" % _matches_done)
		await get_tree().create_timer(FLUSH_S).timeout
		_finish(0, "OK (full: %d matches)" % _matches_done)
	else:
		Net.lobby.return_to_lobby()
		_on_back_in_lobby()


## Lobby again (host: after return_to_lobby; clients: via the RPC): free the scene, ready up for the next match.
func _on_back_in_lobby() -> void:
	if not _full or Match.phase == Match.Phase.LOBBY:
		return
	print("[%s] back in lobby (matches done %d)" % [_role, _matches_done])
	if _scene != null:
		_scene.queue_free()
		_scene = null
	_driving = false
	Match.reset()
	_started = false
	if _role == "client":
		Net.lobby.set_ready(true)


func _process(delta: float) -> void:
	_t += delta
	if _spell_check and _role == "host" and Match.phase == Match.Phase.PLAYING \
			and _scene != null and _spell_index < SPELL_ORDER.size() and _t >= _next_spell_time:
		_next_spell_time = _t + 1.0
		var spell_id: String = SPELL_ORDER[_spell_index]
		_spell_index += 1
		(_scene as MatchScene).spells.debug_apply(spell_id)
		print("[host] SPELL SENT %s" % spell_id)
	if _spell_check and Match.phase == Match.Phase.PLAYING and _scene != null:
		var system: SpellSystem = (_scene as MatchScene).spells
		if _role == "host" and Match.player_ids.size() > 2 and not _all_cast_smoke and _spell_index >= 2:
			_all_cast_smoke = true
			system.inventory[0]["dark"] = "ice"
			system.cast("dark")
			print("[host] DARK CAST TO ALL")
		if _role == "host" and not _orb_spawned_smoke and _t >= _next_spell_time - 0.5:
			_orb_spawned_smoke = true
			system._spawn(1, "light", 0.0)
			print("[host] ORB SPAWNED for player 1")
		elif _role == "client" and Match.local_player_id == 1 and not _orb_claimed_smoke \
				and system.orbs.has(Match.local_player_id):
			_orb_claimed_smoke = true
			Net.match_sync.report_orb_claim(Match.local_player_id, system.orbs[Match.local_player_id].id)
			print("[client] ORB CLAIM REQUESTED")
		elif _role == "client" and _orb_claimed_smoke and not _cast_requested_smoke \
				and not system.inventory_for(Match.local_player_id).light.is_empty():
			_cast_requested_smoke = true
			system.cast("light")
			print("[client] LIGHT CAST REQUESTED")
	if _scene != null and _role == "host" and _t - _t_stats >= 1.0 and Match.phase == Match.Phase.PLAYING:
		_t_stats = _t
		var views: Dictionary = (_scene as MatchScene).views
		for id: int in views:
			print("[host] t=%.0f view of player %d: %d pieces, falling=%s, proxy settled=%d, net rx=%.0f B/s tx=%.0f B/s" % [
					_t, id, (views[id] as RemoteTowerView).latest_pieces().size(),
					str((views[id] as RemoteTowerView)._falling_id), (Match.ctx.towers[id] as RemoteTowerProxy).get_settled_pieces().size(),
					Net.stats().rx_bps, Net.stats().tx_bps])
	if not _driving or _t < _next:
		return
	if _mode == "coop":
		_coop_step()
		return
	var tower: Tower = (_scene as MatchScene).towers.get(Match.local_player_id)
	if tower == null:
		return
	if _mode == "survival":
		_next = _t + DROP_INTERVAL_S
		for i in SIDE_STEPS:
			tower.handle_command(PlayerInput.Cmd.MOVE_L_FULL)
		tower.handle_command(PlayerInput.Cmd.HARD_DROP)
		_dropped += 1
		print("[client] drop %d (settled here: %d)" % [_dropped, tower.settled_count()])
	else:
		_stack(tower)


## `mode=coop pieces=N`: every client plays N pieces through the real input path (MatchScene._on_command:
## own team tower or relay to the tower's owner), then reports what its views / towers hold.
func _coop_step() -> void:
	var scene := _scene as MatchScene
	if _dropped >= _stack_target:
		_driving = false
		await get_tree().create_timer(2.0).timeout
		var info: PackedStringArray = []
		for id: int in scene.views:
			var v: RemoteTowerView = scene.views[id]
			info.append("view %d: %d settled, %d falling" % [id, v.latest_pieces().size(), v.latest_falling_all().size()])
		for id: int in scene.towers:
			info.append("tower %d: %d settled, slots=%d" % [id, scene.towers[id].settled_count(), scene.towers[id].slot_count()])
		_finish(0, "OK (coop, player %d slot %d) %s" % [Match.local_player_id,
				scene.slot_of_player.get(Match.local_player_id, -1), "; ".join(info)])
		return
	_next = _t + STACK_INTERVAL_S
	_dropped += 1
	for i in randi_range(0, 4):
		scene._on_command(PlayerInput.Cmd.MOVE_R_HALF if i % 2 == 0 else PlayerInput.Cmd.MOVE_L_HALF, 0)
	scene._on_command(PlayerInput.Cmd.HARD_DROP, 0)


func _stack(tower: Tower) -> void:
	if _dropped >= _stack_target and not _full:
		_driving = false
		await get_tree().create_timer(SETTLE_WAIT_S).timeout
		var s: Dictionary = Net.stats()
		print("[client] BANDWIDTH with %d settled pieces: tx=%.0f B/s rx=%.0f B/s (steady state, unreliable payload only)" % [
				tower.settled_count(), s.tx_bps, s.rx_bps])
		var required: int = 8 if Match.local_player_id == 1 else 1
		_finish(0 if not _spell_check or _spell_received >= required else 1,
				"OK (bandwidth run, %d spells received)" % _spell_received if not _spell_check or _spell_received >= required
				else "too few spells received: %d" % _spell_received)
		return
	_next = _t + STACK_INTERVAL_S
	_dropped += 1
	var steps: int = randi_range(0, 4)
	for i in steps:
		tower.handle_command(PlayerInput.Cmd.MOVE_R_HALF if i % 2 == 0 else PlayerInput.Cmd.MOVE_L_HALF)
	if randf() < 0.5:
		tower.handle_command(PlayerInput.Cmd.ROTATE_CW)
	tower.handle_command(PlayerInput.Cmd.HARD_DROP)
	if int(_t) != int(_t - STACK_INTERVAL_S):
		var s: Dictionary = Net.stats()
		print("[client] t=%.0f settled=%d tx=%.0f B/s rx=%.0f B/s" % [_t, tower.settled_count(), s.tx_bps, s.rx_bps])


func _finish(code: int, msg: String) -> void:
	print("[%s] %s (max unreliable packet %d B, tx=%.0f rx=%.0f B/s)" % [_role, msg, Net.stats().max_packet, Net.stats().tx_bps, Net.stats().rx_bps])
	get_tree().quit(code)
