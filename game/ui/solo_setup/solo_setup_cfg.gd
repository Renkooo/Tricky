class_name SoloSetupCfg
extends RefCounted
## Pure helper of the solo setup screen: display names and the Match.configure dictionary.

const MIN_ROUNDS := 1
const MAX_ROUNDS := 15
const DEFAULT_ROUNDS := 3

# Temporary English names (translation keys come in M8); mode.json `name_key` stays untouched.
const _MODE_NAMES: Dictionary[String, String] = {"race": "Race", "survival": "Survival", "puzzle": "Puzzle"}
const _DIFFICULTY_NAMES: Dictionary[String, String] = {"easy": "Easy", "medium": "Medium", "hard": "Hard"}


static func mode_name(id: String) -> String:
	return _MODE_NAMES.get(id, id)


static func difficulty_name(id: String) -> String:
	return _DIFFICULTY_NAMES.get(id, id)


## Config for a single local player (id 0). `map_id` may be Match.RANDOM_MAP.
static func build(mode_id: String, map_id: String, difficulty_id: String, rounds: int) -> Dictionary:
	return {"mode_id": mode_id, "map_id": map_id, "difficulty_id": difficulty_id,
			"rounds": clampi(rounds, MIN_ROUNDS, MAX_ROUNDS), "player_ids": [0], "local_player_id": 0,
			"seed": randi()}
