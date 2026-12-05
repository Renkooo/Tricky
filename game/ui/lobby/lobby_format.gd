class_name LobbyFormat
extends RefCounted
## Pure helpers of the online screens: IP hints, lobby slot rows, host-panel settings dict.


## IPv4 addresses worth showing to friends: no loopback / link-local; 100.x (Tailscale) first.
static func sorted_ips(addresses: PackedStringArray) -> Array[String]:
	var tail: Array[String] = []
	var rest: Array[String] = []
	for a in addresses:
		if not _is_ipv4(a) or a.begins_with("127.") or a.begins_with("169.254."):
			continue
		if a.begins_with("100."):
			tail.append(a)
		else:
			rest.append(a)
	return tail + rest


static func _is_ipv4(a: String) -> bool:
	var parts: PackedStringArray = a.split(".")
	if parts.size() != 4:
		return false
	for p in parts:
		if not p.is_valid_int() or int(p) < 0 or int(p) > 255:
			return false
	return true


## One lobby row. `slot` = LobbyState slot dict, or {} for an empty slot.
static func slot_row(index: int, slot: Dictionary, my_peer: int) -> String:
	if slot.is_empty():
		return "%d. (empty)" % (index + 1)
	var s: String = "%d. %s" % [index + 1, slot.name]
	if slot.peer_id == LobbyState.HOST_PEER_ID:
		s += " (host)"
	if slot.peer_id == my_peer:
		s += " (you)"
	if slot.get("is_bot", false):
		s += " (bot: %s)" % slot.get("bot_skill", "medium")
	return s + ("   [READY]" if slot.ready else "   [not ready]")


## Name column of a lobby row: "1. Ann (host) (you)".
static func slot_name(index: int, slot: Dictionary, my_peer: int) -> String:
	if slot.is_empty():
		return "%d. (empty)" % (index + 1)
	var s: String = "%d. %s" % [index + 1, slot.name]
	if slot.peer_id == LobbyState.HOST_PEER_ID:
		s += " (host)"
	if slot.peer_id == my_peer:
		s += " (you)"
	return s


## Status column of a lobby row: Bot / Ready / Waiting ("" for an empty slot).
static func slot_status(slot: Dictionary) -> String:
	if slot.is_empty():
		return ""
	if slot.get("is_bot", false):
		return TranslationServer.translate("LOBBY_STATUS_BOT")
	return TranslationServer.translate("LOBBY_STATUS_READY" if slot.ready else "LOBBY_STATUS_WAITING")


## The dictionary for Net.lobby.set_settings().
static func settings(mode_id: String, map_id: String, difficulty_id: String, rounds: int,
		spells_enabled: bool = true, disabled_spells: Array[String] = [], extra: Dictionary = {"mode_values": {}}) -> Dictionary:
	var d: Dictionary = {"mode_id": mode_id, "map_id": map_id, "difficulty_id": difficulty_id,
			"rounds": clampi(rounds, LobbyState.MIN_ROUNDS, LobbyState.MAX_ROUNDS),
			"spells_enabled": spells_enabled, "disabled_spells": disabled_spells, "rule_overrides": {}}
	d.merge(extra)
	return d
