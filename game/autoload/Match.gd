extends Node
## Current match state: config, rules, phase, rounds, scores. Host-authoritative later (M3):
## every state change goes through the public methods below so net/match_sync can wrap them.
## Flow: LOBBY -> COUNTDOWN -> PLAYING -> ROUND_END -> COUNTDOWN ... -> MATCH_END.
## (After the last round the phase goes straight to MATCH_END.)

enum Phase { LOBBY, COUNTDOWN, PLAYING, ROUND_END, MATCH_END }

signal phase_changed(phase: int)

const COUNTDOWN_S := 3.0  ## overridden by mode value `countdown_s`
const DEFAULT_ROUNDS := 5
const RANDOM_MAP := "random"
const _MODIFIER_KEYS: Array[String] = ["wind", "gravity_tilt"]

var phase: Phase = Phase.LOBBY
var mode_id: String = ""
var map_id: String = ""  ## resolved (never "random")
var difficulty_id: String = ""
var rounds: int = 0
var round_index: int = 0  ## 1-based, 0 before the first round
var player_ids: Array[int] = []
var local_player_id: int = 0
## Online match (cfg `online`): the host runs the rules for everybody, clients mirror its phases.
var online: bool = false
## [{player_id, peer_id, name, is_bot}] (cfg `players`, online only).
var players: Array[Dictionary] = []
var match_seed: int = 0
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


func _lookup(key: String, value: int, result: String) -> int:
	for p in players:
		if p[key] == value:
			return p[result]
	return -1


## Advances the countdown (called every frame; tests call it directly).
func tick(delta: float) -> void:
	if phase != Phase.COUNTDOWN:
		return
	countdown_left = maxf(countdown_left - delta, 0.0)
	if countdown_left <= 0.0 and is_authority():  # clients wait for the host's PLAYING
		_set_phase(Phase.PLAYING)


## Resolves rules for a preset with custom overrides (flat RuleSet field names, wind and
## gravity_tilt allowed). Unknown preset -> push_error and defaults.
static func resolve_rules(preset: Dictionary, overrides: Dictionary = {}) -> RuleSet:
	var d: Dictionary = preset.duplicate(true)
	var mods: Dictionary = d.get("modifiers", {})
	for k: String in overrides:
		if k in _MODIFIER_KEYS:
			mods[k] = overrides[k]
		else:
			d[k] = overrides[k]
	d["modifiers"] = mods
	return RuleSet.from_dict(d)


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
	var map_name: String = _pick_map(mid, cfg.get("map_id", RANDOM_MAP), seed_value)
	if map_name.is_empty():
		return false
	reset(false)
	online = bool(cfg.get("online", false)) and Net.is_online()
	players.assign(cfg.get("players", []))
	_mode_def = mdef
	mode_id = mid
	map_id = map_name
	_map_def = Registry.maps[map_name]
	difficulty_id = cfg["difficulty_id"]
	rounds = maxi(int(cfg.get("rounds", DEFAULT_ROUNDS)), 1)
	player_ids = ids
	local_player_id = int(cfg.get("local_player_id", ids[0]))
	match_seed = seed_value
	rules = resolve_rules(preset, cfg.get("rule_overrides", {}))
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
	ctx.mode_values = MatchContext.merge_mode_values(_mode_def, _map_def, difficulty_id)
	ctx.seed_value = hash([match_seed, round_index]) & 0x7fffffff
	countdown_left = float(ctx.mode_values.get("countdown_s", COUNTDOWN_S))
	_set_phase(Phase.COUNTDOWN)


## MatchScene reports the finished round: `ranking` best first, `stats` = GameMode.get_round_result().
func report_round_finished(ranking: Array[int], stats: Dictionary = {}) -> void:
	if phase != Phase.PLAYING:
		push_error("Match.report_round_finished: not PLAYING")
		return
	var pts: Dictionary[int, int] = RoundScorer.points_for(ranking, point_table)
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
	var ids: Array[int] = player_ids.duplicate()
	ids.sort_custom(func(a: int, b: int) -> bool:
		return scores.get(a, 0) > scores.get(b, 0) or (scores.get(a, 0) == scores.get(b, 0) and a < b))
	var out: Array[Dictionary] = []
	for i in ids.size():
		var rank: int = i + 1
		if i > 0 and scores.get(ids[i], 0) == out[i - 1]["score"]:
			rank = out[i - 1]["rank"]
		out.append({"player_id": ids[i], "score": scores.get(ids[i], 0), "rank": rank})
	return out


## Back to LOBBY, forgetting the match (online: locally only; the host re-opens joining).
## `clear_lock` false is used by configure() (the lobby set the join lock for this very match).
func reset(clear_lock: bool = true) -> void:
	if clear_lock and Net.is_host():
		Net.join_lock = ""
	online = false
	players.clear()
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


func _pick_map(mid: String, wanted: String, seed_value: int) -> String:
	var options: Array[String] = Registry.maps_for_mode(mid)
	if wanted == RANDOM_MAP:
		if options.is_empty():
			push_error("Match.configure: no map supports mode '%s'" % mid)
			return ""
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		return options[rng.randi_range(0, options.size() - 1)]
	if wanted not in options:
		push_error("Match.configure: map '%s' does not exist or does not support '%s'" % [wanted, mid])
		return ""
	return wanted
