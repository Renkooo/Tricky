extends GutTest
## A map made with the simplified editor for every mode: validate -> save (temp dir) -> registry filter
## -> load -> equal -> play-test cfg -> Match.configure.

const TMP: String = "user://qa_roundtrip_maps"
var lib: MapLibrary


func before_each() -> void:
	lib = MapLibrary.new()
	lib.save_dir_override = ProjectSettings.globalize_path(TMP)


func after_each() -> void:
	for f: String in DirAccess.get_files_at(lib.save_dir_override):
		DirAccess.remove_absolute(lib.save_dir_override.path_join(f))
	DirAccess.remove_absolute(lib.save_dir_override)
	Registry.reload()


func _registry_has(id: String) -> bool:
	return Registry.load_json_dir_set([lib.save_dir_override], Registry._map_ok).has(id)


## What a map maker does in the editor: tick one mode, add the lines it needs.
func _make_for(mode: String) -> EditorMap:
	var m := EditorMap.new_default()
	m.toggle_in_list("modes", "race", false)
	m.toggle_in_list("modes", mode, true)
	m.paint(Vector2i(2, 1), "solid")
	var need: Array = Registry.modes[mode].get("needs", [])
	m.set_line("finish", 28 if "finish" in need else -1)
	if "laser" in need:
		m.set_line("laser", 7)
	m.set_name("QA %s" % mode)
	return m


func test_simplified_editor_map_round_trips_and_is_playable() -> void:
	assert_gt(Registry.modes.size(), 0)
	for mode: String in Registry.modes:
		var m: EditorMap = _make_for(mode)
		var id: String = "zz_qa_" + mode
		m.set_id(id)
		assert_false(MapValidator.has_errors(m.validate()), "%s valid: %s" % [mode, m.validate()])
		assert_eq(lib.save(m), OK)
		var path: String = lib.save_dir_override.path_join(id + ".json")
		assert_true(_registry_has(id), "registry accepts %s" % mode)
		assert_eq(lib.load_map(path).to_dict(), m.to_dict(), "round trip %s" % mode)
		Registry.maps[id] = m.to_dict()  # play-test needs the map in Registry (no write to the real data folder)
		var ctrl := EditorController.new()
		ctrl.doc = lib.load_map(path)
		var cfg: Dictionary = ctrl.playtest_cfg(mode, ctrl.playtest_difficulty())
		assert_true(Match.configure(cfg), "configure %s" % mode)
		Match.reset()


func test_invalid_map_skipped() -> void:
	var m := EditorMap.new_default()
	m.set_id("zz_qa_bad")
	m.set_line("finish", 0)
	assert_true(MapValidator.has_errors(m.validate()))
	assert_eq(lib.save(m), OK)
	assert_false(_registry_has("zz_qa_bad"))
