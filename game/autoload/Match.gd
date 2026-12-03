extends Node
## Current match state: config, rules, phase, rounds, scores. Host-authoritative later (M3):
## every state change goes through the public methods below so net/match_sync can wrap them.
## Flow: LOBBY -> COUNTDOWN -> PLAYING -> ROUND_END -> COUNTDOWN ... -> MATCH_END.
## (After the last round the phase goes straight to MATCH_END.)

enum Phase { LOBBY, COUNTDOWN, PLAYING, ROUND_END, MATCH_END }

signal phase_changed(phase: int)

const COUNTDOWN_S := 3.0  ## overridden by mode value `countdown_s`
const DEFAULT_ROUNDS := 5
const RANDOM_MAP := MatchSetup.RANDOM_MAP

var phase: Phase = Phase.LOBBY
var mode_id: String = ""
var map_id: String = ""  ## resolved (never "random")
var difficulty_id: String = ""
var rounds: int = 0
var round_index: int = 0  ## 1-based, 0 before the first round
var player_ids: Array[int] = []
## Online players who disconnected: stay in player_ids/standings, the mode drops them at the start
## of every round (MatchScene applies `on_player_left` once PLAYING begins).
var left_players: Array[int] = []
## Co-op towers (by first member id) the host took over after their owner left; kept for the whole match.
var host_owned_towers: Dictionary[int, bool] = {}
var local_player_id: int = 0
## Online match (cfg `online`): the host runs the rules for everybody, clients mirror its phases.
var online: bool = false
var spells_enabled: bool = false
var disabled_spells: Array[String] = []
## [{player_id, peer_id, name, is_bot, bot_skill}] (cfg `players`, online or Training).
var players: Array[Dictionary] = []
var match_seed: int = 0
var _host_values: Dictionary = {}  ## cfg `mode_values`: host overrides, win over mode/map values
var team_size: int = 2  ## team modes: players per team (2|3), cfg `team_size`
var rules: RuleSet
var point_table: Array[int] = RoundScorer.DEFAULT_POINTS
var ctx: MatchContext  ## of the current round
var countdown_left: float = 0.0
var scores: Dictionary[int, int] = {}
## One entry per finished round: {ranking: Array[int], points: {id: int}, stats: {id: {...}}}.
var round_results: Array[Dictionary] = []

var _map_def: Dictionary = {}
var _mode_def: Dictionary = {}


func _ready() -> void:
	Net.server_lost.connect(func(_reason: String) -> void: reset())  # host gone: nothing may keep running


func _process(delta: float) -> void:
	tick(delta)


## True offline and on the host: this peer runs the rules (phase changes, scoring).
func is_authority() -> bool:
	return not online or Net.is_host()


## True on a client of an online match (mirrors the host).
func is_client() -> bool:
	return online and not Net.is_host()


## Peer id that plays `player_id` (online), -1 if unknown.
func peer_of(player_id: int) -> int:
	return _lookup("player_id", player_id, "peer_id")


## Player id played by `peer_id` (online), -1 if unknown.
func player_of_peer(peer_id: int) -> int:
	return _lookup("peer_id", peer_id, "player_id")


func bot_skill(player_id: int) -> String:
	for p in players:
		if int(p.player_id) == player_id and bool(p.get("is_bot", false)):
			return str(p.get("bot_skill", "medium"))
	return ""


func _lookup(key: String, value: int, result: String) -> int:
	for p in players:
		if p[key] == value:
			return p[result]
	return -1


## Host: a player disconnected. Recorded here (any phase); MatchScene applies it when PLAYING.
func mark_left(player_id: int) -> void:
	if player_id not in left_players:
		left_players.append(player_id)


## Advances the countdown (called every frame; tests call it directly).
func tick(delta: float) -> void:
	if phase != Phase.COUNTDOWN:
		return
	countdown_left = maxf(countdown_left - delta, 0.0)
	if countdown_left <= 0.0 and is_authority():  # clients wait for the host's PLAYING
		_set_phase(Phase.PLAYING)


## Sets up a match from {mode_id, map_id ("random" ok), difficulty_id, rounds, player_ids, seed,
## rule_overrides, points, local_player_id}. Returns false (and push_error) if invalid.
func configure(cfg: Dictionary) -> bool:
	var mid: String = cfg.get("mode_id", "")
	var preset: Dictionary = Registry.presets.get(cfg.get("difficulty_id", ""), {})
	var ids: Array[int] = []
	ids.assign(cfg.get("player_ids", [0]))
	if not Registry.modes.has(mid) or preset.is_empty() or ids.is_empty():
		push_error("Match.configure: unknown mode/difficulty or no players: %s" % [cfg])
		return false
	var mdef: Dictionary = Registry.modes[mid]
	if ids.size() < int(mdef["min_players"]) or ids.size() > int(mdef["max_players"]):
		push_error("Match.configure: mode '%s' does not support %d players" % [mid, ids.size()])
		return false
	var seed_value: int = int(cfg.get("seed", randi()))
	var map_name: String = MatchSetup.pick_map(mid, cfg.get("map_id", MatchSetup.RANDOM_MAP), seed_value)
	if map_name.is_empty():
		return false
	reset(false)
	online = bool(cfg.get("online", false)) and Net.is_online()
	players.assign(cfg.get("players", []))
	_mode_def = mdef
	spells_enabled = bool(cfg.get("spells_enabled", mdef.get("spells_default", false)))
	disabled_spells.assign(cfg.get("disabled_spells", []))
	mode_id = mid
	map_id = map_name
	_map_def = Registry.maps[map_name]
	difficulty_id = cfg["difficulty_id"]
	rounds = maxi(int(cfg.get("rounds", DEFAULT_ROUNDS)), 1)
	player_ids = ids
	team_size = clampi(int(cfg.get("team_size", 2)), 2, 3)
	_host_values = MatchSetup.host_values(cfg)
	local_player_id = int(cfg.get("local_player_id", ids[0]))
	match_seed = seed_value
	rules = MatchSetup.resolve_rules(preset, cfg.get("rule_overrides", {}), mdef.get("rules", {}))
	point_table.assign(cfg.get("points", RoundScorer.DEFAULT_POINTS))
	return true


