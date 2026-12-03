class_name Results
extends Control
## Round results (overlay over the frozen match) or final standings (`final = true`).
## Reads Match; emits `chosen("next" | "again" | "lobby" | "menu")`. Built in code, keyboard navigable.

signal chosen(action: String)

var final: bool = false
var progress: CampaignProgress  ## campaign save (tests inject a temp one)
var campaign: Dictionary = {}  ## CampaignRunner.finish_round() result of a campaign round


func _ready() -> void:
	UiKit.fill(self)
	if CampaignRunner.is_campaign_round() and _build_campaign():
		return
	var frame := ScreenFrame.new(tr("RESULTS_MATCH_OVER") if final else tr("ROUND_OF") % [Match.round_index, Match.rounds],
			1100.0, false, true)
	add_child(frame)
	var box: VBoxContainer = frame.body
	if not Match.round_results.is_empty():
		box.add_child(UiKit.label(tr("RESULTS_ROUND_RANKING"), &"HeaderLabel"))
		box.add_child(UiKit.label("\n".join(round_lines())))
	box.add_child(UiKit.label(tr("RESULTS_STANDINGS"), &"HeaderLabel"))
	box.add_child(UiKit.label("\n".join(standing_lines())))
	var first: Button
	var online: bool = Net.is_online()
	if not final:
		if not online or Net.is_host():
			first = _button(frame.footer, tr("RESULTS_NEXT"), "next", true)
		else:
			box.add_child(UiKit.label(tr("RESULTS_WAITING")))
	elif online:
		first = _button(frame.footer, tr("RESULTS_BACK_LOBBY"), "lobby", true)
	else:
		first = _button(frame.footer, tr("RESULTS_AGAIN"), "again", true)
	if first == null:
		_button(frame.footer, tr("LEAVE"), "menu").grab_focus()
		return
	_button(frame.footer, tr("LEAVE") if online else tr("MAIN_MENU"), "menu")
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


func _button(parent: Control, text: String, action: String, primary: bool = false) -> Button:
	var b := UiKit.button(text, func() -> void: chosen.emit(action), primary)
	parent.add_child(b)
	return b


## Campaign round: records the stars once and shows the campaign card instead of the normal screen.
func _build_campaign() -> bool:
	if progress == null:
		progress = CampaignProgress.new()
		progress.load()
	campaign = CampaignRunner.finish_round(progress)
	if campaign.is_empty():
		return false
	var frame := ScreenFrame.new(tr("MENU_CAMPAIGN"), 900.0, true, true)
	add_child(frame)
	var card := CampaignResultCard.new(campaign)
	card.chosen.connect(chosen.emit)
	frame.body.add_child(card)
	return true
