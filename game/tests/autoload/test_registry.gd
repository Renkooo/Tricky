extends GutTest


func test_loads_bundled_maps_and_presets() -> void:
	var maps: Dictionary[String, Dictionary] = Registry.load_json_dir_set(["res://maps"])
	var presets: Dictionary[String, Dictionary] = Registry.load_json_dir_set(["res://presets"])
	assert_gte(maps.size(), 12)  # René adds maps with the editor
	assert_true(maps.has("race_meadow_narrow"))
	assert_eq(presets.keys().size(), 3)
	assert_eq(presets["medium"]["fall_speed"], 3.0)


func test_later_dir_overrides_by_id() -> void:
	var dir: String = "user://test_override"
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("x.json"), FileAccess.WRITE)
	f.store_string('{"format_version": 1, "id": "medium", "fall_speed": 9.0}')
	f.close()
	var presets: Dictionary[String, Dictionary] = Registry.load_json_dir_set(["res://presets", dir])
	assert_eq(presets["medium"]["fall_speed"], 9.0)
	DirAccess.remove_absolute(dir.path_join("x.json"))


func test_invalid_file_is_skipped() -> void:
	assert_eq(Registry.load_json("res://project.godot"), {})
	assert_push_error("Registry: res://project.godot line")


func test_default_input_actions_registered() -> void:
	assert_true(InputMap.has_action("hard_drop"))
	assert_true(InputMap.has_action("hard_drop"))