## Starts round 1 (resets scores). Online clients only get ready: the host's round start follows.
func start_match() -> void:
	if mode_id.is_empty() or phase not in [Phase.LOBBY, Phase.MATCH_END]:
		push_error("Match.start_match: not configured or already running")
		return
	scores.clear()
	for id in player_ids:
		scores[id] = 0
	round_results.clear()
	round_index = 0
	Events.match_started.emit()
	if is_authority():
		start_next_round()
	else:
		Net.match_sync.flush_pending()


## Builds the next round's context and starts its countdown.
func start_next_round() -> void:
	if not is_authority():
		print("[match] start_next_round ignored: only the host starts rounds")
		return
	if phase not in [Phase.LOBBY, Phase.ROUND_END, Phase.MATCH_END] or round_index >= rounds:
		push_error("Match.start_next_round: wrong phase (%d) or no rounds left" % phase)
		return
	Net.match_sync.send_round_start(round_index + 1)  # no-op offline
	_begin_round(round_index + 1)


func _begin_round(index: int) -> void:
	round_index = index
	ctx = MatchContext.new()
	ctx.mode_id = mode_id
	ctx.rules = rules
	ctx.map = _map_def
	ctx.player_ids = player_ids
	if _mode_def.get("teams", false):
		ctx.teams = MatchSetup.make_teams(player_ids, team_size)
	ctx.mode_values = MatchContext.merge_mode_values(_mode_def, _map_def, difficulty_id)
	ctx.mode_values.merge(_host_values, true)
	ctx.seed_value = hash([match_seed, round_index]) & 0x7fffffff
	countdown_left = float(ctx.mode_values.get("countdown_s", COUNTDOWN_S))
	_set_phase(Phase.COUNTDOWN)


## MatchScene reports the finished round: `ranking` best first, `stats` = GameMode.get_round_result().
func report_round_finished(ranking: Array[int], stats: Dictionary = {}) -> void:
	if phase != Phase.PLAYING:
		push_error("Match.report_round_finished: not PLAYING")
		return
	var pts: Dictionary[int, int] = RoundScorer.points_for(ranking, point_table) if ctx.teams.is_empty() \
			else RoundScorer.points_for_teams(ranking, ctx.teams, point_table)
	Net.match_sync.send_round_result(ranking, pts, stats)  # no-op offline
	_apply_result(ranking, pts, stats)


## Client: the host's round start / PLAYING / result (MatchSync).
func net_round_start(index: int) -> void:
	if is_client() and phase in [Phase.LOBBY, Phase.ROUND_END, Phase.MATCH_END]:
		_begin_round(index)


func net_playing() -> void:
	if is_client() and phase == Phase.COUNTDOWN:
		countdown_left = 0.0
		_set_phase(Phase.PLAYING)


func net_round_result(ranking: Array[int], pts: Dictionary[int, int], stats: Dictionary) -> void:
	if is_client() and phase in [Phase.COUNTDOWN, Phase.PLAYING]:
		_apply_result(ranking, pts, stats)


func _apply_result(ranking: Array[int], pts: Dictionary[int, int], stats: Dictionary) -> void:
	for id in pts:
		scores[id] = scores.get(id, 0) + pts[id]
	round_results.append({"ranking": ranking, "points": pts, "stats": stats})
	Events.round_finished.emit(ranking)
	_set_phase(Phase.MATCH_END if round_index >= rounds else Phase.ROUND_END)


## [{player_id, score, rank}] best first (ties share a rank, ordered by player id).
func get_standings() -> Array[Dictionary]:
	return MatchSetup.standings(player_ids, scores)


## Back to LOBBY, forgetting the match (online: locally only; the host re-opens joining).
## `clear_lock` false is used by configure() (the lobby set the join lock for this very match).
func reset(clear_lock: bool = true) -> void:
	if clear_lock:
		if Net.is_host():
			Net.join_lock = ""
		Net.match_sync.drop_pending()
	online = false
	spells_enabled = false
	disabled_spells.clear()
	players.clear()
	left_players.clear()
	host_owned_towers.clear()
	mode_id = ""
	map_id = ""
	round_index = 0
	rounds = 0
	scores.clear()
	round_results.clear()
	ctx = null
	countdown_left = 0.0
	if phase != Phase.LOBBY:
		_set_phase(Phase.LOBBY)


func _set_phase(p: Phase) -> void:
	phase = p
	if p == Phase.PLAYING:
		Net.match_sync.send_playing()  # no-op offline / on clients
	phase_changed.emit(p)
