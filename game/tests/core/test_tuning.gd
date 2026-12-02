extends GutTest
## Tuning.apply: overrides, type checks, "_" keys, and the bundled tuning.json.

var _saved: Dictionary = {}


func before_each() -> void:
	_saved = {"lock": Tuning.piece_lock_delay, "res": Tuning.piece_max_lock_resets,
			"clear": Tuning.spawn_clearance_cells}


func after_each() -> void:
	Tuning.piece_lock_delay = _saved["lock"]
	Tuning.piece_max_lock_resets = _saved["res"]
	Tuning.spawn_clearance_cells = _saved["clear"]


func test_apply_overrides_and_coerces_numbers() -> void:
	Tuning.apply({"piece": {"lock_delay": 0.3, "max_lock_resets": 5}, "spawn": {"clearance_cells": 7}})
	assert_eq(Tuning.piece_lock_delay, 0.3)
	assert_eq(Tuning.piece_max_lock_resets, 5)
	assert_eq(Tuning.spawn_clearance_cells, 7.0)


func test_bad_type_keeps_default() -> void:
	var before: float = Tuning.piece_lock_delay
	Tuning.apply({"piece": {"lock_delay": "fast"}})
	assert_eq(Tuning.piece_lock_delay, before)
	assert_push_error("Tuning: 'piece.lock_delay' has the wrong type")


func test_help_and_meta_keys_ignored() -> void:
	Tuning.apply({"format_version": 1, "id": "tuning", "_help": "x", "piece": {"_help": "y"}})
	assert_push_error_count(0)


func test_unknown_key_warns() -> void:
	Tuning.apply({"piece": {"nope": 1}})
	assert_push_warning("unknown key 'piece.nope'")


func test_bundled_file_has_only_known_keys() -> void:
	var d: Dictionary = Registry.load_json("res://config/tuning.json")
	assert_false(d.is_empty())
	for section: String in d:
		if section.begins_with("_") or not d[section] is Dictionary:
			continue
		for key: String in d[section]:
			if not key.begins_with("_"):
				assert_not_null((Tuning as GDScript).get("%s_%s" % [section, key]), "%s.%s" % [section, key])
	Tuning.apply(d)
	assert_push_error_count(0)
