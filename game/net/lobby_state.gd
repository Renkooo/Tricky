class_name LobbyState
extends RefCounted
## Pure lobby data: slots + host settings. No networking. Slot = {peer_id, name, ready, is_bot}.

const MAX_SLOTS := 6
const MAX_NAME_LEN := 16
const DEFAULT_NAME := "Player"
const MIN_ROUNDS := 1
const MAX_ROUNDS := 15
const HOST_PEER_ID := 1
const SETTING_KEYS: Array[String] = ["mode_id", "map_id", "difficulty_id", "rounds",
		"spells_enabled", "disabled_spells", "team_size", "mode_values"]

var slots: Array[Dictionary] = []
## Same fields as Match.configure's cfg (mode_id, map_id, difficulty_id, rounds).
var settings: Dictionary = {"mode_id": "", "map_id": "random", "difficulty_id": "medium",
		"rounds": 3, "spells_enabled": true, "disabled_spells": [], "team_size": 2,
		"mode_values": {}}


func _init() -> void:
	var ids: Array = Registry.modes.keys()
	ids.sort()  # directory order is not stable across platforms
	settings["mode_id"] = ids[0] if not ids.is_empty() else ""
	if not ids.is_empty():
		settings["spells_enabled"] = bool(Registry.modes[ids[0]].get("spells_default", false))


static func clean_name(raw: String) -> String:
	var n: String = raw.strip_edges().left(MAX_NAME_LEN)
	return n if not n.is_empty() else DEFAULT_NAME


func is_full() -> bool:
	return slots.size() >= MAX_SLOTS


func slot_of(peer_id: int) -> int:
	for i in slots.size():
		if slots[i].peer_id == peer_id:
			return i
	return -1


## False if full or the peer is already in.
func add_player(peer_id: int, p_name: String) -> bool:
	if slot_of(peer_id) >= 0:
		return false
	if is_full():
		var replace: int = -1
		for i in slots.size():
			if slots[i].is_bot:
				replace = i
				break
		if replace < 0:
			return false
		slots.remove_at(replace)
	slots.append({"peer_id": peer_id, "name": clean_name(p_name), "ready": false, "is_bot": false})
	return true


## Host bot slots use negative peer ids. Humans always keep their existing slots.
func set_bots(count: int, skill: String) -> void:
	for i in range(slots.size() - 1, -1, -1):
		if slots[i].is_bot:
			slots.remove_at(i)
	var level: String = skill if skill in ["easy", "medium", "hard"] else "medium"
	for i in mini(clampi(count, 0, MAX_SLOTS - 1), MAX_SLOTS - slots.size()):
		var pid: int = -i - 1
		slots.append({"peer_id": pid, "name": "%s Bot %d" % [level.capitalize(), i + 1],
				"ready": true, "is_bot": true, "bot_skill": level})


func remove_peer(peer_id: int) -> bool:
	var i: int = slot_of(peer_id)
	if i < 0:
		return false
	slots.remove_at(i)
	return true


func set_ready(peer_id: int, value: bool) -> void:
	var i: int = slot_of(peer_id)
	if i >= 0:
		slots[i].ready = value


## Back from a match: nobody is ready any more.
func reset_ready() -> void:
	for s in slots:
		s.ready = bool(s.is_bot)


func set_name(peer_id: int, p_name: String) -> void:
	var i: int = slot_of(peer_id)
	if i >= 0:
		slots[i].name = clean_name(p_name)


## Merges known keys only; rounds is clamped. Unknown keys are ignored.
func apply_settings(d: Dictionary) -> void:
	for k: String in SETTING_KEYS:
		if d.has(k):
			settings[k] = d[k]
	settings["rounds"] = clampi(int(settings.rounds), MIN_ROUNDS, MAX_ROUNDS)
	settings["spells_enabled"] = bool(settings.spells_enabled)
	settings["team_size"] = clampi(int(settings.team_size), 2, 3)
	if not settings.mode_values is Dictionary:
		settings["mode_values"] = {}
	var banned: Array[String] = []
	for id: Variant in settings.disabled_spells:
		if id is String and Registry.spells.has(id):
			banned.append(id)
	settings["disabled_spells"] = banned


## At least one player and every human ready (the host counts as a human).
func can_start() -> bool:
	if slots.is_empty():
		return false
	for s in slots:
		if not s.is_bot and not s.ready:
			return false
	return true


## Match.configure-style cfg: settings + `player_ids` (0..n-1 in slot order), `players`
## [{player_id, peer_id, name, is_bot}], `seed`, `online`. `local_player_id` is set per peer.
func build_cfg(match_seed: int) -> Dictionary:
	var players: Array[Dictionary] = []
	var ids: Array[int] = []
	for i in slots.size():
		ids.append(i)
		players.append({"player_id": i, "peer_id": slots[i].peer_id, "name": slots[i].name,
				"is_bot": slots[i].is_bot, "bot_skill": slots[i].get("bot_skill", "")})
	var cfg: Dictionary = settings.duplicate()
	cfg.merge({"player_ids": ids, "players": players, "seed": match_seed, "online": true,
			"local_player_id": 0})
	return cfg


func to_dict() -> Dictionary:
	return {"slots": slots.duplicate(true), "settings": settings.duplicate()}


func from_dict(d: Dictionary) -> void:
	slots.assign(d.get("slots", []))
	settings = d.get("settings", settings)
