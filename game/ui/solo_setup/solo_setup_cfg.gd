class_name SoloSetupCfg
extends RefCounted
## Pure helper of the solo setup screen: display names and the Match.configure dictionary.

const MIN_ROUNDS := 1
const MAX_ROUNDS := 15
const MAX_BOTS := 9  ## + the local player = Net.MAX_PLAYERS (10)
const DEFAULT_ROUNDS := 3

const _DIFFICULTY_NAMES: Dictionary[String, String] = {"easy": "DIFF_EASY", "medium": "DIFF_MEDIUM", "hard": "DIFF_HARD"}


static func mode_name(id: String) -> String:
	return HudFormat.mode_name(id)


static func difficulty_name(id: String) -> String:
	return TranslationServer.translate(_DIFFICULTY_NAMES.get(id, id))


## Roster entry of the offline human (id 0): name and look from Settings > Profile.
static func local_player() -> Dictionary:
	var p: Dictionary = {"player_id": 0, "peer_id": 0, "is_bot": false, "name": Net.display_name()}
	p.merge(Net.lobby.my_saved_cosmetics())
	return p


## Config for a single local player (id 0). `map_id` may be Match.RANDOM_MAP.
static func build(mode_id: String, map_id: String, difficulty_id: String, rounds: int, extra: Dictionary = {}) -> Dictionary:
	var cfg: Dictionary = {"mode_id": mode_id, "map_id": map_id, "difficulty_id": difficulty_id,
			"rounds": clampi(rounds, MIN_ROUNDS, MAX_ROUNDS), "player_ids": [0], "local_player_id": 0,
			"players": [local_player()], "seed": randi()}
	cfg.merge(extra)
	return cfg


static func build_training(mode_id: String, map_id: String, difficulty_id: String, rounds: int,
		bot_count: int, bot_skill: String, extra: Dictionary = {}) -> Dictionary:
	var cfg: Dictionary = build(mode_id, map_id, difficulty_id, rounds, extra)
	var count: int = clampi(bot_count, 1, MAX_BOTS)
	var skill: String = bot_skill if bot_skill in ["easy", "medium", "hard"] else "medium"
	var ids: Array[int] = [0]
	var players: Array[Dictionary] = [local_player()]
	for i in count:
		var pid: int = i + 1
		ids.append(pid)
		players.append({"player_id": pid, "peer_id": -pid, "name": "Bot %d" % pid,
				"is_bot": true, "bot_skill": skill})
	cfg["player_ids"] = ids
	cfg["players"] = players
	return cfg
