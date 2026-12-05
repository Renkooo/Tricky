class_name EditorProblemsPanel
extends VBoxContainer
## Live validation list in plain language (problems red, hints yellow, all fine green).

var ctrl: EditorController
var _list := VBoxContainer.new()


func _init(c: EditorController) -> void:
	ctrl = c
	add_theme_constant_override("separation", 8)
	add_child(EditorUi.heading("Checks"))
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.tooltip_text = "Problems must be fixed before you can play-test. Hints are optional."
	add_child(_list)
	c.changed.connect(refresh)
	refresh()


func refresh() -> void:
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var msgs: Array[Dictionary] = ctrl.doc.validate()
	if msgs.is_empty():
		msgs = [{"level": "ok", "msg": ""}]
	for m: Dictionary in msgs:
		var lv: String = str(m["level"])
		var l := UiKit.label("Ready to play-test." if lv == "ok" else EditorUi.plain(str(m["msg"])))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.custom_minimum_size.x = 300
		l.add_theme_color_override("font_color", Color(0.75, 0.1, 0.1) if lv == "error"
				else Color(0.6, 0.4, 0.0) if lv == "warning" else Color(0.1, 0.5, 0.1))
		_list.add_child(l)
