class_name HudFormat
extends RefCounted
## Pure text helpers for the HUD and results: turn a mode's `get_hud_state` / `get_round_result`
## dictionaries into display rows. Known keys get English labels, unknown keys are printed as
## "key: value", so a new mode needs no HUD code. Plain English until translation keys (M8).

const _STAT_LABELS: Dictionary[String, String] = {"time": "STAT_TIME", "height": "STAT_HEIGHT", "placed": "STAT_PLACED",
		"used": "STAT_USED", "lives": "STAT_LIVES", "score": "STAT_SCORE", "pieces_left": "STAT_PIECES_LEFT",
		"laser_row": "STAT_LASER_ROW"}
const _FLAG_LABELS: Dictionary[String, String] = {"won": "FLAG_WON", "eliminated": "FLAG_ELIMINATED",
		"reached": "FLAG_REACHED", "laser_hit": "FLAG_LASER_HIT", "done": "FLAG_DONE", "holding": "FLAG_HOLDING"}
const _HIDDEN: Array[String] = ["target", "finish", "hold_left", "points", "selected_item", "item_cost",
		"last_received", "notice", "next_crumble_s", "next_lowest_s", "is_lowest", "chaos_next",
		"chaos_countdown", "chaos_active"]  # consumed by partner keys or shown by ModeHud


