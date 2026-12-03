class_name Results
extends Control
## Round results (overlay over the frozen match) or final standings (`final = true`).
## Reads Match; emits `chosen("next" | "again" | "lobby" | "menu")`. Built in code, keyboard navigable.

signal chosen(action: String)

var final: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 560.0
	center.add_child(box)
	_label(box, tr("RESULTS_MATCH_OVER") if final else tr("ROUND_OF") % [Match.round_index, Match.rounds], 48)
	if not Match.round_results.is_empty():
		_label(box, tr("RESULTS_ROUND_RANKING"), 24)
		_label(box, "\n".join(round_lines()), 20)
	_label(box, tr("RESULTS_STANDINGS"), 24)
	_label(box, "\n".join(standing_lines()), 20)
	var first: Button
	var online: bool = Net.is_online()
	if not final:
		if not online or Net.is_host():
			first = _button(box, tr("RESULTS_NEXT"), "next")
		else:
			_label(box, tr("RESULTS_WAITING"), 24)
	elif online:
		first = _button(box, tr("RESULTS_BACK_LOBBY"), "lobby")
	else:
		first = _button(box, tr("RESULTS_AGAIN"), "again")
	if first == null:
		_button(box, tr("LEAVE"), "menu").grab_focus()
		return
	_button(box, tr("LEAVE") if online else tr("MAIN_MENU"), "menu")
	first.grab_focus()


## "1. You  +3 pts  (Time 12.3 s, ...)" for the last finished round.
func round_lines() -> Array[String]:
	var r: Dictionary = Match.round_results[-1]
	var out: Array[String] = []
	var ranking: Array[int] = r["ranking"]
	for i in ranking.size():
		var id: int = ranking[i]
		out.append(tr("RESULTS_ROW_ROUND") % [i + 1, _name(id), int(r["points"].get(id, 0)),
				HudFormat.stats_text(r["stats"].get(id, {}))])
	return out


func standing_lines() -> Array[String]:
	var out: Array[String] = []
	for s in Match.get_standings():
		out.append(tr("RESULTS_ROW_TOTAL") % [s["rank"], _name(s["player_id"]), s["score"]])
	return out


func _name(id: int) -> String:
	return HudFormat.player_name(id, Match.local_player_id, Match.player_ids.size())


func _label(box: VBoxContainer, text: String, size: int) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	box.add_child(l)


func _button(box: VBoxContainer, text: String, action: String) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(func() -> void: chosen.emit(action))
	box.add_child(b)
	return b
