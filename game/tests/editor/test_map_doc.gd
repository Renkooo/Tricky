extends GutTest


func test_roundtrip_of_all_shipped_maps() -> void:
	for f: String in DirAccess.get_files_at("res://maps"):
		var orig: Dictionary = Registry.load_json("res://maps".path_join(f))
		var m := EditorMap.new()
		m.from_dict(orig)
		var parsed: Variant = JSON.parse_string(m.to_json())
		var exp: Dictionary = orig.duplicate(true)
		exp["platform"].sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a["y"] < b["y"] or (a["y"] == b["y"] and a["x"] < b["x"]))
		assert_eq(parsed, exp, f)
		assert_eq((parsed as Dictionary).keys().slice(0, 6), ["format_version", "id", "name", "author", "background", "grid"])


func test_paint_erase_dirty() -> void:
	var m := EditorMap.new_default()
	assert_false(m.dirty)
	assert_true(m.paint(Vector2i(0, 1), "crumble"))
	assert_false(m.paint(Vector2i(0, 1), "crumble"))
	assert_false(m.paint(Vector2i(99, 1), "solid"))
	assert_true(m.dirty)
	assert_true(m.erase(Vector2i(0, 1)))
	assert_false(m.erase(Vector2i(0, 1)))


func test_lines_and_spawns() -> void:
	var m := EditorMap.new_default()
	m.toggle_line("laser", 12)
	assert_eq(m.laser, 12)
	m.toggle_line("laser", 12)
	assert_null(m.laser)
	m.set_line("finish", 5)
	assert_eq(m.finish, 5)
	m.toggle_spawn(Vector2i(2, 30))
	assert_eq(m.spawns.size(), 2)
	m.toggle_spawn(Vector2i(2, 30))
	assert_eq(m.spawns.size(), 1)


func test_name_sets_id_until_edited() -> void:
	var m := EditorMap.new_default()
	m.set_name("Lúčny kopec – úzka")
	assert_eq(m.meta["id"], "lucny_kopec_uzka")
	m.set_id("custom")
	m.set_name("Other")
	assert_eq(m.meta["id"], "custom")


func test_meta_setters() -> void:
	var m := EditorMap.new_default()
	m.toggle_in_list("modes", "puzzle", true)
	m.toggle_in_list("modes", "race", false)
	assert_eq(m.meta["modes"], ["puzzle"])
	m.set_mode_value("survival", "pieces", 20)
	m.set_modifier("wind", 2.0)
	var d: Dictionary = m.to_dict()
	assert_eq(d["mode_values"]["survival"]["pieces"], 20)
	assert_eq(d["modifiers"]["wind"], 1.0)


func test_grid_resize_clips() -> void:
	var m := EditorMap.new_default()
	m.paint(Vector2i(9, 3), "solid")
	m.paint(Vector2i(2, 30), "solid")
	m.set_line("finish", 35)
	m.set_grid(8, 25)
	assert_eq(m.w, 8)
	assert_false(m.cells.has(Vector2i(9, 3)))
	assert_false(m.cells.has(Vector2i(2, 30)))
	assert_null(m.finish)
	assert_eq(m.spawns.size(), 0)
	m.set_grid(3, 99)
	assert_eq([m.w, m.h], [6, 60])


func test_mirror() -> void:
	var m := EditorMap.new_default()
	m.clear()
	m.paint(Vector2i(1, 0), "solid")
	m.paint(Vector2i(8, 5), "solid")  # old right-half cell is replaced
	m.mirror()
	assert_true(m.cells.has(Vector2i(8, 0)))
	assert_false(m.cells.has(Vector2i(8, 5)))


func test_shift_and_clear() -> void:
	var m := EditorMap.new_default()
	m.shift(1)
	assert_true(m.cells.has(Vector2i(3, 1)))
	assert_eq(m.finish, 29)
	m.shift(-1)
	m.shift(-1)
	assert_eq(m.cells.size(), 0)
	m.clear()
	assert_null(m.finish)


func test_new_default_and_presets_validate() -> void:
	assert_eq(MapValidator.validate(EditorMap.new_default().to_dict()).size(), 0)
	var names: Array[String] = EditorPresets.names()
	assert_eq(names.size(), 7)
	for i: int in names.size():
		var m: EditorMap = EditorPresets.make(i)
		assert_eq(m.meta["id"], "new_map")
		assert_eq(MapValidator.errors(m.validate()).size(), 0, names[i])
