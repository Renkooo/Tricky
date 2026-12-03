extends GutTest

const TMP_ID: String = "zz_test_ctrl_map"
var c: EditorController


func before_each() -> void:
	c = EditorController.new()
	c.lib.save_dir_override = c.lib.user_dir  # never write to res:// in tests


func after_each() -> void:
	var p: String = c.lib.user_dir.path_join(TMP_ID + ".json")
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(p)
	Registry.reload()


func test_tools_map_to_edits() -> void:
	c.set_tool(EditorController.Tool.CRUMBLE)
	c.press(Vector2i(1, 5), false)
	c.release()
	assert_eq(c.doc.cells[Vector2i(1, 5)], "crumble")
	c.set_tool(EditorController.Tool.ERASER)
	c.press(Vector2i(1, 5), false)
	c.release()
	assert_false(c.doc.cells.has(Vector2i(1, 5)))
	c.set_tool(EditorController.Tool.SPAWN)
	c.press(Vector2i(2, 20), false)
	assert_true(Vector2i(2, 20) in c.doc.spawns)
	c.set_tool(EditorController.Tool.LASER)
	c.press(Vector2i(0, 12), false)
	assert_eq(c.doc.laser, 12)
	c.press(Vector2i(0, 12), false)
	assert_null(c.doc.laser)


func test_drag_is_one_undo_step() -> void:
	c.set_tool(EditorController.Tool.SOLID)
	c.press(Vector2i(0, 3), false)
	c.drag(Vector2i(1, 3), false)
	c.drag(Vector2i(2, 3), false)
	c.release()
	assert_eq(c.doc.cells.size(), 4 + 3)
	c.undo()
	assert_eq(c.doc.cells.size(), 4)
	c.redo()
	assert_eq(c.doc.cells.size(), 7)


func test_right_drag_erases() -> void:
	c.press(Vector2i(3, 0), true)
	c.drag(Vector2i(4, 0), true)
	c.release()
	assert_eq(c.doc.cells.size(), 2)


func test_unsaved_guard_state() -> void:
	assert_false(c.needs_confirm())
	c.press(Vector2i(0, 3), false)
	c.release()
	assert_true(c.needs_confirm())
	c.new_from_preset(0)
	assert_false(c.needs_confirm())


func test_save_registry_playtest_cfg() -> void:
	c.new_from_preset(0)
	c.doc.set_id(TMP_ID)
	assert_false(c.has_errors())
	assert_eq(c.save(), OK)
	assert_true(Registry.maps.has(TMP_ID))
	var modes: Array[String] = c.playtest_modes()
	assert_gt(modes.size(), 0)
	var cfg: Dictionary = c.playtest_cfg(modes[0], "easy")
	assert_eq(cfg["map_id"], TMP_ID)
	assert_eq(cfg["mode_id"], modes[0])
	assert_true(Match.configure(cfg))
	Match.reset()


func test_playtest_cfg_is_solo() -> void:
	c.doc.set_meta_value("id", TMP_ID)
	var cfg: Dictionary = c.playtest_cfg("coop", "easy")
	assert_eq(cfg["player_ids"], [0])