## Display rows for one player's HUD state.
static func rows(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for k: String in state:
		var v: Variant = state[k]
		if k in _HIDDEN:
			continue
		if k == "holding":
			if v:
				out.append(TranslationServer.translate("HUD_HOLD") % float(state.get("hold_left", 0.0)))
		elif k == "placed" and state.has("target"):
			out.append(TranslationServer.translate("HUD_PLACED") % [int(v), int(state["target"])])
		elif k == "height" and state.has("finish"):
			out.append(TranslationServer.translate("HUD_HEIGHT") % [float(v), float(state["finish"])])
		elif k == "team":
			out.append(TranslationServer.translate("HUD_TEAM") % (int(v) + 1))
		elif k == "teammates":
			if not (v as Array).is_empty():
				out.append(TranslationServer.translate("HUD_WITH") % ", ".join((v as Array).map(func(m: Variant) -> String: return TranslationServer.translate("PLAYER_N") % (int(m) + 1))))
		elif k == "laser_row" or k == "laser":
			out.append(TranslationServer.translate("HUD_LASER") % float(v))
		elif v is bool:
			if v:
				out.append(TranslationServer.translate(_FLAG_LABELS.get(k, k)).capitalize())
		else:
			out.append("%s: %s" % [TranslationServer.translate(_STAT_LABELS.get(k, k)), _value(k, v)])
	return out


## Keys shown once in the HUD's top bar; everything else (except lives = hearts) goes on tower cards.
const GLOBAL_KEYS: Array[String] = ["time", "laser_row", "laser", "holding", "hold_left"]


## Rows for the top bar (timer, laser, hold) of a player's state.
static func global_rows(state: Dictionary) -> Array[String]:
	return rows(_pick(state, true))


## Rows for a tower card: the state without top-bar keys and without lives (hearts show those).
static func tower_rows(state: Dictionary) -> Array[String]:
	return rows(_pick(state, false))


static func _pick(state: Dictionary, global: bool) -> Dictionary:
	var out: Dictionary = {}
	for k: String in state:
		if (k in GLOBAL_KEYS) == global and k != "lives":
			out[k] = state[k]
		elif not global and k == "target":
			out[k] = state[k]  # partner key of "placed"
		elif not global and k == "finish":
			out[k] = state[k]  # partner key of "height"
	return out


## Real name of a player from the match roster (bots too).
static func player_name(id: int) -> String:
	for p in Match.players:
		if int(p.player_id) == id and str(p.get("name", "")) != "":
			return str(p.name)
	return TranslationServer.translate("PLAYER_N") % (id + 1)


static func _value(k: String, v: Variant) -> String:
	if k == "time":
		return TranslationServer.translate("HUD_SECONDS") % float(v)
	if k == "height":
		return "%.1f" % float(v)
	return str(v)


## Translated mode name (mode.json name_key is "MODE_<ID>").
static func mode_name(id: String) -> String:
	var key := "MODE_" + id.to_upper()  # the mode.json name_key
	var t: String = TranslationServer.translate(key)
	return t if t != key else id.replace("_", " ").capitalize()


## Translated difficulty name ("easy" -> "Easy"); unknown ids are prettified.
static func difficulty_name(id: String) -> String:
	var key := "DIFF_" + id.to_upper()
	var t: String = TranslationServer.translate(key)
	return t if t != key else id.replace("_", " ").capitalize()


## One-line match info: "[Level N: Name  ·  ]Mode  ·  Difficulty[  ·  Round X / Y]" (round only when rounds > 1).
static func info_line(mode_id: String, difficulty_id: String, round_index: int, rounds: int, level: Dictionary = {}) -> String:
	var parts: PackedStringArray = []
	if not level.is_empty():
		parts.append(TranslationServer.translate("HUD_LEVEL") % [int(level.get("order", 0)), str(level.get("name", ""))])
	parts.append(mode_name(mode_id))
	if difficulty_id != "":
		parts.append(difficulty_name(difficulty_id))
	if rounds > 1:
		parts.append(TranslationServer.translate("HUD_ROUND") % [round_index, rounds])
	return "  ·  ".join(parts)


## Short readable key name for a keycode ("J", "Space", "Left"); "" for none.
static func key_label(keycode: int) -> String:
	if keycode <= 0:
		return ""
	return OS.get_keycode_string(keycode as Key)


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


## Display name of a spell / sabotage item id (strings.csv SPELLN_<id>, else prettified id; "" -> dash).
static func spell_name(id: String) -> String:
	if id.is_empty():
		return "—"
	var key := "SPELLN_" + id
	var t: String = TranslationServer.translate(key)
	return t if t != key else id.replace("_", " ").capitalize()


## Current key (first binding) of an input action, e.g. "J".
static func key_name(action: String) -> String:
	if PadBinding.gamepad_last and not Settings.pad_of(action).is_empty():
		return PadBinding.label(str(Settings.pad_of(action)[0]))
	var keys: Array = Settings.keys_of(action)
	return OS.get_keycode_string(keys[0] as Key) if not keys.is_empty() else "-"


## Display name of a player: lobby name, else "Player N".
static func name_of(id: int) -> String:
	for p in Match.players:
		if int(p.get("player_id", -1)) == id and str(p.get("name", "")) != "":
			return str(p["name"])
	return TranslationServer.translate("PLAYER_N") % (id + 1)


## The mode's goal / progress for the top bar: race + co-op height goal, survival pieces left, puzzle score.
static func goal_rows(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if state.has("finish"):
		out.append(TranslationServer.translate("HUD_GOAL") % float(state["finish"]))
	if state.has("pieces_left"):
		out.append(TranslationServer.translate("HUD_PIECES_LEFT") % int(state["pieces_left"]))
	if state.has("score"):
		out.append(TranslationServer.translate("HUD_SCORE") % int(state["score"]))
	return out


## "<name> sent you a Wheel!" or "" when nothing was received.
static func received_text(state: Dictionary, name_of: Callable) -> String:
	var r: Variant = state.get("last_received")
	return "" if not r is Dictionary else TranslationServer.translate("HUD_SAB_RECEIVED") % [name_of.call(int(r["from"])), r["item"]]


## Battle royale rows: crumble / lowest-tower timers (lives are a normal row).
static func royale_rows(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if state.has("next_crumble_s"):
		out.append(TranslationServer.translate("HUD_CRUMBLE") % float(state["next_crumble_s"]))
	if float(state.get("next_lowest_s", -1.0)) >= 0.0:
		out.append(TranslationServer.translate("HUD_LOWEST") % float(state["next_lowest_s"]))
	return out


## Big chaos announcement during the warning, "" otherwise.
static func chaos_banner(state: Dictionary, list: Dictionary = {}) -> String:
	var id: String = str(state.get("chaos_next", ""))
	if id == "":
		return ""
	return TranslationServer.translate("HUD_CHAOS_IN") % [event_name(id, list).to_upper(), ceili(float(state.get("chaos_countdown", 0.0)))]


## Active chaos event chips, e.g. "[Wind] [Tilt]".
static func chaos_chips(state: Dictionary, list: Dictionary = {}) -> String:
	var parts: PackedStringArray = []
	for id: String in state.get("chaos_active", []):
		parts.append("[%s]" % event_name(id, list))
	return " ".join(parts)
