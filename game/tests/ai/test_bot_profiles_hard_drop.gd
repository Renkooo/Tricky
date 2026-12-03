extends GutTest
## René: only the Hard bot may use hard drop (W).


func test_only_hard_bot_hard_drops() -> void:
	var p: Dictionary = Registry.load_json("res://ai/bot_profiles.json")
	assert_false(bool(p["easy"]["hard_drop"]))
	assert_false(bool(p["medium"]["hard_drop"]))
	assert_true(bool(p["hard"]["hard_drop"]))
