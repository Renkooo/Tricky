class_name BotProfiles
extends RefCounted
## config/bot_profiles.json: res:// first, then the user data folder's config/bot_profiles.json
## deep-merged over it (user keys win; an invalid user file is reported and ignored).

const RES_PATH := "res://config/bot_profiles.json"


## `user_path` empty = <data folder>/config/bot_profiles.json.
static func load_data(user_path: String = "") -> Dictionary:
	var data: Dictionary = Registry.load_json(RES_PATH)
	if user_path.is_empty():
		user_path = Paths.data_dir().path_join("config/bot_profiles.json")
	if FileAccess.file_exists(user_path):
		var user: Dictionary = Registry.load_json(user_path)  # {} + push_error when invalid
		if not user.is_empty():
			deep_merge(data, user)
	return data


static func deep_merge(into: Dictionary, over: Dictionary) -> void:
	for key: Variant in over:
		if into.get(key) is Dictionary and over[key] is Dictionary:
			deep_merge(into[key], over[key])
		else:
			into[key] = over[key]


## What a bot does with its `piece_number`th piece (1-based) of the round once aligned:
## 2 = hard drop (every `hard_drop_every`th piece, plan must be stable), 1 = soft drop, 0 = nothing.
static func drop_action(profile: Dictionary, piece_number: int, stable: bool) -> int:
	var every: int = int(profile.get("hard_drop_every", 0))
	if every > 0 and piece_number % every == 0 and stable:
		return 2
	return 1 if bool(profile.get("soft_drop", false)) else 0
