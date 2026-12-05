extends GutTest
## Editor screen: every interactive control explains itself (tooltip) and the plain-language messages.

var ed: MapEditor


func before_each() -> void:
	ed = MapEditor.new()
	add_child_autofree(ed)
	await get_tree().process_frame


func _interactive(n: Node, out: Array[Control]) -> void:
	for c: Node in n.get_children():
		if c is BaseButton or c is LineEdit or c is ItemList or c is EditorCanvas:
			out.append(c)
		_interactive(c, out)


func test_every_control_has_a_tooltip() -> void:
	var all: Array[Control] = []
	_interactive(ed, all)
	assert_gt(all.size(), 12, "found the editor controls")
	for c: Control in all:
		if not _in_dialog_chrome(c):
			assert_ne(c.tooltip_text.strip_edges(), "", "tooltip on %s %s" % [c.get_class(), c.get_path()])


## Cancel/close buttons that Godot adds to dialogs are standard; everything we added needs a tip.
func _in_dialog_chrome(c: Control) -> bool:
	return c is Button and c.text in ["Cancel", "OK"] and c.get_window() != ed.get_window()


func test_picker_buttons_have_tooltips() -> void:
	var p: EditorMapPicker = ed._picker
	for b: Button in [p.get_ok_button(), p._dup, p._del]:
		assert_ne(b.tooltip_text, "", b.text)


func test_save_from_editor_makes_valid_map() -> void:
	var c: EditorController = ed.ctrl
	c.lib.save_dir_override = c.lib.user_dir
	c.set_tool(EditorController.Tool.SOLID)
	c.press(Vector2i(2, 1), false)
	c.release()
	c.doc.set_name("zz editor ui test")
	assert_false(c.has_errors())
	assert_eq(c.save(), OK)
	var id: String = str(c.doc.meta["id"])
	assert_true(Registry.maps.has(id))
	var cfg: Dictionary = c.playtest_cfg(c.playtest_modes()[0], c.playtest_difficulty())
	assert_true(Match.configure(cfg))
	Match.reset()
	DirAccess.remove_absolute(c.lib.user_dir.path_join(id + ".json"))
	Registry.reload()


func test_plain_messages() -> void:
	assert_string_contains(EditorUi.plain("mode 'race' needs a finish line"), "Finish line tool")
	assert_eq(EditorUi.plain("platform is empty"), "Paint some platform cells for the pieces to land on.")
	assert_eq(EditorUi.plain("something odd"), "Something odd.")
