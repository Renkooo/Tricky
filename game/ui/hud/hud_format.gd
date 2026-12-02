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
const _HIDDEN: Array[String] = ["target", "finish", "hold_left"]  # consumed by their partner key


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
