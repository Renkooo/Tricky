extends GutTest

func _load_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary


func test_presets_round_trip() -> void:
	var dir := DirAccess.open("res://presets")
	var found := 0
	for f in dir.get_files():
		if not f.ends_with(".json"):
			continue
		found += 1
		var d: Dictionary = _load_json("res://presets/" + f)
		# JSON parses ints as floats, so compare after a JSON round trip.
		var back: Variant = JSON.parse_string(JSON.stringify(RuleSet.from_dict(d).to_dict()))
		assert_eq(back, d, f)
	assert_gt(found, 0)


func test_missing_keys_use_defaults() -> void:
	var rs := RuleSet.from_dict({})
	var def := RuleSet.new()
	assert_eq(rs.to_dict(), def.to_dict())
	assert_eq(rs.lives, 3)


func test_hard_values_applied() -> void:
	var rs := RuleSet.from_dict(_load_json("res://presets/difficulty_hard.json"))
	assert_eq(rs.lives, 1)
	assert_eq(rs.wind, 0.5)
	assert_false(rs.ghost)


func test_bad_type_keeps_default_and_errors() -> void:
	var rs := RuleSet.from_dict({"lives": "many"})
	assert_eq(rs.lives, 3)
	assert_push_error("lives")


func test_bad_modifiers_type() -> void:
	var rs := RuleSet.from_dict({"modifiers": 5})
	assert_eq(rs.wind, 0.0)
	assert_push_error("modifiers")
