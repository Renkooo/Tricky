class_name Results
extends Control
## Round results / final standings (`final = true`) as an overlay on the frozen match (#16): a small
## ResultsCard on top of every tower column and a slim action bar at the bottom. Campaign rounds show
## the campaign card instead. Reads Match; emits `chosen("next" | "again" | "lobby" | "menu" | campaign actions)`.

signal chosen(action: String)

const BAR_H := 76.0
const CARD_WIDE_W := 260.0  ## columns at least this wide also show the cups

var final: bool = false
var progress: CampaignProgress  ## campaign save (tests inject a temp one)
var campaign: Dictionary = {}  ## CampaignRunner.finish_round() result of a campaign round
var column_rect: Callable = Callable()  ## player id -> screen Rect2 of that tower column (ColumnViews.rect_of)
var cards: Dictionary[int, ResultsCard] = {}  ## player id -> stat card
var buttons: Dictionary[String, Button] = {}  ## action -> bar button


func _ready() -> void:
	UiKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if CampaignRunner.is_campaign_round() and _build_campaign():
		return
	_build_cards()
	_build_bar()


func _build_cards() -> void:
	var cups: bool = Match.player_ids.size() > 1
	var fallback := HBoxContainer.new()  # no column known (no match scene): cards in a row at the top
	fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fallback.alignment = BoxContainer.ALIGNMENT_CENTER
	fallback.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	fallback.offset_top = 16.0
	add_child(fallback)
	for r in ResultsTable.rows(final):
		var rect: Rect2 = column_rect.call(r.player_id) if column_rect.is_valid() else Rect2()
		var card := ResultsCard.new(r, cups and (rect.size.x >= CARD_WIDE_W or rect.size.x <= 0.0))
		cards[r.player_id] = card
		if rect.size.x <= 0.0:
			fallback.add_child(card)
			continue
		var w: float = ResultsCard.fit_width(rect.size.x, size.x)
		card.custom_minimum_size.x = w
		var x: float = rect.position.x + (rect.size.x - w) * 0.5
		card.position = Vector2(clampf(x, 0.0, maxf(size.x - w, 0.0)), rect.position.y + 6.0)
		card.size = Vector2(w, 0.0)
		add_child(card)


func _build_bar() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -BAR_H
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN  # taller content grows upward, never off the bottom edge
	bar.name = "ActionBar"
	add_child(bar)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	bar.add_child(row)
	var first: Button
	var online: bool = Net.is_online()
	if not final:
		if not online or Net.is_host():
			first = _button(row, tr("RESULTS_NEXT"), "next", true)
		else:
			row.add_child(UiKit.label(tr("RESULTS_WAITING")))
	elif online:
		first = _button(row, tr("RESULTS_BACK_LOBBY"), "lobby", true)
	else:
		first = _button(row, tr("RESULTS_AGAIN"), "again", true)
	var leave: Button = _button(row, tr("LEAVE") if online else tr("MAIN_MENU"), "menu")
	(first if first != null else leave).grab_focus()


func _button(parent: Control, text: String, action: String, primary: bool = false) -> Button:
	var b := UiKit.button(text, func() -> void: chosen.emit(action), primary)
	b.custom_minimum_size.x = 240.0
	parent.add_child(b)
	buttons[action] = b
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
