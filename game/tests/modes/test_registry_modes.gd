extends GutTest


func test_registry_finds_modes() -> void:
	for id: String in ["race", "survival", "puzzle"]:
		assert_true(Registry.modes.has(id), id)
	assert_eq(Registry.modes["race"]["defaults"]["hold_time_s"], 3.0)


func test_maps_for_mode() -> void:
	assert_true("puzzle_lake_bowl" in Registry.maps_for_mode("puzzle"))
	assert_true("race_meadow_narrow" in Registry.maps_for_mode("race"))
	assert_false("puzzle_lake_bowl" in Registry.maps_for_mode("race"))


func test_invalid_mode_is_rejected() -> void:
	assert_false(Registry.validate_mode({"id": "x"}, "test"))
	assert_push_error("Registry: test: field")
	var d: Dictionary = Registry.modes["race"].duplicate()
	d["script"] = "res://nope.gd"
	assert_false(Registry.validate_mode(d, "test"))
	assert_push_error("not found")
