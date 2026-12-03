extends GutTest
## Every editor preset: validate -> save (temp dir) -> registry filter -> load -> equal -> play-test cfg -> Match.configure.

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


func test_every_preset_round_trips_and_is_playable() -> void:
	var names: Array[String] = EditorPresets.names()
	assert_gt(names.size(), 0)
	for i: int in names.size():
		var m: EditorMap = EditorPresets.make(i)
		var id: String = "zz_qa_%d" % i
		m.set_id(id)
		assert_false(MapValidator.has_errors(m.validate()), "preset %s valid" % names[i])
		assert_eq(lib.save(m), OK)
		var path: String = lib.save_dir_override.path_join(id + ".json")
		assert_true(_registry_has(id), "registry accepts %s" % names[i])
		assert_eq(lib.load_map(path).to_dict(), m.to_dict(), "round trip %s" % names[i])
		# play-test cfg needs the map in Registry: add it directly (no write to the real data folder)
		Registry.maps[id] = m.to_dict()
		var ctrl := EditorController.new()
		ctrl.doc = lib.load_map(path)
		var modes: Array[String] = ctrl.playtest_modes()
		assert_gt(modes.size(), 0)
		var cfg: Dictionary = ctrl.playtest_cfg(modes[0], "medium")
		assert_true(Match.configure(cfg), "configure %s/%s" % [names[i], modes[0]])


func test_invalid_map_skipped() -> void:
	var m: EditorMap = EditorPresets.make(0)
	m.set_id("zz_qa_bad")
	m.set_line("finish", 0)
	assert_true(MapValidator.has_errors(m.validate()))
	assert_eq(lib.save(m), OK)
	assert_false(_registry_has("zz_qa_bad"))
