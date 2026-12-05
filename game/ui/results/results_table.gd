class_name ResultsTable
extends GridContainer
## Results rows (René): place, name, pieces this round, pieces this match, cups this round, cups total.
## Nothing else (no times or heights). Alone there is nobody to win cups from, so no cup columns.

const LOCAL_COLOR := Color(0.15, 0.42, 0.18)


## Rows best first: the round's ranking, or the overall standings when `final`.
static func rows(final: bool) -> Array[Dictionary]:
	var last: Dictionary = Match.round_results[-1] if not Match.round_results.is_empty() else {}
	var order: Array[Dictionary] = []
	if final or last.is_empty():
		order = Match.get_standings()
	else:
		for i in (last["ranking"] as Array).size():
			order.append({"player_id": last["ranking"][i], "rank": i + 1})
	var out: Array[Dictionary] = []
	for o in order:
		var id: int = o["player_id"]
		var total: int = 0
		for r in Match.round_results:
			total += _pieces(r, id)
		out.append({"player_id": id, "rank": int(o["rank"]), "name": HudFormat.player_name(id), "local": id == Match.local_player_id,
				"pieces": _pieces(last, id), "height": float(((last.get("stats", {}) as Dictionary).get(id, {}) as Dictionary).get("height", 0.0)), "pieces_total": total,
				"cups": int((last.get("points", {}) as Dictionary).get(id, 0)), "cups_total": int(Match.scores.get(id, 0))})
	return out


static func _pieces(result: Dictionary, id: int) -> int:
	var stats: Dictionary = result.get("stats", {})
	return int((stats.get(id, {}) as Dictionary).get("placed", 0))


func _init(final: bool) -> void:
	var cups: bool = Match.player_ids.size() > 1
	columns = 6 if cups else 4
	add_theme_constant_override("h_separation", 44)
	add_theme_constant_override("v_separation", 14 if Match.player_ids.size() <= 6 else 4)
	for key: String in ["", "RESULTS_COL_NAME", "RESULTS_COL_PIECES", "RESULTS_COL_PIECES_TOTAL"] \
			+ (["RESULTS_COL_CUPS", "RESULTS_COL_CUPS_TOTAL"] if cups else []):
		_cell(TranslationServer.translate(key) if key != "" else "", false)
	for r in rows(final):
		_cell("%d." % r.rank, r.local)
		_cell(r.name, r.local).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cell(str(r.pieces), r.local)
		_cell(str(r.pieces_total), r.local)
		if cups:
			add_child(TrophyIcon.new(r.cups))
			var box := HBoxContainer.new()
			box.add_child(TrophyIcon.new(1))
			box.add_child(_label(str(r.cups_total), r.local))
			add_child(box)


func _cell(text: String, local: bool) -> Label:
	var l := _label(text, local)
	add_child(l)
	return l


func _label(text: String, local: bool) -> Label:
	var l: Label = UiKit.label(text)
	if local:
		l.add_theme_color_override("font_color", LOCAL_COLOR)
	return l
