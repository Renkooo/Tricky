class_name HudFormat
extends RefCounted
## Pure text helpers for the HUD and results: turn a mode's `get_hud_state` / `get_round_result`
## dictionaries into display rows. Known keys get English labels, unknown keys are printed as
## "key: value", so a new mode needs no HUD code. Plain English until translation keys (M8).

const _STAT_LABELS: Dictionary[String, String] = {"time": "Time", "height": "Height", "placed": "Placed",
		"used": "Pieces used", "lives": "Lives", "score": "Score", "pieces_left": "Pieces left",
		"laser_row": "Laser"}
const _FLAG_LABELS: Dictionary[String, String] = {"won": "won", "eliminated": "eliminated",
		"reached": "finish", "laser_hit": "laser", "done": "done", "holding": "holding"}
const _HIDDEN: Array[String] = ["target", "finish", "hold_left", "points", "selected_item", "item_cost",
		"last_received", "notice", "next_crumble_s", "next_lowest_s", "is_lowest", "chaos_next",
		"chaos_countdown", "chaos_active"]  # consumed by partner keys or shown by ModeHud
const _MODE_NAMES: Dictionary[String, String] = {"race": "Race", "survival": "Survival", "puzzle": "Puzzle",
		"sabotage": "Sabotage", "battle_royale": "Battle Royale", "chaos": "Chaos", "coop": "Co-op"}


## Display rows for one player's HUD state.
static func rows(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for k: String in state:
		var v: Variant = state[k]
		if k in _HIDDEN:
			continue
		if k == "holding":
			if v:
				out.append("Hold the height! %.1f s" % float(state.get("hold_left", 0.0)))
		elif k == "placed" and state.has("target"):
			out.append("Placed %d / %d" % [int(v), int(state["target"])])
		elif k == "height" and state.has("finish"):
			out.append("Height %.1f / %.1f" % [float(v), float(state["finish"])])
		elif k == "team":
			out.append("Team %d" % (int(v) + 1))
		elif k == "teammates":
			if not (v as Array).is_empty():
				out.append("With: " + ", ".join((v as Array).map(func(m: Variant) -> String: return "Player %d" % (int(m) + 1))))
		elif k == "laser_row" or k == "laser":
			out.append("Laser %.1f" % float(v))
		elif v is bool:
			if v:
				out.append(_FLAG_LABELS.get(k, k).capitalize())
		else:
			out.append("%s: %s" % [_STAT_LABELS.get(k, k), _value(k, v)])
	return out


## One-line summary of a round-result stat dictionary of one player.
static func stats_text(stats: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k: String in stats:
		var v: Variant = stats[k]
		if v is bool:
			if v:
				parts.append(_FLAG_LABELS.get(k, k))
		elif k == "time" and float(v) < 0.0:
			continue
		else:
			parts.append("%s %s" % [_STAT_LABELS.get(k, k), _value(k, v)])
	return ", ".join(parts)


## "You" for the local player in a solo match, "Player N" otherwise.
static func player_name(id: int, local_id: int, player_count: int) -> String:
	return "You" if player_count == 1 and id == local_id else "Player %d" % (id + 1)


static func _value(k: String, v: Variant) -> String:
	if k == "time":
		return "%.1f s" % float(v)
	if k == "height":
		return "%.1f" % float(v)
	return str(v)


## English mode name (mode.json name_key values are not translated before M8).
static func mode_name(id: String) -> String:
	return _MODE_NAMES.get(id, id.replace("_", " ").capitalize())


## Display name of a chaos event: `name` from chaos_list.json, else the prettified id.
static func event_name(id: String, list: Dictionary = {}) -> String:
	for e: Variant in list.get("events", []):
		if e is Dictionary and e.get("id") == id and e.has("name"):
			return str(e["name"])
	return id.replace("_", " ").capitalize()


## Spell ids shown in lobby / debug lists: everything except sabotage items (`sab_*`).
static func listed_spells(ids: Array) -> Array[String]:
	var out: Array[String] = []
	for id: String in ids:
		if not id.begins_with("sab_"):
			out.append(id)
	out.sort()
	return out


## "Points: 3 · [Wheel] 2 pt (J cycle, K send)" or "" when the state has no sabotage keys.
static func sabotage_text(state: Dictionary) -> String:
	if not state.has("points"):
		return ""
	return "Points: %d · [%s] %d pt (J cycle, K send)" % [int(state["points"]),
			state.get("selected_item", "-"), int(state.get("item_cost", 0))]


## "<name> sent you a Wheel!" or "" when nothing was received.
static func received_text(state: Dictionary, name_of: Callable) -> String:
	var r: Variant = state.get("last_received")
	return "" if not r is Dictionary else "%s sent you a %s!" % [name_of.call(int(r["from"])), r["item"]]


## Battle royale rows: crumble / lowest-tower timers (lives are a normal row).
static func royale_rows(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if state.has("next_crumble_s"):
		out.append("Crumble in %.0f s" % float(state["next_crumble_s"]))
	if float(state.get("next_lowest_s", -1.0)) >= 0.0:
		out.append("Lowest tower loses a life in %.0f s" % float(state["next_lowest_s"]))
	return out


## Big chaos announcement during the warning, "" otherwise.
static func chaos_banner(state: Dictionary, list: Dictionary = {}) -> String:
	var id: String = str(state.get("chaos_next", ""))
	if id == "":
		return ""
	return "⚠ %s in %d…" % [event_name(id, list).to_upper(), ceili(float(state.get("chaos_countdown", 0.0)))]


## Active chaos event chips, e.g. "[Wind] [Tilt]".
static func chaos_chips(state: Dictionary, list: Dictionary = {}) -> String:
	var parts: PackedStringArray = []
	for id: String in state.get("chaos_active", []):
		parts.append("[%s]" % event_name(id, list))
	return " ".join(parts)
