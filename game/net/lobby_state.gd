class_name LobbyState
extends RefCounted
## Pure lobby data: slots + host settings. No networking.
## Slot = {peer_id, name, ready, is_bot, character, skin, color (hex "rrggbb")}.

const MAX_SLOTS := 10
const MAX_NAME_LEN := 16
const DEFAULT_NAME := "Player"
const MIN_ROUNDS := 1
const MAX_ROUNDS := 15
const HOST_PEER_ID := 1
const SETTING_KEYS: Array[String] = ["mode_id", "map_id", "difficulty_id", "rounds",
		"spells_enabled", "disabled_spells", "team_size", "mode_values", "rule_overrides"]

var slots: Array[Dictionary] = []
## Same fields as Match.configure's cfg (mode_id, map_id, difficulty_id, rounds).
var settings: Dictionary = {"mode_id": "", "map_id": "random", "difficulty_id": "medium",
		"rounds": 3, "spells_enabled": true, "disabled_spells": [], "team_size": 2,
		"mode_values": {}, "rule_overrides": {}}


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
func add_player(peer_id: int, p_name: String, cosmetics: Dictionary = {}) -> bool:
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
	var slot: Dictionary = {"peer_id": peer_id, "name": clean_name(p_name), "ready": false, "is_bot": false}
	slot.merge(clean_cosmetics(cosmetics, default_cosmetics()))
	slots.append(slot)
	return true


## Defaults distinct from the other slots where possible: first unused character / skin / colour.
func default_cosmetics() -> Dictionary:
	var chars: Array[String] = Cosmetics.ids("c")
	var skins: Array[String] = Cosmetics.ids("s")
	var pal: Array[Color] = Cosmetics.colors()
	var used_c: Array = slots.map(func(s: Dictionary) -> Variant: return s.get("character"))
	var used_s: Array = slots.map(func(s: Dictionary) -> Variant: return s.get("skin"))
	var used_col: Array = slots.map(func(s: Dictionary) -> Variant: return s.get("color"))
	var out: Dictionary = {"character": chars[slots.size() % chars.size()],
			"skin": skins[slots.size() % skins.size()], "color": pal[slots.size() % pal.size()].to_html(false)}
	for c in chars:
		if c not in used_c:
			out["character"] = c
			break
	for k in skins:
		if k not in used_s:
			out["skin"] = k
			break
	for col in pal:
		if col.to_html(false) not in used_col:
			out["color"] = col.to_html(false)
			break
	return out


## Validates ids against Cosmetics and the colour as hex; bad / missing values take `fallback`.
static func clean_cosmetics(d: Dictionary, fallback: Dictionary) -> Dictionary:
	var col: String = str(d.get("color", "")).trim_prefix("#").to_lower()
	return {
		"character": str(d["character"]) if str(d.get("character", "")) in Cosmetics.ids("c") else fallback["character"],
		"skin": str(d["skin"]) if str(d.get("skin", "")) in Cosmetics.ids("s") else fallback["skin"],
		"color": col if col.length() == 6 and col.is_valid_hex_number() else fallback["color"],
	}


func set_cosmetics(peer_id: int, d: Dictionary) -> void:
	var i: int = slot_of(peer_id)
	if i >= 0:
		slots[i].merge(clean_cosmetics(d, slots[i]), true)


## Host bot slots use negative peer ids. Humans always keep their existing slots.
func set_bots(count: int, skill: String) -> void:
	for i in range(slots.size() - 1, -1, -1):
		if slots[i].is_bot:
			slots.remove_at(i)
	var level: String = skill if skill in ["easy", "medium", "hard"] else "medium"
	for i in mini(clampi(count, 0, MAX_SLOTS - 1), MAX_SLOTS - slots.size()):
		var pid: int = -i - 1
		slots.append({"peer_id": pid, "name": "%s Bot %d" % [level.capitalize(), i + 1],
				"ready": true, "is_bot": true, "bot_skill": level}.merged(default_cosmetics()))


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


## A leaver mid-match becomes a medium bot that keeps the look.
func replace_with_bot(index: int) -> void:
	var old: Dictionary = slots[index]
	slots[index] = {"peer_id": -index - 1, "name": "Medium Bot", "ready": true, "is_bot": true,
			"bot_skill": "medium", "character": old.get("character", "c1"),
			"skin": old.get("skin", "s1"), "color": old.get("color", "e8665d")}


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
	settings["rule_overrides"] = RuleFields.clean(settings.rule_overrides)  # Custom difficulty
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
				"is_bot": slots[i].is_bot, "bot_skill": slots[i].get("bot_skill", ""),
				"character": slots[i].get("character", "c1"), "skin": slots[i].get("skin", "s1"),
				"color": slots[i].get("color", "e8665d")})
	var cfg: Dictionary = settings.duplicate()
	cfg.merge({"player_ids": ids, "players": players, "seed": match_seed, "online": true,
			"local_player_id": 0})
	return cfg


func to_dict() -> Dictionary:
	return {"slots": slots.duplicate(true), "settings": settings.duplicate()}


func from_dict(d: Dictionary) -> void:
	slots.assign(d.get("slots", []))
	settings = d.get("settings", settings)
