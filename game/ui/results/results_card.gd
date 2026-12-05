class_name ResultsCard
extends PanelContainer
## Compact stat card on top of one tower column at round / match end (#16): place (cup for the winner),
## name and the two numbers that matter. Built from a `ResultsTable.rows()` entry.
## Labels ellipsize (min width 0) so the card never grows past the width Results gives it (#26).

const MARGIN := 8.0
const MIN_W := 20.0
const MAX_W := 320.0


## Card width for a column of `column_w` px, never wider than the column minus margin or `bound_w`.
static func fit_width(column_w: float, bound_w: float = 0.0) -> float:
	var w: float = clampf(column_w - MARGIN, MIN_W, MAX_W)
	return minf(w, bound_w) if bound_w > 0.0 else w


func _init(row: Dictionary, with_cups: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(head)
	if int(row.rank) == 1:
		head.add_child(TrophyIcon.new(1, 26.0))
	var name_l: Label = _label("%d. %s" % [row.rank, row.name], row.local)
	name_l.name = "NameLabel"
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # a clipping label has min width 0: needs room explicitly
	head.add_child(name_l)
	var stats: String = tr("RESULTS_CARD_STATS") % [row.pieces, row.height]
	if with_cups:
		stats += "  |  " + tr("RESULTS_CARD_CUPS") % row.cups_total
	var stats_l: Label = _label(stats, row.local)
	stats_l.name = "StatsLabel"
	box.add_child(stats_l)


func _label(text: String, local: bool) -> Label:
	var l: Label = UiKit.label(text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size.x = 0.0
	if local:
		l.add_theme_color_override("font_color", ResultsTable.LOCAL_COLOR)
	return l
