class_name ResultsCard
extends PanelContainer
## Compact stat card on top of one tower column at round / match end (#16): place (cup for the winner),
## name and the two numbers that matter. Built from a `ResultsTable.rows()` entry.


func _init(row: Dictionary, with_cups: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	name_l.clip_text = true
	head.add_child(name_l)
	var stats: String = tr("RESULTS_CARD_STATS") % [row.pieces, row.height]
	if with_cups:
		stats += "  |  " + tr("RESULTS_CARD_CUPS") % row.cups_total
	box.add_child(_label(stats, row.local))


func _label(text: String, local: bool) -> Label:
	var l: Label = UiKit.label(text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if local:
		l.add_theme_color_override("font_color", ResultsTable.LOCAL_COLOR)
	return l
